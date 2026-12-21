import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// A macro that generates a custom Equatable extension for enums,
/// comparing only those associated values whose types are Equatable by name.
///
/// The macro inspects each enum case and synthesizes a `==` implementation
/// along with the `Equatable` conformance.
public struct AutoEquatableMacro: MemberMacro, ExtensionMacro {
    /// Generates the public equality method inside the annotated type.
    ///
    /// This placement lets Swift limit the method's visibility to that of an enclosing type.
    ///
    /// - Parameters:
    ///   - node: The `@AutoEquatable` attribute syntax node.
    ///   - providingMembersOf: The struct, class, or enum to which the macro is attached.
    ///   - context: The lexical context used to check for an enclosing public extension.
    ///
    /// - Returns: The public `==` declaration when needed, or an empty array.
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard
            requiresPublicConformanceMethods(for: declaration, in: context),
            let name = declaration.asProtocol(NamedDeclSyntax.self)?.name
        else {
            return []
        }
        let type = IdentifierTypeSyntax(name: name.trimmed)
        let extensions = try conformanceExtensions(of: node, attachedTo: declaration, providingExtensionsOf: type)
        return publicMethods(from: extensions)
    }

    /// Synthesizes an Equatable conformance for the attached enum.
    ///
    /// - Parameters:
    ///   - node: The `@AutoEquatable` attribute syntax node.
    ///   - attachedTo: The declaration to which the attribute is attached (must be an enum).
    ///   - providingExtensionsOf: The type to extend (the enum identifier).
    ///   - conformingTo: Unused in this macro (always `Equatable`).
    ///   - context: Contextual information for macro expansion.
    ///
    /// - Returns: An extension declaring the conformance and, for non-public types, implementing `static func ==`.
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        if requiresPublicConformanceMethods(for: declaration, in: context) {
            return try [ExtensionDeclSyntax("extension \(type.trimmed): Equatable {}")]
        }
        return try conformanceExtensions(of: node, attachedTo: declaration, providingExtensionsOf: type)
    }

    private static func conformanceExtensions(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol
    ) throws -> [ExtensionDeclSyntax] {
        // Additional closure type-alias names supplied at the call site (e.g. `CommandWith`
        // in another module) that SwiftSyntax cannot resolve on its own.
        let ignoringTypeNames = ignoringTypeNames(from: node)
        let accessModifier = accessModifier(for: declaration, in: context)
        // Ensure we're attached to an enum; otherwise, nothing to generate
        if let structDecl = declaration.as(StructDeclSyntax.self) {
            // Handle struct: compare stored properties
            // Collect all variable declarations in the struct
            let vars = structDecl.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
            return try equatableFor(vars: vars, type: type, accessModifier: accessModifier, ignoringTypeNames: ignoringTypeNames)
        } else if let classDecl = declaration.as(ClassDeclSyntax.self) {
            // Handle class: compare stored properties
            // Collect all variable declarations in the class
            let vars = classDecl.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
            return try equatableFor(vars: vars, type: type, accessModifier: accessModifier, ignoringTypeNames: ignoringTypeNames)
        } else if let enumDecl = declaration.as(EnumDeclSyntax.self) {
            // Collect all member declarations of the enum
            let members = enumDecl.memberBlock.members
            // Filter members to only enum case declarations
            let caseDecl = members.compactMap { $0.decl.as(EnumCaseDeclSyntax.self) }
            // Flatten the cases to get all individual enum elements
            let elements = caseDecl.flatMap { $0.elements }

            // Build each switch arm for the `==` implementation
            let equatableArms = equatableArmsFor(enumElements: elements, ignoringTypeNames: ignoringTypeNames)

            // Construct the Equatable extension for the enum
            let function = try FunctionDeclSyntax("\(raw: accessModifier)static func ==(lhs: \(type.trimmed), rhs: \(type.trimmed)) -> Bool") {
                StmtSyntax("switch (lhs, rhs) {")
                equatableArms
                StmtSyntax("default: false")
                StmtSyntax("}")
            }
            let ext: DeclSyntax =
                """
                extension \(type.trimmed): Equatable {
                    \(raw: function.description)
                }
                """

            // Return the generated extension declaration to the compiler plugin
            return [ext.cast(ExtensionDeclSyntax.self)]
        } else {
            return []
        }
    }
}

