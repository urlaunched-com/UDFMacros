import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

final class AutoEquatableMacroTests: XCTestCase {
    func testAutoEquatableForPublicTypes() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                """
                public typealias CommandWith<T> = (T) -> Void

                @AutoEquatable
                public enum Route {
                    case signIn
                    case signOut(completion: CommandWith<String>)
                    case myProfile(title: String)
                }

                @AutoEquatable
                public struct Identifier {
                    let value: Int
                }

                @AutoEquatable
                open class Model {
                    let value: Int = 0
                }
                """,
                expandedSource: """
                public typealias CommandWith<T> = (T) -> Void
                public enum Route {
                    case signIn
                    case signOut(completion: CommandWith<String>)
                    case myProfile(title: String)

                    public static func ==(lhs: Route, rhs: Route) -> Bool {
                        switch (lhs, rhs) {
                        case (.signIn, .signIn):
                            true
                        case let (.signOut(_), .signOut(_)):
                            true
                        case let (.myProfile(lhs0), .myProfile(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                public struct Identifier {
                    let value: Int

                    public static func ==(lhs: Identifier, rhs: Identifier) -> Bool {
                        lhs.value == rhs.value
                    }
                }
                open class Model {
                    let value: Int = 0

                    public static func ==(lhs: Model, rhs: Model) -> Bool {
                        lhs.value == rhs.value
                    }
                }

                extension Route: Equatable {
                }

                extension Identifier: Equatable {
                }

                extension Model: Equatable {
                }
                """,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnum() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum TestEnum {
                    case congratulations(Command)
                    case analytics(Wish.ID)
                    case addVideoFeedback(presentAddPhotoFeedback: Command)
                    case addPhotoFeedback(wishId: Wish.ID)
                    case additionalPhotosZoomed(selectedPhoto: S3MediaResource, photos: [S3MediaResource])
                    case comments(presentation: WishDetailsPresentationType, wishId: Wish.ID)
                    case wishmates(Wish.ID)
                    case editWishFeedback(wishFeedback: WishFeedback)
                    case boosts(Wish.ID)
                }
                """#,
                expandedSource: #"""
                enum TestEnum {
                    case congratulations(Command)
                    case analytics(Wish.ID)
                    case addVideoFeedback(presentAddPhotoFeedback: Command)
                    case addPhotoFeedback(wishId: Wish.ID)
                    case additionalPhotosZoomed(selectedPhoto: S3MediaResource, photos: [S3MediaResource])
                    case comments(presentation: WishDetailsPresentationType, wishId: Wish.ID)
                    case wishmates(Wish.ID)
                    case editWishFeedback(wishFeedback: WishFeedback)
                    case boosts(Wish.ID)
                }

