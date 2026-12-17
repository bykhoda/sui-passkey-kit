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
