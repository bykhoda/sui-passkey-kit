import Foundation
@testable import SuiPasskeyCore
import SuiFoundation
import SuiPasskeyTestSupport
import Testing

@Suite("Sui transaction data")
struct SuiTransactionDataTests {
    private static let paymentLimit = SuiGasData.maximumPaymentCount

    @Test("Serializes a SUI transfer like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.transfers)
    func serializesTransferLikeTypeScript(vector: TransferVector) throws {
        let sender = try #require(SuiAddress(vector.sender))
        let payment = try vector.gasPayment.map { try #require($0.reference) }
        let gasData = SuiGasData(payment: payment, owner: sender, price: vector.gasPrice, budget: vector.gasBudget)

        let transaction = SuiTransactionData.transferSUI(
            amount: try #require(UInt64(vector.amount)),
            to: try #require(SuiAddress(vector.recipient)),
            sender: sender,
            gasData: gasData
        )

        #expect(transaction.bcsRepresentation == vector.transactionData)
        #expect(transaction.digest == vector.digest)
    }

    @Test("Serializes a transfer of every coin like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.transferAll)
    func serializesTransferAllLikeTypeScript(vector: TransferAllVector) throws {
        let sender = try #require(SuiAddress(vector.sender))
        let payment = try vector.gasPayment.map { try #require($0.reference) }
        let gasData = SuiGasData(payment: payment, owner: sender, price: vector.gasPrice, budget: vector.gasBudget)

        let transaction = SuiTransactionData.transferAllSUI(
            to: try #require(SuiAddress(vector.recipient)),
            sender: sender,
            gasData: gasData
        )

        #expect(transaction.bcsRepresentation == vector.transactionData)
        #expect(transaction.digest == vector.digest)
    }

    @Test(
        "Serializes a sponsored transaction like the TS SDK",
        .tags(.conformance),
        arguments: ConformanceVectors.shared.sponsoredTransfers + ConformanceVectors.shared.sponsoredTransfersAll
    )
    func serializesSponsoredTransactionLikeTypeScript(vector: SponsoredTransferVector) throws {
        let gasData = try Self.gasData(of: vector)

        let transaction = SuiTransactionData(
            kind: SuiTransactionKind(bcsRepresentation: vector.transactionKind),
            sender: try #require(SuiAddress(vector.sender)),
            gasData: gasData
        )

        #expect(transaction.bcsRepresentation == vector.transactionData)
        #expect(transaction.digest == vector.digest)
    }

    @Test(
        "Reads the gas data of a transaction that runs the expected kind for the expected sender",
        arguments: ConformanceVectors.shared.sponsoredTransfers
    )
    func readsGasDataOfMatchingTransaction(vector: SponsoredTransferVector) throws {
        let transaction = SuiTransactionData(bcsRepresentation: vector.transactionData)
        let kind = SuiTransactionKind(bcsRepresentation: vector.transactionKind)

        let gasData = transaction.gasData(ifRunning: kind, for: try #require(SuiAddress(vector.sender)))

        #expect(try gasData == Self.gasData(of: vector))
    }

    @Test("Reads the gas data whatever expiration follows it")
    func readsGasDataBeforeAnyExpiration() throws {
        let vector = try #require(ConformanceVectors.shared.sponsoredTransfers.first)
        let epochExpiration = Data([0x01, 0x2A, 0, 0, 0, 0, 0, 0, 0])
        let transaction = SuiTransactionData(bcsRepresentation: vector.transactionData.dropLast() + epochExpiration)

        let gasData = transaction.gasData(
            ifRunning: SuiTransactionKind(bcsRepresentation: vector.transactionKind),
            for: try #require(SuiAddress(vector.sender))
        )

        #expect(try gasData == Self.gasData(of: vector))
    }

    @Test("Finds no gas data in a transaction that runs other commands or for another sender", .tags(.security))
    func findsNoGasDataInMismatchedTransaction() throws {
        let vector = try #require(ConformanceVectors.shared.sponsoredTransfers.first)
        let transaction = SuiTransactionData(bcsRepresentation: vector.transactionData)
        let kind = SuiTransactionKind(bcsRepresentation: vector.transactionKind)
        let sender = try #require(SuiAddress(vector.sender))
        let otherRecipient = SuiTransactionKind.transferSUI(
            amount: try #require(vector.amount.flatMap(UInt64.init)),
            to: .filled(with: 0xEE),
            from: try #require(vector.coins.first?.reference)
        )

        let truncated = SuiTransactionData(bcsRepresentation: vector.transactionData.prefix(200))
        let otherVersion = SuiTransactionData(bcsRepresentation: Data([0x01]) + vector.transactionData.dropFirst())
        #expect(transaction.gasData(ifRunning: otherRecipient, for: sender) == nil)
        #expect(transaction.gasData(ifRunning: kind, for: .filled(with: 0xEE)) == nil)
        #expect(truncated.gasData(ifRunning: kind, for: sender) == nil)
        #expect(otherVersion.gasData(ifRunning: kind, for: sender) == nil)
        let fullPayment = try Self.transaction(kind: kind, sender: sender, paymentCount: Self.paymentLimit)
        let excessivePayment = try Self.transaction(kind: kind, sender: sender, paymentCount: Self.paymentLimit + 1)
        #expect(fullPayment.gasData(ifRunning: kind, for: sender) != nil)
        #expect(excessivePayment.gasData(ifRunning: kind, for: sender) == nil)
    }

    @Test("Keeps bytes from another builder as they are")
    func wrapsForeignBytes() {
        let bytes = Data([0x00, 0x01, 0x02])

        #expect(SuiTransactionData(bcsRepresentation: bytes).bcsRepresentation == bytes)
    }

    @Test("Rejects object digests that are not 32 bytes", arguments: [0, 31, 33])
    func rejectsMalformedDigests(length: Int) throws {
        let objectID = try #require(SuiAddress(rawValue: Data(repeating: 1, count: SuiAddress.length)))

        #expect(SuiObjectReference(objectID: objectID, version: 1, digest: Data(repeating: 2, count: length)) == nil)
    }

    private static func transaction(kind: SuiTransactionKind, sender: SuiAddress, paymentCount: Int) throws -> SuiTransactionData {
        let digest = Data(repeating: 0x31, count: SuiObjectReference.digestLength)
        let reference = try #require(SuiObjectReference(objectID: .filled(with: 0x31), version: 1, digest: digest))
        let payment = Array(repeating: reference, count: paymentCount)
        let gasData = SuiGasData(payment: payment, owner: .filled(with: 0x5A), price: 1000, budget: 2_000_000)
        return SuiTransactionData(kind: kind, sender: sender, gasData: gasData)
    }

    private static func gasData(of vector: SponsoredTransferVector) throws -> SuiGasData {
        SuiGasData(
            payment: try vector.gasPayment.map { try #require($0.reference) },
            owner: try #require(SuiAddress(vector.sponsor)),
            price: vector.gasPrice,
            budget: vector.gasBudget
        )
    }
}