public struct AutoHashableMacro: MemberMacro, ExtensionMacro {
    /// Generates the public equality and hashing methods inside the annotated type.
    ///
    /// This placement lets Swift limit the methods' visibility to that of an enclosing type.
    ///
    /// - Parameters:
    ///   - node: The `@AutoHashable` attribute syntax node.
    ///   - providingMembersOf: The struct, class, or enum to which the macro is attached.
    ///   - context: The lexical context used to check for an enclosing public extension.
    ///
    /// - Returns: The public `==` and `hash(into:)` declarations when needed, or an empty array.
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard
            requiresPublicConformanceMethods(for: declaration, in: context),
            let name = declaration.asProtocol(NamedDeclSyntax.self)?.name
        else {
            return []
        }
        let type = IdentifierTypeSyntax(name: name.trimmed)
        let extensions = try conformanceExtensions(of: node, attachedTo: declaration, providingExtensionsOf: type)
        return publicMethods(from: extensions)
    }

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        if requiresPublicConformanceMethods(for: declaration, in: context) {
            return try [ExtensionDeclSyntax("extension \(type.trimmed): Hashable {}")]
        }
        return try conformanceExtensions(of: node, attachedTo: declaration, providingExtensionsOf: type)
    }

    private static func conformanceExtensions(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol
    ) throws -> [ExtensionDeclSyntax] {
        // Additional closure type-alias names supplied at the call site (e.g. `CommandWith`
        // in another module) that SwiftSyntax cannot resolve on its own.
        let ignoringTypeNames = ignoringTypeNames(from: node)
        let accessModifier = accessModifier(for: declaration, in: context)
        if let structDecl = declaration.as(StructDeclSyntax.self) {
            let vars = structDecl.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
            return try hashableFor(vars: vars, type: type, accessModifier: accessModifier, ignoringTypeNames: ignoringTypeNames)
        } else if let classDecl = declaration.as(ClassDeclSyntax.self) {
            let vars = classDecl.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
            return try hashableFor(vars: vars, type: type, accessModifier: accessModifier, ignoringTypeNames: ignoringTypeNames)
        } else if let enumDecl = declaration.as(EnumDeclSyntax.self) {
            let members = enumDecl.memberBlock.members
            let caseDecl = members.compactMap { $0.decl.as(EnumCaseDeclSyntax.self) }
            let elements = caseDecl.flatMap { $0.elements }

            let equatableArms = equatableArmsFor(enumElements: elements, ignoringTypeNames: ignoringTypeNames)
            let equalizeFunction = try FunctionDeclSyntax("\(raw: accessModifier)static func ==(lhs: \(type.trimmed), rhs: \(type.trimmed)) -> Bool") {
                StmtSyntax("switch (lhs, rhs) {")
                equatableArms
                StmtSyntax("default: false")
                StmtSyntax("}")
            }

            let hashFunction = try hashFunctionFor(enumElements: elements, accessModifier: accessModifier, ignoringTypeNames: ignoringTypeNames)
            let ext: DeclSyntax =
                """
                extension \(type.trimmed): Hashable {
                    \(raw: equalizeFunction.description)
                    \(raw: hashFunction.description)
                }
                """

            return [ext.cast(ExtensionDeclSyntax.self)]
        } else {
            return []
        }
    }
}

private func requiresPublicConformanceMethods(
    for declaration: some DeclGroupSyntax,
    in context: some MacroExpansionContext
) -> Bool {
    let declSyntax: [any DeclSyntaxProtocol.Type] = [
        EnumDeclSyntax.self,
        StructDeclSyntax.self,
        ClassDeclSyntax.self,
    ]
    guard declSyntax.contains(where: { declaration.is($0) }) else {
        return false
    }

    for modifier in declaration.modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open):
            return true
        case .keyword(.internal), .keyword(.package), .keyword(.fileprivate), .keyword(.private):
            return false
        default:
            continue
        }
    }

    var enclosingContexts = context.lexicalContext[...]
    // The compiler can include the attached declaration itself in the lexical context.
    if let first = enclosingContexts.first,
       first.trimmedDescription == declaration.asMacroLexicalContext()?.trimmedDescription
    {
        enclosingContexts = enclosingContexts.dropFirst()
    }
    let enclosingExtension = enclosingContexts.first?.as(ExtensionDeclSyntax.self)
    return enclosingExtension?.modifiers.contains { $0.name.tokenKind == .keyword(.public) } == true
}

