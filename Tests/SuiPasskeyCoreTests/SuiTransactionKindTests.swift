import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Sui transaction kind")
struct SuiTransactionKindTests {
    @Test(
        "Serializes a transfer from the sender's coins like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.sponsoredTransfers
    )
    func serializesCoinTransferLikeTypeScript(vector: SponsoredTransferVector) throws {
        let coins = try vector.coins.map { try #require($0.reference) }

        let kind = SuiTransactionKind.transferSUI(
            amount: try #require(vector.amount.flatMap(UInt64.init)),
            to: try #require(SuiAddress(vector.recipient)),
            from: try #require(coins.first),
            merging: Array(coins.dropFirst())
        )

        #expect(kind.bcsRepresentation == vector.transactionKind)
    }

    @Test(
        "Serializes a transfer of every coin of the sender like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.sponsoredTransfersAll
    )
    func serializesCoinTransferAllLikeTypeScript(vector: SponsoredTransferVector) throws {
        let coins = try vector.coins.map { try #require($0.reference) }

        let kind = SuiTransactionKind.transferAllSUI(
            to: try #require(SuiAddress(vector.recipient)),
            from: try #require(coins.first),
            merging: Array(coins.dropFirst())
        )

        #expect(vector.amount == nil)
        #expect(kind.bcsRepresentation == vector.transactionKind)
    }

    @Test("Builds the commands of a gas coin transfer", .tags(.conformance), arguments: ConformanceVectors.shared.transfers)
    func serializesGasCoinTransferLikeTypeScript(vector: TransferVector) throws {
        let kind = SuiTransactionKind.transferSUI(
            amount: try #require(UInt64(vector.amount)),
            to: try #require(SuiAddress(vector.recipient))
        )

        #expect(vector.transactionData.dropFirst().starts(with: kind.bcsRepresentation))
    }

    @Test(
        "Serializes address alias calls like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.addressAliases.calls
    )
    func serializesAddressAliasCallLikeTypeScript(vector: AddressAliasCallVector) throws {
        let shared = try #require(vector.sharedObject.reference)
        let kind: SuiTransactionKind
        switch try #require(AddressAliasModule.Function(rawValue: vector.function)) {
        case .enable:
            #expect(shared.objectID == AddressAliasModule.stateObjectID)
            #expect(vector.alias == nil)
            kind = .enableAddressAliases(stateInitialSharedVersion: shared.initialSharedVersion)
        case .add:
            kind = .addAddressAlias(try #require(vector.alias.flatMap(SuiAddress.init)), to: shared)
        case .replaceAll:
            let addresses = try #require(vector.aliases).map { try #require(SuiAddress($0)) }
            kind = .replaceAddressAliases(
                with: addresses,
                in: shared
            )
        }

        #expect(kind.bcsRepresentation == vector.transactionKind)
    }

    @Test("Keeps bytes from another builder as they are")
    func wrapsForeignBytes() {
        let bytes = Data([0x00, 0x01, 0x02])

        #expect(SuiTransactionKind(bcsRepresentation: bytes).bcsRepresentation == bytes)
    }
}