                extension TestEnum: Equatable {
                    static func ==(lhs: TestEnum, rhs: TestEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.congratulations(_), .congratulations(_)):
                            true
                        case let (.analytics(lhs0), .analytics(rhs0)):
                            lhs0 == rhs0
                        case let (.addVideoFeedback(_), .addVideoFeedback(_)):
                            true
                        case let (.addPhotoFeedback(lhs0), .addPhotoFeedback(rhs0)):
                            lhs0 == rhs0
                        case let (.additionalPhotosZoomed(lhs0, lhs1), .additionalPhotosZoomed(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.comments(lhs0, lhs1), .comments(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.wishmates(lhs0), .wishmates(rhs0)):
                            lhs0 == rhs0
                        case let (.editWishFeedback(lhs0), .editWishFeedback(rhs0)):
                            lhs0 == rhs0
                        case let (.boosts(lhs0), .boosts(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForStruct() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable struct TestStruct {
                    let id: Int
                    let value: Int
                    let model: Model
                    let modelID: Model.ID
                }
                """#,
                expandedSource: #"""
                struct TestStruct {
                    let id: Int
                    let value: Int
                    let model: Model
                    let modelID: Model.ID
                }

                extension TestStruct: Equatable {
                    static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.id == rhs.id && lhs.value == rhs.value && lhs.model == rhs.model && lhs.modelID == rhs.modelID
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForClass() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable class TestClass {
                    let id: Int
                    let value: Int
                    let model: Model
                    let modelID: Model.ID
                }
                """#,
                expandedSource: #"""
                class TestClass {
                    let id: Int
                    let value: Int
                    let model: Model
                    let modelID: Model.ID
                }

                extension TestClass: Equatable {
                    static func ==(lhs: TestClass, rhs: TestClass) -> Bool {
                        lhs.id == rhs.id && lhs.value == rhs.value && lhs.model == rhs.model && lhs.modelID == rhs.modelID
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForStructWithArraysAndOptionals() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable struct TestStruct {
                    let ids: [Int]
                    let names: [String]
                    let optionalId: Int?
                    let optionalName: String?
                    let resources: [S3MediaResource]
                    let nonEquatableArray: [Command]
                    let uuid: UUID
                    let date: Date
                }
                """#,
                expandedSource: #"""
                struct TestStruct {
                    let ids: [Int]
                    let names: [String]
                    let optionalId: Int?
                    let optionalName: String?
                    let resources: [S3MediaResource]
                    let nonEquatableArray: [Command]
                    let uuid: UUID
                    let date: Date
                }

                extension TestStruct: Equatable {
                    static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.ids == rhs.ids && lhs.names == rhs.names && lhs.optionalId == rhs.optionalId && lhs.optionalName == rhs.optionalName && lhs.resources == rhs.resources && lhs.nonEquatableArray == rhs.nonEquatableArray && lhs.uuid == rhs.uuid && lhs.date == rhs.date
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForStructWithCollections() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable struct TestStruct {
                    let stringSet: Set<String>
                    let intDict: Dictionary<String, Int>
                    let tuple: (Int, String, Bool)
                    let nonEquatableTuple: (Command, String)
                }
                """#,
                expandedSource: #"""
                struct TestStruct {
                    let stringSet: Set<String>
                    let intDict: Dictionary<String, Int>
                    let tuple: (Int, String, Bool)
                    let nonEquatableTuple: (Command, String)
                }

                extension TestStruct: Equatable {
                    static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.stringSet == rhs.stringSet && lhs.intDict == rhs.intDict && lhs.tuple == rhs.tuple && lhs.nonEquatableTuple == rhs.nonEquatableTuple
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithMixedTypes() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum TestEnum {
                    case withArrays(ids: [Int], names: [String])
                    case withOptionals(id: Int?, name: String?)
                    case withSets(numbers: Set<Int>, strings: Set<String>)
                    case withDictionary(mapping: Dictionary<String, Int>)
                    case withTuple(data: (Int, String, Bool))
                    case withMixed(id: Int, command: Command, resources: [S3MediaResource])
                    case withUUID(uuid: UUID, date: Date)
                }
                """#,
                expandedSource: #"""
                enum TestEnum {
                    case withArrays(ids: [Int], names: [String])
                    case withOptionals(id: Int?, name: String?)
                    case withSets(numbers: Set<Int>, strings: Set<String>)
                    case withDictionary(mapping: Dictionary<String, Int>)
                    case withTuple(data: (Int, String, Bool))
                    case withMixed(id: Int, command: Command, resources: [S3MediaResource])
                    case withUUID(uuid: UUID, date: Date)
                }

                extension TestEnum: Equatable {
                    static func ==(lhs: TestEnum, rhs: TestEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withArrays(lhs0, lhs1), .withArrays(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.withOptionals(lhs0, lhs1), .withOptionals(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.withSets(lhs0, lhs1), .withSets(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.withDictionary(lhs0), .withDictionary(rhs0)):
                            lhs0 == rhs0
                        case let (.withTuple(lhs0), .withTuple(rhs0)):
                            lhs0 == rhs0
                        case let (.withMixed(lhs0, _, lhs2), .withMixed(rhs0, _, rhs2)):
                            lhs0 == rhs0 && lhs2 == rhs2
                        case let (.withUUID(lhs0, lhs1), .withUUID(rhs0, rhs1)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithCustomTypes() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum MyCustomEnum {
                    case withPrimitives(id: Int, name: String, active: Bool)
                    case withCustomStruct(data: MyCustomStruct)
                    case withMixed(id: Int, struct: MyCustomStruct, count: Int)
                    case withArray(items: [MyCustomStruct])
                    case withOptional(item: MyCustomStruct?)
                    case noAssociatedValues
                }
                """#,
                expandedSource: #"""
                enum MyCustomEnum {
                    case withPrimitives(id: Int, name: String, active: Bool)
                    case withCustomStruct(data: MyCustomStruct)
                    case withMixed(id: Int, struct: MyCustomStruct, count: Int)
                    case withArray(items: [MyCustomStruct])
                    case withOptional(item: MyCustomStruct?)
                    case noAssociatedValues
                }

                extension MyCustomEnum: Equatable {
                    static func ==(lhs: MyCustomEnum, rhs: MyCustomEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withPrimitives(lhs0, lhs1, lhs2), .withPrimitives(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        case let (.withCustomStruct(lhs0), .withCustomStruct(rhs0)):
                            lhs0 == rhs0
                        case let (.withMixed(lhs0, lhs1, lhs2), .withMixed(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        case let (.withArray(lhs0), .withArray(rhs0)):
                            lhs0 == rhs0
                        case let (.withOptional(lhs0), .withOptional(rhs0)):
                            lhs0 == rhs0
                        case (.noAssociatedValues, .noAssociatedValues):
                            true
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableWithSimplifiedApproach() throws {
        #if canImport(UDFMacrosMacros)
            // Test that the simplified approach generates comparisons for ALL types
            // without any hardcoded type checking
            assertMacroExpansion(
                #"""
                @AutoEquatable enum TestEnum {
                    case withUnknownType(CustomType)
                    case withAnotherUnknownType(SomeOtherType)
                    case withComplexNested([[[CustomType]]])
                    case withTuple((CustomType, AnotherType, ThirdType))
                    case withOptional(CustomType?)
                    case withSet(Set<CustomType>)
                    case withDictionary(Dictionary<CustomType, AnotherType>)
                }
                """#,
                expandedSource: #"""
                enum TestEnum {
                    case withUnknownType(CustomType)
                    case withAnotherUnknownType(SomeOtherType)
                    case withComplexNested([[[CustomType]]])
                    case withTuple((CustomType, AnotherType, ThirdType))
                    case withOptional(CustomType?)
                    case withSet(Set<CustomType>)
                    case withDictionary(Dictionary<CustomType, AnotherType>)
                }

                extension TestEnum: Equatable {
                    static func ==(lhs: TestEnum, rhs: TestEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withUnknownType(lhs0), .withUnknownType(rhs0)):
                            lhs0 == rhs0
                        case let (.withAnotherUnknownType(lhs0), .withAnotherUnknownType(rhs0)):
                            lhs0 == rhs0
                        case let (.withComplexNested(lhs0), .withComplexNested(rhs0)):
                            lhs0 == rhs0
                        case let (.withTuple(lhs0), .withTuple(rhs0)):
                            lhs0 == rhs0
                        case let (.withOptional(lhs0), .withOptional(rhs0)):
                            lhs0 == rhs0
                        case let (.withSet(lhs0), .withSet(rhs0)):
                            lhs0 == rhs0
                        case let (.withDictionary(lhs0), .withDictionary(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithNoAssociatedValues() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum SimpleEnum {
                    case first
                    case second
                    case third
                }
                """#,
                expandedSource: #"""
                enum SimpleEnum {
                    case first
                    case second
                    case third
                }

                extension SimpleEnum: Equatable {
                    static func ==(lhs: SimpleEnum, rhs: SimpleEnum) -> Bool {
                        switch (lhs, rhs) {
                        case (.first, .first):
                            true
                        case (.second, .second):
                            true
                        case (.third, .third):
                            true
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithAllPrimitiveTypes() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum PrimitiveEnum {
                    case withInt(Int)
                    case withString(String)
                    case withBool(Bool)
                    case withDouble(Double)
                    case withFloat(Float)
                    case withCharacter(Character)
                    case withInt8(Int8)
                    case withInt16(Int16)
                    case withInt32(Int32)
                    case withInt64(Int64)
                    case withUInt(UInt)
                    case withUInt8(UInt8)
                    case withUInt16(UInt16)
                    case withUInt32(UInt32)
                    case withUInt64(UInt64)
                }
                """#,
                expandedSource: #"""
                enum PrimitiveEnum {
                    case withInt(Int)
                    case withString(String)
                    case withBool(Bool)
                    case withDouble(Double)
                    case withFloat(Float)
                    case withCharacter(Character)
                    case withInt8(Int8)
                    case withInt16(Int16)
                    case withInt32(Int32)
                    case withInt64(Int64)
                    case withUInt(UInt)
                    case withUInt8(UInt8)
                    case withUInt16(UInt16)
                    case withUInt32(UInt32)
                    case withUInt64(UInt64)
                }

                extension PrimitiveEnum: Equatable {
                    static func ==(lhs: PrimitiveEnum, rhs: PrimitiveEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withInt(lhs0), .withInt(rhs0)):
                            lhs0 == rhs0
                        case let (.withString(lhs0), .withString(rhs0)):
                            lhs0 == rhs0
                        case let (.withBool(lhs0), .withBool(rhs0)):
                            lhs0 == rhs0
                        case let (.withDouble(lhs0), .withDouble(rhs0)):
                            lhs0 == rhs0
                        case let (.withFloat(lhs0), .withFloat(rhs0)):
                            lhs0 == rhs0
                        case let (.withCharacter(lhs0), .withCharacter(rhs0)):
                            lhs0 == rhs0
                        case let (.withInt8(lhs0), .withInt8(rhs0)):
                            lhs0 == rhs0
                        case let (.withInt16(lhs0), .withInt16(rhs0)):
                            lhs0 == rhs0
                        case let (.withInt32(lhs0), .withInt32(rhs0)):
                            lhs0 == rhs0
                        case let (.withInt64(lhs0), .withInt64(rhs0)):
                            lhs0 == rhs0
                        case let (.withUInt(lhs0), .withUInt(rhs0)):
                            lhs0 == rhs0
                        case let (.withUInt8(lhs0), .withUInt8(rhs0)):
                            lhs0 == rhs0
                        case let (.withUInt16(lhs0), .withUInt16(rhs0)):
                            lhs0 == rhs0
                        case let (.withUInt32(lhs0), .withUInt32(rhs0)):
                            lhs0 == rhs0
                        case let (.withUInt64(lhs0), .withUInt64(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithLabeledAssociatedValues() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum LabeledEnum {
                    case withSingleLabel(userId: Int)
                    case withMultipleLabels(userId: Int, name: String, active: Bool)
                    case withMixedLabels(Int, name: String, active: Bool)
                    case withComplexLabels(primaryId: UUID, secondaryIds: [Int], metadata: [String: String])
                }
                """#,
                expandedSource: #"""
                enum LabeledEnum {
                    case withSingleLabel(userId: Int)
                    case withMultipleLabels(userId: Int, name: String, active: Bool)
                    case withMixedLabels(Int, name: String, active: Bool)
                    case withComplexLabels(primaryId: UUID, secondaryIds: [Int], metadata: [String: String])
                }

                extension LabeledEnum: Equatable {
                    static func ==(lhs: LabeledEnum, rhs: LabeledEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withSingleLabel(lhs0), .withSingleLabel(rhs0)):
                            lhs0 == rhs0
                        case let (.withMultipleLabels(lhs0, lhs1, lhs2), .withMultipleLabels(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        case let (.withMixedLabels(lhs0, lhs1, lhs2), .withMixedLabels(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        case let (.withComplexLabels(lhs0, lhs1, lhs2), .withComplexLabels(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithNestedCollections() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum NestedEnum {
                    case withNestedArrays([[Int]])
                    case withTripleNested([[[String]]])
                    case withNestedOptionals([Int?])
                    case withOptionalArrays([Int]?)
                    case withNestedSets(Set<Set<String>>)
                    case withNestedDictionaries([String: [Int: String]])
                    case withComplexNested([String: [Set<Int>]])
                }
                """#,
                expandedSource: #"""
                enum NestedEnum {
                    case withNestedArrays([[Int]])
                    case withTripleNested([[[String]]])
                    case withNestedOptionals([Int?])
                    case withOptionalArrays([Int]?)
                    case withNestedSets(Set<Set<String>>)
                    case withNestedDictionaries([String: [Int: String]])
                    case withComplexNested([String: [Set<Int>]])
                }

                extension NestedEnum: Equatable {
                    static func ==(lhs: NestedEnum, rhs: NestedEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withNestedArrays(lhs0), .withNestedArrays(rhs0)):
                            lhs0 == rhs0
                        case let (.withTripleNested(lhs0), .withTripleNested(rhs0)):
                            lhs0 == rhs0
                        case let (.withNestedOptionals(lhs0), .withNestedOptionals(rhs0)):
                            lhs0 == rhs0
                        case let (.withOptionalArrays(lhs0), .withOptionalArrays(rhs0)):
                            lhs0 == rhs0
                        case let (.withNestedSets(lhs0), .withNestedSets(rhs0)):
                            lhs0 == rhs0
                        case let (.withNestedDictionaries(lhs0), .withNestedDictionaries(rhs0)):
                            lhs0 == rhs0
                        case let (.withComplexNested(lhs0), .withComplexNested(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithFoundationTypes() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum FoundationEnum {
                    case withUUID(UUID)
                    case withDate(Date)
                    case withURL(URL)
                    case withData(Data)
                    case withDecimal(Decimal)
                    case withFoundationMix(uuid: UUID, date: Date, url: URL)
                }
                """#,
                expandedSource: #"""
                enum FoundationEnum {
                    case withUUID(UUID)
                    case withDate(Date)
                    case withURL(URL)
                    case withData(Data)
                    case withDecimal(Decimal)
                    case withFoundationMix(uuid: UUID, date: Date, url: URL)
                }

                extension FoundationEnum: Equatable {
                    static func ==(lhs: FoundationEnum, rhs: FoundationEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withUUID(lhs0), .withUUID(rhs0)):
                            lhs0 == rhs0
                        case let (.withDate(lhs0), .withDate(rhs0)):
                            lhs0 == rhs0
                        case let (.withURL(lhs0), .withURL(rhs0)):
                            lhs0 == rhs0
                        case let (.withData(lhs0), .withData(rhs0)):
                            lhs0 == rhs0
                        case let (.withDecimal(lhs0), .withDecimal(rhs0)):
                            lhs0 == rhs0
                        case let (.withFoundationMix(lhs0, lhs1, lhs2), .withFoundationMix(rhs0, rhs1, rhs2)):
                            lhs0 == rhs0 && lhs1 == rhs1 && lhs2 == rhs2
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithLongTuples() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum TupleEnum {
                    case withTuple2((Int, String))
                    case withTuple3((Int, String, Bool))
                    case withTuple5((Int, String, Bool, Double, Float))
                    case withTuple10((Int, String, Bool, Double, Float, Character, Int8, Int16, Int32, Int64))
                    case withCustomTuple((UUID, Date, CustomType))
                }
                """#,
                expandedSource: #"""
                enum TupleEnum {
                    case withTuple2((Int, String))
                    case withTuple3((Int, String, Bool))
                    case withTuple5((Int, String, Bool, Double, Float))
                    case withTuple10((Int, String, Bool, Double, Float, Character, Int8, Int16, Int32, Int64))
                    case withCustomTuple((UUID, Date, CustomType))
                }

                extension TupleEnum: Equatable {
                    static func ==(lhs: TupleEnum, rhs: TupleEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withTuple2(lhs0), .withTuple2(rhs0)):
                            lhs0 == rhs0
                        case let (.withTuple3(lhs0), .withTuple3(rhs0)):
                            lhs0 == rhs0
                        case let (.withTuple5(lhs0), .withTuple5(rhs0)):
                            lhs0 == rhs0
                        case let (.withTuple10(lhs0), .withTuple10(rhs0)):
                            lhs0 == rhs0
                        case let (.withCustomTuple(lhs0), .withCustomTuple(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableExcludesVoidAndNever() throws {
        #if canImport(UDFMacrosMacros)
            // Test that Void and Never types are explicitly excluded from equality comparison
            assertMacroExpansion(
                #"""
                @AutoEquatable enum EdgeCaseEnum {
                    case withNormalType(Int)
                    case withVoidType(Void)
                    case withNeverType(Never)
                    case withMixedTypes(Int, Void, String)
                }
                """#,
                expandedSource: #"""
                enum EdgeCaseEnum {
                    case withNormalType(Int)
                    case withVoidType(Void)
                    case withNeverType(Never)
                    case withMixedTypes(Int, Void, String)
                }

                extension EdgeCaseEnum: Equatable {
                    static func ==(lhs: EdgeCaseEnum, rhs: EdgeCaseEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withNormalType(lhs0), .withNormalType(rhs0)):
                            lhs0 == rhs0
                        case let (.withVoidType(_), .withVoidType(_)):
                            true
                        case let (.withNeverType(_), .withNeverType(_)):
                            true
                        case let (.withMixedTypes(lhs0, _, lhs2), .withMixedTypes(rhs0, _, rhs2)):
                            lhs0 == rhs0 && lhs2 == rhs2
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableIgnoresClosures() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum ClosureEnum {
                    case withSimpleClosure(() -> Void)
                    case withParameterClosure((Int) -> String)
                    case withMultiParamClosure((Int, String) -> Bool)
                    case withEscapingClosure(@escaping () -> Void)
                    case withEscapingParameterClosure(@escaping (String) -> Int)
                    case withAutoclosure(@autoclosure () -> String)
                    case withSendableClosure(@Sendable () -> Void)
                    case withComplexClosure((Int, String) -> (Bool, Double))
                    case withMixedTypes(id: Int, callback: () -> Void, name: String)
                    case withMultipleMixed(Int, (String) -> Bool, Double, @escaping () -> Void)
                }
                """#,
                expandedSource: #"""
                enum ClosureEnum {
                    case withSimpleClosure(() -> Void)
                    case withParameterClosure((Int) -> String)
                    case withMultiParamClosure((Int, String) -> Bool)
                    case withEscapingClosure(@escaping () -> Void)
                    case withEscapingParameterClosure(@escaping (String) -> Int)
                    case withAutoclosure(@autoclosure () -> String)
                    case withSendableClosure(@Sendable () -> Void)
                    case withComplexClosure((Int, String) -> (Bool, Double))
                    case withMixedTypes(id: Int, callback: () -> Void, name: String)
                    case withMultipleMixed(Int, (String) -> Bool, Double, @escaping () -> Void)
                }

                extension ClosureEnum: Equatable {
                    static func ==(lhs: ClosureEnum, rhs: ClosureEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withSimpleClosure(_), .withSimpleClosure(_)):
                            true
                        case let (.withParameterClosure(_), .withParameterClosure(_)):
                            true
                        case let (.withMultiParamClosure(_), .withMultiParamClosure(_)):
                            true
                        case let (.withEscapingClosure(_), .withEscapingClosure(_)):
                            true
                        case let (.withEscapingParameterClosure(_), .withEscapingParameterClosure(_)):
                            true
                        case let (.withAutoclosure(_), .withAutoclosure(_)):
                            true
                        case let (.withSendableClosure(_), .withSendableClosure(_)):
                            true
                        case let (.withComplexClosure(_), .withComplexClosure(_)):
                            true
                        case let (.withMixedTypes(lhs0, _, lhs2), .withMixedTypes(rhs0, _, rhs2)):
                            lhs0 == rhs0 && lhs2 == rhs2
                        case let (.withMultipleMixed(lhs0, _, lhs2, _), .withMultipleMixed(rhs0, _, rhs2, _)):
                            lhs0 == rhs0 && lhs2 == rhs2
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableIgnoresClosuresInStructs() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable struct ClosureStruct {
                    let id: Int
                    let name: String
                    let onTap: () -> Void
                    let onComplete: @escaping (Bool) -> Void
                    let transform: (String) -> Int
                    let validator: @Sendable (String) -> Bool
                }
                """#,
                expandedSource: #"""
                struct ClosureStruct {
                    let id: Int
                    let name: String
                    let onTap: () -> Void
                    let onComplete: @escaping (Bool) -> Void
                    let transform: (String) -> Int
                    let validator: @Sendable (String) -> Bool
                }

                extension ClosureStruct: Equatable {
                    static func ==(lhs: ClosureStruct, rhs: ClosureStruct) -> Bool {
                        lhs.id == rhs.id && lhs.name == rhs.name
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableIgnoresClosuresInClasses() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable class ClosureClass {
                    let id: Int
                    let completion: @escaping () -> Void
                    let handler: (String) -> Bool
                    let processor: @Sendable (Data) -> String
                    var counter: Int
                }
                """#,
                expandedSource: #"""
                class ClosureClass {
                    let id: Int
                    let completion: @escaping () -> Void
                    let handler: (String) -> Bool
                    let processor: @Sendable (Data) -> String
                    var counter: Int
                }

                extension ClosureClass: Equatable {
                    static func ==(lhs: ClosureClass, rhs: ClosureClass) -> Bool {
                        lhs.id == rhs.id && lhs.counter == rhs.counter
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithAllClosureEdgeCases() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable enum ClosureEdgeCasesEnum {
                    case withOptionalClosure(((String) -> Int)?)
                    case withImplicitlyUnwrappedClosure((() -> Void)!)
                    case withNestedClosure(((Int) -> ((String) -> Bool))?)
                    case withThrowingClosure((String) throws -> Int)
                    case withAsyncClosure((String) async -> Int)
                    case withAsyncThrowingClosure((String) async throws -> Int)
                    case withMultipleClosures(
                        callback1: ((Int) -> Void)?,
                        value: String,
                        callback2: (() -> String)?,
                        count: Int,
                        callback3: @escaping (Bool) -> Void
                    )
                }
                """#,
                expandedSource: #"""
                enum ClosureEdgeCasesEnum {
                    case withOptionalClosure(((String) -> Int)?)
                    case withImplicitlyUnwrappedClosure((() -> Void)!)
                    case withNestedClosure(((Int) -> ((String) -> Bool))?)
                    case withThrowingClosure((String) throws -> Int)
                    case withAsyncClosure((String) async -> Int)
                    case withAsyncThrowingClosure((String) async throws -> Int)
                    case withMultipleClosures(
                        callback1: ((Int) -> Void)?,
                        value: String,
                        callback2: (() -> String)?,
                        count: Int,
                        callback3: @escaping (Bool) -> Void
                    )
                }

                extension ClosureEdgeCasesEnum: Equatable {
                    static func ==(lhs: ClosureEdgeCasesEnum, rhs: ClosureEdgeCasesEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.withOptionalClosure(_), .withOptionalClosure(_)):
                            true
                        case let (.withImplicitlyUnwrappedClosure(_), .withImplicitlyUnwrappedClosure(_)):
                            true
                        case let (.withNestedClosure(_), .withNestedClosure(_)):
                            true
                        case let (.withThrowingClosure(_), .withThrowingClosure(_)):
                            true
                        case let (.withAsyncClosure(_), .withAsyncClosure(_)):
                            true
                        case let (.withAsyncThrowingClosure(_), .withAsyncThrowingClosure(_)):
                            true
                        case let (.withMultipleClosures(_, lhs1, _, lhs3, _), .withMultipleClosures(_, rhs1, _, rhs3, _)):
                            lhs1 == rhs1 && lhs3 == rhs3
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForEnumWithCommandWithTypeAlias() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                public typealias CommandWith<T> = (T) -> Void

                @AutoEquatable enum RouteEnum {
                    case detailsView(
                        postID: Post.ID,
                        isInitiallyInteractive: Bool,
                        triggerAutoScrollAction: CommandWith<AutoScrollTrigger>
                    )
                    case listView(
                        categoryID: Category.ID,
                        onSelectionChanged: CommandWith<Item.ID>,
                        refreshAction: () -> Void
                    )
                    case simpleView(name: String)
                }
                """#,
                expandedSource: #"""
                public typealias CommandWith<T> = (T) -> Void

                enum RouteEnum {
                    case detailsView(
                        postID: Post.ID,
                        isInitiallyInteractive: Bool,
                        triggerAutoScrollAction: CommandWith<AutoScrollTrigger>
                    )
                    case listView(
                        categoryID: Category.ID,
                        onSelectionChanged: CommandWith<Item.ID>,
                        refreshAction: () -> Void
                    )
                    case simpleView(name: String)
                }

                extension RouteEnum: Equatable {
                    static func ==(lhs: RouteEnum, rhs: RouteEnum) -> Bool {
                        switch (lhs, rhs) {
                        case let (.detailsView(lhs0, lhs1, _), .detailsView(rhs0, rhs1, _)):
                            lhs0 == rhs0 && lhs1 == rhs1
                        case let (.listView(lhs0, _, _), .listView(rhs0, _, _)):
                            lhs0 == rhs0
                        case let (.simpleView(lhs0), .simpleView(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForPublicEnum() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable public enum TestEnum {
                    case simple
                    case detail(id: Int)
                }
                """#,
                expandedSource: #"""
                public enum TestEnum {
                    case simple
                    case detail(id: Int)

                    public static func ==(lhs: TestEnum, rhs: TestEnum) -> Bool {
                        switch (lhs, rhs) {
                        case (.simple, .simple):
                            true
                        case let (.detail(lhs0), .detail(rhs0)):
                            lhs0 == rhs0
                        default:
                            false
                        }
                    }
                }

                extension TestEnum: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForPublicStruct() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable public struct TestStruct {
                    let id: Int
                }
                """#,
                expandedSource: #"""
                public struct TestStruct {
                    let id: Int

                    public static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.id == rhs.id
                    }
                }

                extension TestStruct: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForPackageStruct() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable package struct TestStruct {
                    let id: Int
                }
                """#,
                expandedSource: #"""
                package struct TestStruct {
                    let id: Int

                    public static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.id == rhs.id
                    }
                }

                extension TestStruct: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForOpenClass() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable open class TestClass {
                    let id: Int
                }
                """#,
                expandedSource: #"""
                open class TestClass {
                    let id: Int

                    public static func ==(lhs: TestClass, rhs: TestClass) -> Bool {
                        lhs.id == rhs.id
                    }
                }

                extension TestClass: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForTypeInPublicExtension() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                public extension Outer {
                    @AutoEquatable
                    struct Inner {
                        let id: Int
                    }
                }
                """#,
                expandedSource: #"""
                public extension Outer {
                    struct Inner {
                        let id: Int

                        public static func ==(lhs: Inner, rhs: Inner) -> Bool {
                            lhs.id == rhs.id
                        }
                    }
                }

                extension Outer.Inner: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForTypeInPackageExtension() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                package extension Outer {
                    @AutoEquatable
                    struct Inner {
                        let id: Int
                    }
                }
                """#,
                expandedSource: #"""
                package extension Outer {
                    struct Inner {
                        let id: Int

                        public static func ==(lhs: Inner, rhs: Inner) -> Bool {
                            lhs.id == rhs.id
                        }
                    }
                }

                extension Outer.Inner: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForPublicStructWithIgnoring() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable(ignoring: ["CommandWith"])
                public struct TestStruct {
                    let id: Int
                    let action: CommandWith<Int>
                }
                """#,
                expandedSource: #"""
                public struct TestStruct {
                    let id: Int
                    let action: CommandWith<Int>

                    public static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.id == rhs.id
                    }
                }

                extension TestStruct: Equatable {
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForInternalStruct() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                @AutoEquatable internal struct TestStruct {
                    let id: Int
                }
                """#,
                expandedSource: #"""
                internal struct TestStruct {
                    let id: Int
                }

                extension TestStruct: Equatable {
                    static func ==(lhs: TestStruct, rhs: TestStruct) -> Bool {
                        lhs.id == rhs.id
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testAutoEquatableForExplicitPrivateTypeInPublicExtension() throws {
        #if canImport(UDFMacrosMacros)
            assertMacroExpansion(
                #"""
                public extension Outer {
                    @AutoEquatable
                    private struct Inner {
                        let id: Int
                    }
                }
                """#,
                expandedSource: #"""
                public extension Outer {
                    private struct Inner {
                        let id: Int
                    }
                }

                extension Outer.Inner: Equatable {
                    static func ==(lhs: Outer.Inner, rhs: Outer.Inner) -> Bool {
                        lhs.id == rhs.id
                    }
                }
                """#,
                macros: testMacros
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }
}