/// Extracts the generated functions from the conformance extensions and returns them
/// as public methods for insertion into the annotated type.
private func publicMethods(from extensions: [ExtensionDeclSyntax]) -> [DeclSyntax] {
    // Inside the type, public witnesses also work when an enclosing type limits its visibility.
    extensions.flatMap { declaration in
        declaration.memberBlock.members.compactMap { member in
            guard var function = member.decl.as(FunctionDeclSyntax.self)?.trimmed else { return nil }
            function.modifiers = DeclModifierListSyntax {
                DeclModifierSyntax(name: .keyword(.public, trailingTrivia: .space))
                function.modifiers
            }
            return DeclSyntax(function)
        }
    }
}

/// TypeAnalyzer provides simplified type analysis using compiler-based verification.
///
/// This approach eliminates all hardcoded type checking and instead generates
/// equality comparisons for all types, letting the Swift compiler determine
/// if types are actually Equatable at compile time.
private enum TypeAnalyzer {
    /// Determines if a type should be included in equality comparison.
    ///
    /// This approach uses SwiftSyntax's type system to detect function types
    /// and other problematic types, avoiding fragile string parsing.
    ///
    /// - Parameter typeSyntax: The type syntax node to analyze
    /// - Returns: `true` if the type should be included in equality comparison
    static func shouldIncludeInEquality(_ typeSyntax: TypeSyntax, ignoringTypeNames: Set<String> = []) -> Bool {
        // Use SwiftSyntax-based closure detection
        if isClosureType(typeSyntax, ignoringTypeNames: ignoringTypeNames) {
            return false
        }

        // Fall back to string-based analysis for other types
        let typeDescription = typeSyntax.description.trimmingCharacters(in: .whitespacesAndNewlines)
        return shouldIncludeInEquality(typeDescription)
    }

    /// Determines if a type should be included in hashing.
    ///
    /// This approach uses SwiftSyntax's type system to detect function types
    /// and other problematic types, avoiding fragile string parsing.
    ///
    /// - Parameter typeSyntax: The type syntax node to analyze
    /// - Returns: `true` if the type should be included in hashing
    static func shouldIncludeInHashing(_ typeSyntax: TypeSyntax, ignoringTypeNames: Set<String> = []) -> Bool {
        // Use SwiftSyntax-based closure detection
        if isClosureType(typeSyntax, ignoringTypeNames: ignoringTypeNames) {
            return false
        }

        // Fall back to string-based analysis for other types
        let typeDescription = typeSyntax.description.trimmingCharacters(in: .whitespacesAndNewlines)
        return shouldIncludeInHashing(typeDescription)
    }

    /// Determines if a type name should be included in equality comparison.
    ///
    /// - Parameter typeName: The type name string to analyze
    /// - Returns: `true` if the type should be included in equality comparison
    static func shouldIncludeInEquality(_ typeName: String) -> Bool {
        // Only exclude types that are definitively known to be problematic
        switch typeName {
        case "Void", "Never":
            return false
        default:
            // For everything else: attempt equality and let the compiler decide
            return true
        }
    }

    /// Determines if a type name should be included in hashing.
    ///
    /// - Parameter typeName: The type name string to analyze
    /// - Returns: `true` if the type should be included in hashing
    static func shouldIncludeInHashing(_ typeName: String) -> Bool {
        // Only exclude types that are definitively known to be problematic
        switch typeName {
        case "Void", "Never":
            return false
        default:
            // For everything else: attempt hashing and let the compiler decide
            return true
        }
    }

    /// Determines if a type represents a closure/function type using SwiftSyntax.
    ///
    /// This approach uses SwiftSyntax's type system to detect function types
    /// and handles attributed types (like @escaping, @autoclosure, @Sendable)
    /// and optional types that wrap function types automatically.
    ///
    /// - Parameter typeSyntax: The type syntax node to analyze
    /// - Returns: `true` if the type is a closure/function type
    private static func isClosureType(_ typeSyntax: TypeSyntax, ignoringTypeNames: Set<String>) -> Bool {
        return isClosureTypeRecursive(typeSyntax, ignoringTypeNames: ignoringTypeNames)
    }

