#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport

@available(iOS 26, macOS 26, visionOS 26, *)
struct HybridAccountFixture {
    enum Pair: String, CaseIterable, Sendable {
        case passkeyAndDevice
        case passkeyAndBackup
        case deviceAndBackup
    }

    let authenticator: SoftwarePasskeyAuthenticatorFake
    let passkey: PasskeySigner
    let device: SoftwareMLDSA65Signer
    let backup: SoftwareMLDSA65Signer
    let account: HybridAccount

    init() throws {
        authenticator = try SoftwarePasskeyAuthenticatorFake()
        passkey = Self.passkeySigner(authenticator)
        device = try SoftwareMLDSA65Signer(seedRepresentation: ConformanceVectors.shared.mldsa65.keys[0].seed)
        backup = try SoftwareMLDSA65Signer(seedRepresentation: ConformanceVectors.shared.mldsa65.keys[1].seed)
        account = try HybridAccount(
            passkeyPublicKey: authenticator.publicKey,
            devicePublicKey: device.publicKey,
            backupPublicKey: backup.publicKey
        )
    }

    func members(_ pair: Pair) -> [HybridSigner.Member] {
        switch pair {
        case .passkeyAndDevice:
            [.passkey(passkey), .mldsa65(device)]
        case .passkeyAndBackup:
            [.passkey(passkey), .mldsa65(backup)]
        case .deviceAndBackup:
            [.mldsa65(backup), .mldsa65(device)]
        }
    }

    static func passkeySigner(_ authenticator: SoftwarePasskeyAuthenticatorFake) -> PasskeySigner {
        let account = PasskeyAccount(
            credentialID: authenticator.credentialID,
            publicKey: authenticator.publicKey,
            relyingPartyID: authenticator.relyingPartyID,
            userName: "alice"
        )
        return PasskeySigner(account: account, authenticator: authenticator)
    }
}
#endif
