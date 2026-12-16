import CryptoKit
import Foundation
import SuiFoundation
import SuiPasskeyKit

struct SuiDevnetSponsor: SuiTransactionSponsor {
    private static let ed25519Flag: UInt8 = 0x00
    private static let gasBudget: UInt64 = 10_000_000

    let address: SuiAddress

    private let privateKey = Curve25519.Signing.PrivateKey()
    private let client: SuiGraphQLClient

    init(client: SuiGraphQLClient) throws {
        let flaggedKey = Data([Self.ed25519Flag]) + privateKey.publicKey.rawRepresentation
        guard let address = SuiAddress(rawValue: Blake2b.hash(flaggedKey, outputLength: SuiAddress.length)) else {
            throw URLError(.cannotDecodeRawData)
        }
        self.address = address
        self.client = client
    }

    func sponsor(_ kind: SuiTransactionKind, sender: SuiAddress) async throws -> SuiTransactionData {
        async let price = client.referenceGasPrice()
        let coins = try await client.suiCoins(owner: address)
        let gasData = SuiGasData(payment: coins.map(\.reference), owner: address, price: try await price, budget: Self.gasBudget)
        return SuiTransactionData(kind: kind, sender: sender, gasData: gasData)
    }

    func execute(_ transaction: SuiTransactionData, senderSignature: Data) async throws -> SuiTransactionEffects {
        let digest = IntentMessage.transaction(transaction.bcsRepresentation).digest
        let signature = try privateKey.signature(for: digest)
        let sponsorSignature = Data([Self.ed25519Flag]) + signature + privateKey.publicKey.rawRepresentation
        return try await client.execute(transaction, signatures: [senderSignature, sponsorSignature])
    }
}
