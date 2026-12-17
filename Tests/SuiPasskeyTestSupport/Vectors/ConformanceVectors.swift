import Foundation
import SuiFoundation

/// Reference values produced by the official Sui TypeScript SDK.
///
/// Regenerate with `npm run generate` inside `Tools/VectorGenerator`.
public struct ConformanceVectors: Decodable, Sendable {
    public static let shared = load()

    public let relyingPartyID: String
    public let origin: String
    public let credentialID: Data
    public let publicKey: PublicKeyVector
    public let registration: RegistrationVector
    public let signing: [SigningVector]
    public let transfers: [TransferVector]
    public let sponsoredTransfers: [SponsoredTransferVector]
    public let mldsa65: MLDSA65Vectors
    public let multiSigs: [MultiSigVector]
    public let transferAll: [TransferAllVector]
    public let sponsoredTransfersAll: [SponsoredTransferVector]
    public let addressAliases: AddressAliasVectors
    public let moveCalls: [MoveCallVector]
    public let blake2b: [Blake2bVector]
    public let uleb128: [ULEB128Vector]

    private static func load() -> ConformanceVectors {
        guard let url = Bundle.module.url(forResource: "ConformanceVectors", withExtension: "json") else {
            fatalError("ConformanceVectors.json is missing from the test support bundle")
        }
        let decoder = JSONDecoder()
        decoder.dataDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            guard let data = Data(hexString: try container.decode(String.self)) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected a hexadecimal string")
            }
            return data
        }
        do {
            return try decoder.decode(ConformanceVectors.self, from: Data(contentsOf: url))
        } catch {
            fatalError("ConformanceVectors.json could not be decoded: \(error)")
        }
    }
}