    /// Recursively checks if a type is a closure type, handling all wrapper types.
    private static func isClosureTypeRecursive(_ typeSyntax: TypeSyntax, ignoringTypeNames: Set<String>) -> Bool {
        // Direct function type check
        if typeSyntax.is(FunctionTypeSyntax.self) {
            return true
        }

        // Handle attributed types (e.g., @escaping, @autoclosure, @Sendable)
        if let attributedType = typeSyntax.as(AttributedTypeSyntax.self) {
            return isClosureTypeRecursive(attributedType.baseType, ignoringTypeNames: ignoringTypeNames)
        }

        // Handle optional types that may wrap function types (e.g., ((Double) -> Void)?)
        if let optionalType = typeSyntax.as(OptionalTypeSyntax.self) {
            return isClosureTypeRecursive(optionalType.wrappedType, ignoringTypeNames: ignoringTypeNames)
        }

        // Handle tuple types that may represent function types in parentheses
        // e.g., ((Double) -> Void) is represented as a tuple containing a function
        if let tupleType = typeSyntax.as(TupleTypeSyntax.self) {
            // Check if it's a single-element tuple containing a function type
            if tupleType.elements.count == 1,
               let firstElement = tupleType.elements.first
            {
                return isClosureTypeRecursive(firstElement.type, ignoringTypeNames: ignoringTypeNames)
            }
        }

        // Handle implicitly unwrapped optional types
        if let implicitlyUnwrappedOptionalType = typeSyntax.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            return isClosureTypeRecursive(implicitlyUnwrappedOptionalType.wrappedType, ignoringTypeNames: ignoringTypeNames)
        }

        // Handle type aliases (since SwiftSyntax cannot resolve typealiases during macro
        // expansion - it only ever sees the alias name, e.g. `CommandWith<Item>`, never the
        // underlying `(Item) -> Void` it points to). We match against:
        // 1. The built-in `Command` family, kept for backward compatibility.
        // 2. Any additional names the caller passed via `ignoringTypeNames:` on the attribute,
        //    which covers custom or externally-defined closure typealiases that this library
        //    has no way of knowing about ahead of time.
        if let identifierType = typeSyntax.as(IdentifierTypeSyntax.self) {
            let name = identifierType.name.text
            return isCommandTypeAlias(name) || ignoringTypeNames.contains(name)
        }

        return false
    }

    /// Checks if a type name matches known Command closure type aliases.
    private static func isCommandTypeAlias(_ typeName: String) -> Bool {
        if typeName == "Command" {
            return true
        }
        return typeName.hasPrefix("CommandWith")
    }
}

/// Parses the optional `ignoringTypeNames: [String]` argument from an `@AutoEquatable` or
/// `@AutoHashable` attribute.
private func ignoringTypeNames(from node: AttributeSyntax) -> Set<String> {
    guard let arguments = node.arguments?.as(LabeledExprListSyntax.self) else {
        return []
    }

    for argument in arguments where argument.label?.text == "ignoringTypeNames" {
        guard let arrayExpr = argument.expression.as(ArrayExprSyntax.self) else {
            continue
        }

        let names = arrayExpr.elements.compactMap { element -> String? in
            guard let stringLiteral = element.expression.as(StringLiteralExprSyntax.self),
                  stringLiteral.segments.count == 1,
                  let segment = stringLiteral.segments.first?.as(StringSegmentSyntax.self)
            else {
                return nil
            }
            return segment.content.text
        }
        return Set(names)
    }

    return []
}

/// Determines the access modifier for synthesized protocol requirement methods based on the declaration's modifiers
/// and enclosing lexical context.
///
/// If the declaration has an explicit access modifier:
/// - `public` or `open` -> `"public "`
/// - `package` -> `"package "`
/// - `internal`, `fileprivate`, or `private` -> `""`
///
/// If the declaration has no explicit access modifier, checks `context.lexicalContext`
/// for an enclosing `ExtensionDeclSyntax`:
/// - enclosing extension with `public` or `open` -> `"public "`
/// - enclosing extension with `package` -> `"package "`
/// - otherwise -> `""`
private func accessModifier(
    for declaration: some DeclGroupSyntax,
    in context: some MacroExpansionContext
) -> String {
    for modifier in declaration.modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open):
            return "public "
        case .keyword(.package):
            return "package "
        case .keyword(.internal), .keyword(.fileprivate), .keyword(.private):
            return ""
        default:
            break
        }
    }

    for enclosing in context.lexicalContext {
        if let declGroup = enclosing.asProtocol(DeclGroupSyntax.self) {
            for modifier in declGroup.modifiers {
                switch modifier.name.tokenKind {
                case .keyword(.internal), .keyword(.fileprivate), .keyword(.private):
                    return ""
                default:
                    break
                }
            }
        }
        if let extensionDecl = enclosing.as(ExtensionDeclSyntax.self) {
            for modifier in extensionDecl.modifiers {
                switch modifier.name.tokenKind {
                case .keyword(.public), .keyword(.open):
                    return "public "
                case .keyword(.package):
                    return "package "
                default:
                    break
                }
            }
            break
        }
    }

    return ""
}

