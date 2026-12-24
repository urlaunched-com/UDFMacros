import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct StorageMacro: MemberMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard isSupportedDeclSyntax(declaration) else {
            context.diagnose(Diagnostic(node: Syntax(node), message: StorageDiagnostic.unsupportedType))
            return []
        }

        guard let (itemTypeName, hasEmpty) = parseArguments(from: node, context: context) else {
            context.diagnose(Diagnostic(node: Syntax(node), message: StorageDiagnostic.invalidArgument))
            return []
        }

        // Don't clobber members already written by hand — this is the escape
        // hatch for a storage that needs a bespoke `reduce` case alongside
        // the standard four (see the doc comment on `@Storage`).
        let existingNames = existingMemberNames(declaration)

        // @StorageRelationships is a sibling attribute, not something this
        // macro parses — attached macros on the same declaration don't see
        // each other's generated members during expansion, only the original
        // declaration syntax, so this is a name-only check (mirrors
        // @StorageRelationships' own check for @Storage's presence).
        let hasRelationships = declaration.attributes.contains { attribute in
            guard case let .attribute(attr) = attribute,
                  let identifier = attr.attributeName.as(IdentifierTypeSyntax.self)
            else { return false }
            return identifier.name.text == "StorageRelationships"
        }

        var members: [DeclSyntax] = []

        if !existingNames.contains("byId") {
            members.append(
                """
                var byId: [\(raw: itemTypeName).ID: \(raw: itemTypeName)] = [:]
                """
            )
        }

        if existingNames.contains("reduce(_:)") {
            // The struct owns `reduce(_:)` entirely now, so the standard
            // CRUD cases below are silently skipped — warn so the author
            // knows to move custom logic into `reduceCustom(_:)` instead,
            // which keeps the generated cases alongside it.
            let diagnosticNode = existingReduceFunctionDecl(declaration).map(Syntax.init) ?? Syntax(node)
            context.diagnose(Diagnostic(node: diagnosticNode, message: StorageDiagnostic.handWrittenReduce))
        }

        if !existingNames.contains("reduce(_:)") {
            // Not exclusive-or: _reduceRelationships(_:) and reduceCustom(_:)
            // each have their own switch with default: break, so calling
            // both unconditionally is safe regardless of which one an
            // action actually matches.
            var defaultCaseLines: [String] = []
            if hasRelationships {
                defaultCaseLines.append("_reduceRelationships(action)")
            }
            if existingNames.contains("reduceCustom(_:)") {
                defaultCaseLines.append("reduceCustom(action)")
            }
            if defaultCaseLines.isEmpty {
                defaultCaseLines.append("break")
            }

            // Built as a flat line array + single DeclSyntax(stringLiteral:)
            // rather than a multi-line \(raw:) interpolation followed by more
            // literal text in the same triple-quote — the latter doesn't
            // reindent predictably once defaultCaseLines has more than one line.
            var reduceLines: [String] = [
                "mutating func reduce(_ action: some Action) {",
                "    switch action {",
                "    case let action as Actions.DidLoadItems<\(itemTypeName)>:",
                "        byId.insert(items: action.items)",
                "",
                "    case let action as Actions.DidLoadItem<\(itemTypeName)>:",
                "        byId.insert(item: action.item)",
                "",
                "    case let action as Actions.DidUpdateItem<\(itemTypeName)>:",
                "        byId[action.item.id] = action.item",
                "",
                "    case let action as Actions.DeleteItem<\(itemTypeName)>:",
                "        byId.removeValue(forKey: action.item.id)",
                "",
            ]
            // An Optional payload is a different generic specialization, so it needs its own case
            let customCall = existingNames.contains("reduceCustom(_:)") ? ["        reduceCustom(action)"] : []
            reduceLines += ["    case let action as Actions.DidLoadItems<\(itemTypeName)?>:", "        byId.insert(items: action.items.compactMap(\\.self))"]
            reduceLines += customCall + [""]
            for (actionName, statement) in [
                ("DidLoadItem", "byId.insert(item: item)"),
                ("DidUpdateItem", "byId[item.id] = item"),
                ("DeleteItem", "byId.removeValue(forKey: item.id)"),
            ] {
                reduceLines += [
                    "    case let action as Actions.\(actionName)<\(itemTypeName)?>:",
                    "        if let item = action.item {",
                    "            \(statement)",
                    "        }",
                ]
                reduceLines += customCall + [""]
            }
            reduceLines.append("    default:")
            for line in defaultCaseLines {
                reduceLines.append("        \(line)")
            }
            reduceLines.append("    }")
            reduceLines.append("}")

            members.append(DeclSyntax(stringLiteral: reduceLines.joined(separator: "\n")))
        }

        let accessorName = "\(lowerCamelCase(itemTypeName))By"

        if !existingNames.contains("\(accessorName)(id:)") {
            let returnType = hasEmpty ? itemTypeName : "\(itemTypeName)?"
            let body = hasEmpty ? "byId[id] ?? .empty" : "byId[id]"

            members.append(
                """
                func \(raw: accessorName)(id: \(raw: itemTypeName).ID) -> \(raw: returnType) {
                    \(raw: body)
                }
                """
            )
        }

        return members
    }

    /// `Dish` -> `dish`, `FAQItem` -> `faqItem`. Only the leading run of
    /// uppercase letters is lowered, so acronym-led names stay readable.
    private static func lowerCamelCase(_ typeName: String) -> String {
        guard let first = typeName.first else { return typeName }

        if typeName.count == 1 {
            return typeName.lowercased()
        }

        let leadingUppercaseRun = typeName.prefix { $0.isUppercase }

        if leadingUppercaseRun.count <= 1 {
            return first.lowercased() + typeName.dropFirst()
        }

        // Keep the last uppercase letter of the run attached to the next word
        // (e.g. "FAQItem" -> leading run "FAQI", back off one -> "FAQ" + "Item").
        let wordBoundary = typeName.index(before: leadingUppercaseRun.endIndex)
        return typeName[..<wordBoundary].lowercased() + typeName[wordBoundary...]
    }

    /// Expects `Item.self` as the first argument, optionally followed by
    /// `hasEmpty: <bool literal>`. `hasEmpty` defaults to `true` when
    /// omitted, matching the existing codebase convention where most `Item`
    /// models already declare `static var empty`.
    private static func parseArguments(
        from node: AttributeSyntax,
        context _: some MacroExpansionContext
    ) -> (itemTypeName: String, hasEmpty: Bool)? {
        guard
            let arguments = node.arguments?.as(LabeledExprListSyntax.self),
            arguments.count == 1 || arguments.count == 2,
            let firstArg = arguments.first,
            let memberAccess = firstArg.expression.as(MemberAccessExprSyntax.self),
            memberAccess.declName.baseName.text == "self",
            let base = memberAccess.base?.as(DeclReferenceExprSyntax.self)
        else {
            return nil
        }

        var hasEmpty = true
        if arguments.count == 2 {
            let secondArg = arguments[arguments.index(after: arguments.startIndex)]
            guard
                secondArg.label?.text == "hasEmpty",
                let boolLiteral = secondArg.expression.as(BooleanLiteralExprSyntax.self)
            else {
                return nil
            }
            hasEmpty = boolLiteral.literal.tokenKind == .keyword(.true)
        }

        return (base.baseName.text, hasEmpty)
    }

    private static func existingMemberNames(_ declaration: some DeclGroupSyntax) -> Set<String> {
        var names: Set<String> = []

        for member in declaration.memberBlock.members {
            if let varDecl = member.decl.as(VariableDeclSyntax.self) {
                for binding in varDecl.bindings {
                    if let identifier = binding.pattern.as(IdentifierPatternSyntax.self) {
                        names.insert(identifier.identifier.text)
                    }
                }
            } else if let funcDecl = member.decl.as(FunctionDeclSyntax.self) {
                names.insert(functionSignature(funcDecl))
            }
        }

        return names
    }

    /// Finds the hand-written `reduce(_:)` declaration on the attached
    /// struct, if any, so diagnostics can point at it directly instead of
    /// the `@Storage` attribute.
    private static func existingReduceFunctionDecl(_ declaration: some DeclGroupSyntax) -> FunctionDeclSyntax? {
        for member in declaration.memberBlock.members {
            if let funcDecl = member.decl.as(FunctionDeclSyntax.self),
               functionSignature(funcDecl) == "reduce(_:)"
            {
                return funcDecl
            }
        }
        return nil
    }

    /// Builds a name+labels key (e.g. "restaurantBy(id:)", "reduce(_:)") so
    /// overloads sharing a base name — `restaurantBy(review:)` vs the
    /// macro's own `restaurantBy(id:)` — aren't mistaken for the same
    /// member. Matching on bare name here previously caused the macro to
    /// silently skip generating `restaurantBy(id:)` whenever any other
    /// `restaurantBy(...)` overload already existed.
    private static func functionSignature(_ funcDecl: FunctionDeclSyntax) -> String {
        let labels = funcDecl.signature.parameterClause.parameters.map { $0.firstName.text }
        return "\(funcDecl.name.text)(\(labels.map { "\($0):" }.joined()))"
    }

    private static func isSupportedDeclSyntax(_ decl: DeclGroupSyntax) -> Bool {
        decl.is(StructDeclSyntax.self)
    }
}
