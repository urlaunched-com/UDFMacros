import Testing
import UDFMacros

@AutoHashable
public enum AuthorDetailsRoute {
    case signIn
}

@AutoEquatable
public struct PublicIdentifier {
    let value: Int
}

@AutoEquatable
public enum PublicEquatableRoute {
    case signIn
    case myProfile(title: String, onSelect: () -> Void)
}

@AutoHashable
open class PublicHashableClass {
    let id: Int

    init(id: Int) {
        self.id = id
    }
}

private class HashableSubclass: PublicHashableClass {
    override func hash(into hasher: inout Hasher) {
        super.hash(into: &hasher)
    }
}

public enum PublicMacroNamespace {}

public extension PublicMacroNamespace {
    typealias RouteCallback = () -> Void

    @AutoHashable(ignoringTypeNames: ["RouteCallback"])
    enum Route {
        case details(id: Int, onDismiss: RouteCallback)
    }
}

enum InternalMacroNamespace {}

extension InternalMacroNamespace {
    @AutoEquatable
    struct Identifier {
        let value: Int
    }
}

@Test
func publicAutoEquatableConformanceWorks() {
    #expect(PublicIdentifier(value: 1) != PublicIdentifier(value: 2))
    #expect(InternalMacroNamespace.Identifier(value: 1) == InternalMacroNamespace.Identifier(value: 1))

    let route = PublicEquatableRoute.myProfile(title: "Profile", onSelect: {})
    #expect(route == .myProfile(title: "Profile", onSelect: {}))
    #expect(route != .myProfile(title: "Settings", onSelect: {}))
}

@Test
func publicAutoHashableConformanceWorks() {
    #expect(Set([AuthorDetailsRoute.signIn, .signIn]).count == 1)
    #expect(Set([PublicHashableClass(id: 1), HashableSubclass(id: 1)]).count == 1)

    let route = PublicMacroNamespace.Route.details(id: 1, onDismiss: {})
    #expect(Set([route]).contains(.details(id: 1, onDismiss: {})))
}