private extension ExtensionMacro {
    static func equatableFor(
        vars: [VariableDeclSyntax],
        type: some TypeSyntaxProtocol,
        accessModifier: String,
        ignoringTypeNames: Set<String> = []
    ) throws -> [ExtensionDeclSyntax] {
        let properties: [(name: String, typeSyntax: TypeSyntax)] = vars.flatMap { varDecl in
            varDecl.bindings.compactMap { binding in
                guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                      let typeAnnotation = binding.typeAnnotation else { return nil }
                let name = pattern.identifier.text
                return (name: name, typeSyntax: typeAnnotation.type)
            }
        }
        // Build the static == function using SwiftSyntaxBuilder
        let function = try equalizeFunction(properties: properties, type: type, ignoringTypeNames: ignoringTypeNames)
        // Create the extension embedding the function
        let extDecl: DeclSyntax =
            """
            extension \(type.trimmed): Equatable {
                \(raw: function.description)
            }
            """
        return [extDecl.cast(ExtensionDeclSyntax.self)]
    }

    static func hashableFor(
        vars: [VariableDeclSyntax],
        type: some TypeSyntaxProtocol,
        accessModifier: String,
        ignoringTypeNames: Set<String> = []
    ) throws -> [ExtensionDeclSyntax] {
        let properties: [(name: String, typeSyntax: TypeSyntax)] = vars.flatMap { varDecl in
            varDecl.bindings.compactMap { binding in
                guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                      let typeAnnotation = binding.typeAnnotation else { return nil }
                let name = pattern.identifier.text
                return (name: name, typeSyntax: typeAnnotation.type)
            }
        }

        // Build hash combinations for properties that should be included
        let hashes = properties.compactMap { prop in
            TypeAnalyzer.shouldIncludeInHashing(prop.typeSyntax, ignoringTypeNames: ignoringTypeNames) ? StmtSyntax("hasher.combine(\(raw: prop.name))") : nil
        }

        // Build the hash function using SwiftSyntaxBuilder
        let hashFunction = try FunctionDeclSyntax("\(raw: accessModifier)func hash(into hasher: inout Hasher)") {
            hashes
        }

        // Build the static == function using SwiftSyntaxBuilder
        let equalizeFunction = try equalizeFunction(properties: properties, type: type, ignoringTypeNames: ignoringTypeNames)

        // Create the extension with both equality and hash functions (Hashable requires Equatable)
        let extDecl: DeclSyntax =
            """
            extension \(type.trimmed): Hashable {
                \(raw: equalizeFunction.description)
                \(raw: hashFunction.description)
            }
            """
        return [extDecl.cast(ExtensionDeclSyntax.self)]
    }

    static func hashFunctionFor(
        enumElements: [EnumCaseElementListSyntax.Element],
        accessModifier: String,
        ignoringTypeNames: Set<String> = []
    ) throws -> FunctionDeclSyntax {
        let hashArms = enumElements.map { element in
            let caseName = element.name.text
            if let assoc = element.parameterClause, !assoc.parameters.isEmpty {
                // Generate bindings for associated values that should be included in hashing
                let enumeratedParameters = assoc.parameters.enumerated()
                let bindings = enumeratedParameters.map { index, param in
                    TypeAnalyzer.shouldIncludeInHashing(param.type, ignoringTypeNames: ignoringTypeNames) ? "value\(index)" : "_"
                }

                // Build hash combinations for included associated values using TypeSyntax-based analysis
                let hashCombinations = enumeratedParameters.compactMap { index, param in
                    TypeAnalyzer.shouldIncludeInHashing(param.type, ignoringTypeNames: ignoringTypeNames) ? "hasher.combine(\(bindings[index]))" : nil
                }

                // Create the pattern for case destructuring
                let pattern = bindings.joined(separator: ", ")

                if hashCombinations.isEmpty {
                    // If no associated values can be hashed, just hash the case discriminant
                    return StmtSyntax("case .\(raw: caseName): hasher.combine(\"\(raw: caseName)\")")
                } else {
                    // Hash both the case discriminant and the associated values
                    let combinedHash = (["hasher.combine(\"\(caseName)\")"] + hashCombinations).joined(separator: "\n")
                    return StmtSyntax("case let .\(raw: caseName)(\(raw: pattern)): \(raw: combinedHash)")
                }
            } else {
                // No associated values: just hash the case discriminant
                return StmtSyntax("case .\(raw: caseName): hasher.combine(\"\(raw: caseName)\")")
            }
        }

        return try FunctionDeclSyntax("\(raw: accessModifier)func hash(into hasher: inout Hasher)") {
            StmtSyntax("switch self {")
            hashArms
            StmtSyntax("}")
        }
    }

