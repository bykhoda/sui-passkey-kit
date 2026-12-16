import Foundation
import SuiPasskeyKit

extension MultiSigVector {
    public var serializedSignatureData: Data {
        get throws {
            try Self.decodedBase64(serializedSignature)
        }
    }

    public func makeIntentMessage() -> IntentMessage {
        .transaction(payload)
    }

    public func makePublicKey() throws -> SuiMultiSigPublicKey {
        let members = try members.map { member in
            SuiMultiSigPublicKey.Member(publicKey: try member.makePublicKey(), weight: member.weight)
        }
        return try SuiMultiSigPublicKey(members: members, threshold: threshold)
    }

    public func makeMemberSignatures() throws -> [SuiMultiSigSignature.Signature] {
        try memberSignatures.map { encoded in
            let serialized = try Self.decodedBase64(encoded)
            if serialized.first == 0x07 {
                return .mldsa65(try MLDSA65Signature(serializedRepresentation: serialized))
            }
            return .passkey(try PasskeySignature(serializedRepresentation: serialized))
        }
    }

    public func makeSignature() throws -> SuiMultiSigSignature {
        try SuiMultiSigSignature(serializedRepresentation: serializedSignatureData)
    }

    private static func decodedBase64(_ string: String) throws -> Data {
        guard let data = Data(base64Encoded: string) else {
            throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: [], debugDescription: "Expected base64"))
        }
        return data
    }
}

extension MultiSigVector.Member {
    public func makePublicKey() throws -> SuiMultiSigPublicKey.PublicKey {
        if scheme == "MLDSA65" {
            return .mldsa65(try MLDSA65PublicKey(rawRepresentation: publicKey))
        }
        return .passkey(try PasskeyPublicKey(compressedRepresentation: publicKey))
    }
}
