#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport

@available(iOS 26, macOS 26, visionOS 26, *)
struct HybridKeys {
    let client = SuiGraphQLClient(network: .devnet)
    let passkey: PasskeySigner
    let device: SoftwareMLDSA65Signer
    let backup: SoftwareMLDSA65Signer
    let account: HybridAccount

    init() throws {
        let authenticator = try SoftwarePasskeyAuthenticatorFake()
        passkey = PasskeySigner(account: authenticator.account(userName: "devnet"), authenticator: authenticator)
        device = try SoftwareMLDSA65Signer()
        backup = try SoftwareMLDSA65Signer()
        account = try HybridAccount(
            passkeyPublicKey: authenticator.publicKey,
            devicePublicKey: device.publicKey,
            backupPublicKey: backup.publicKey
        )
    }
}
#endif