    static func equatableArmsFor(enumElements: [EnumCaseElementListSyntax.Element], ignoringTypeNames: Set<String> = []) -> [StmtSyntax] {
        // Build each switch arm for the `==` implementation
        enumElements.map { element in
            // Get the name of this enum case
            let caseName = element.name.text
            // If the case has associated values, generate bindings and comparisons
            if let assoc = element.parameterClause, !assoc.parameters.isEmpty {
                // Enumerate associated parameters for indexing
                let enumeratedParameters = assoc.parameters.enumerated()
                // Generate binding identifiers for all values using TypeSyntax-based analysis
                let lhsBindings = getBindingCaseParameters(
                    prefix: "lhs",
                    enumeratedParameters: enumeratedParameters,
                    ignoringTypeNames: ignoringTypeNames
                )
                // Generate binding identifiers for rhs values similarly
                let rhsBindings = getBindingCaseParameters(
                    prefix: "rhs",
                    enumeratedParameters: enumeratedParameters,
                    ignoringTypeNames: ignoringTypeNames
                )

                // Create the tuple pattern for lhs bindings
                let lhsPattern = lhsBindings.joined(separator: ", ")
                // Create the tuple pattern for rhs bindings
                let rhsPattern = rhsBindings.joined(separator: ", ")

                // Build comparison expressions using TypeSyntax-based analysis
                let comparisons = enumeratedParameters.compactMap { index, param in
                    if TypeAnalyzer.shouldIncludeInEquality(param.type, ignoringTypeNames: ignoringTypeNames) {
                        return "\(lhsBindings[index]) == \(rhsBindings[index])"
                    }

                    return nil
                }

                // Determine the overall condition: true if no comparisons, else join with &&
                let condition = comparisons.isEmpty ? "true" : comparisons.joined(separator: " && ")
                // Return this switch arm for the case with its comparison logic
                return StmtSyntax(stringLiteral: "case let (.\(caseName)(\(lhsPattern)), .\(caseName)(\(rhsPattern))): \(condition)\n")
            } else {
                // No associated values: same-case implies equality
                return StmtSyntax(stringLiteral: "case (.\(caseName), .\(caseName)): true\n")
            }
        }
    }

    static func equalizeFunction(properties: [(name: String, typeSyntax: TypeSyntax)], type: some TypeSyntaxProtocol, ignoringTypeNames: Set<String> = []) throws -> FunctionDeclSyntax {
        let comparisons = properties.compactMap { prop in
            TypeAnalyzer.shouldIncludeInEquality(prop.typeSyntax, ignoringTypeNames: ignoringTypeNames) ? "lhs.\(prop.name) == rhs.\(prop.name)" : nil
        }
        let body = comparisons.isEmpty ? "true" : comparisons.joined(separator: " && ")
        // Build the static == function using SwiftSyntaxBuilder
        return try FunctionDeclSyntax("static func ==(lhs: \(type.trimmed), rhs: \(type.trimmed)) -> Bool") {
            StmtSyntax("\(raw: body)")
        }
    }

    static func getBindingCaseParameters(prefix: String, enumeratedParameters: EnumeratedSequence<EnumCaseParameterListSyntax>, ignoringTypeNames: Set<String> = []) -> [String] {
        return enumeratedParameters.map { index, param in
            TypeAnalyzer.shouldIncludeInEquality(param.type, ignoringTypeNames: ignoringTypeNames) ? "\(prefix)\(index)" : "_"
        }
    }
}
