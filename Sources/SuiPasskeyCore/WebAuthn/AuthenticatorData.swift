internal import CryptoKit
import Foundation

struct AuthenticatorData: Equatable, Sendable {
    private static let relyingPartyIDHashLength = 32
    private static let minimumLength = 37

    let relyingPartyIDHash: Data
    let flags: AuthenticatorFlags
    let signatureCounter: UInt32
    let attestedCredentialData: AttestedCredentialData?

    init(rawValue: Data) throws(PasskeyError) {
        let bytes = [UInt8](rawValue)
        guard bytes.count >= Self.minimumLength else {
            throw .malformedAuthenticatorData
        }
        relyingPartyIDHash = Data(bytes[0..<Self.relyingPartyIDHashLength])
        flags = AuthenticatorFlags(rawValue: bytes[Self.relyingPartyIDHashLength])
        signatureCounter = bytes[(Self.relyingPartyIDHashLength + 1)..<Self.minimumLength].reduce(0) { $0 << 8 | UInt32($1) }
        if flags.contains(.attestedCredentialData) {
            attestedCredentialData = try AttestedCredentialData(bytes: bytes[Self.minimumLength...])
        } else {
            attestedCredentialData = nil
        }
    }

    func validate(relyingPartyID: String) throws(PasskeyError) {
        guard relyingPartyIDHash == Data(SHA256.hash(data: Data(relyingPartyID.utf8))) else {
            throw .relyingPartyMismatch
        }
        guard flags.contains(.userPresent) else {
            throw .userNotPresent
        }
        guard flags.contains(.userVerified) else {
            throw .userNotVerified
        }
    }
}
