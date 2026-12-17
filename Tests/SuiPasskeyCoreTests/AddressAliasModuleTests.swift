import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Address alias module")
struct AddressAliasModuleTests {
    @Test("Keeps the alias state at its system address")
    func locatesAliasState() {
        #expect(AddressAliasModule.stateObjectID.description == ConformanceVectors.shared.addressAliases.stateObjectId)
    }

    @Test("Names the alias set type the way the GraphQL service prints it")
    func namesAliasesType() {
        let framework = "0x" + String(repeating: "0", count: 63) + "2"

        #expect(AddressAliasModule.aliasesType == framework + "::address_alias::AddressAliases")
    }

    @Test("Names generic types with their type parameters")
    func namesGenericType() {
        let key = MoveStructTag(
            address: .suiFramework,
            module: "address_alias",
            name: "AliasKey"
        )
        let wrapper = MoveStructTag(
            address: .suiFramework,
            module: "derived_object",
            name: "DerivedObjectKey",
            typeParameters: [key, key]
        )

        #expect(wrapper.description == "\(SuiAddress.suiFramework)::derived_object::DerivedObjectKey<\(key), \(key)>")
    }

    @Test(
        "Derives the object that holds the aliases of an address like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.addressAliases.objects
    )
    func derivesAliasesObjectLikeTypeScript(vector: AddressAliasObjectVector) throws {
        let owner = try #require(SuiAddress(vector.owner))

        #expect(AddressAliasModule.aliasesObjectID(of: owner).description == vector.objectId)
    }

    @Test("Derives a different object for every address")
    func derivesDistinctObjects() throws {
        let owners = try ConformanceVectors.shared.addressAliases.objects.map { try #require(SuiAddress($0.owner)) }

        #expect(Set(owners.map(AddressAliasModule.aliasesObjectID(of:))).count == owners.count)
    }
}
