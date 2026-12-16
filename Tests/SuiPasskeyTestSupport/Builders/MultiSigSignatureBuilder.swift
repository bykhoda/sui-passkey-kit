import Foundation
import SuiFoundation
import SuiPasskeyKit

/// Assembles serialized multisig signatures from raw parts, including ones Sui would refuse.
public struct MultiSigSignatureBuilder: Sendable {
    public enum MemberSignature: Sendable {
        case passkey(Data)
        case mldsa65(Data)
        case variant(Int, payload: Data)
    }

    public struct Member: Sendable {
        public let variant: Int
        public let publicKey: Data
        public let weight: UInt8

        public init(variant: Int, publicKey: Data, weight: UInt8) {
            self.variant = variant
            self.publicKey = publicKey
            self.weight = weight
        }
    }

    public var flag: UInt8 = 0x03
    public var signatures: [MemberSignature]
    public var bitmap: UInt16
    public var committee: Data

    public init(signatures: [MemberSignature], bitmap: UInt16, committee: Data) {
        self.signatures = signatures
        self.bitmap = bitmap
        self.committee = committee
    }

    /// Takes the member signatures of `signature` as they are and lets the caller pick the bitmap and the committee.
    public init(signature: SuiMultiSigSignature, bitmap: UInt16, committee: Data) {
        let parts = signature.signatures.map { member in
            switch member {
            case .passkey(let signature):
                MemberSignature.passkey(signature.serializedRepresentation)
            case .mldsa65(let signature):
                MemberSignature.mldsa65(signature.rawRepresentation)
            }
        }
        self.init(signatures: parts, bitmap: bitmap, committee: committee)
    }

    /// Encodes a committee from raw members, without the checks a committee must pass.
    public static func committee(members: [Member], threshold: UInt16) -> Data {
        var encoder = BCSEncoder()
        encoder.encode(uleb128: members.count)
        for member in members {
            encoder.encode(uleb128: member.variant)
            encoder.encode(rawBytes: member.publicKey)
            encoder.encode(byte: member.weight)
        }
        encoder.encode(uint16: threshold)
        return encoder.data
    }

    public func build() -> Data {
        var encoder = BCSEncoder()
        encoder.encode(byte: flag)
        encoder.encode(uleb128: signatures.count)
        for signature in signatures {
            switch signature {
            case .passkey(let serialized):
                encoder.encode(uleb128: 4)
                encoder.encode(byteVector: serialized)
            case .mldsa65(let raw):
                encoder.encode(uleb128: 5)
                encoder.encode(rawBytes: raw)
            case let .variant(index, payload):
                encoder.encode(uleb128: index)
                encoder.encode(rawBytes: payload)
            }
        }
        encoder.encode(uint16: bitmap)
        encoder.encode(rawBytes: committee)
        return encoder.data
    }
}
