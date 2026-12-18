import AuthenticationServices
import SuiPasskeyKit
import UIKit

struct WalletDependencies: Sendable {
    private static let softwareAccountService = "\(KeychainPasskeyAccountStore.defaultService).software"

    let authenticator: any PasskeyAuthenticating
    let store: any PasskeyAccountStore
    let hybridAccounts: any HybridAccountStoring
    let client: SuiGraphQLClient
    let faucet: any DevnetFunding
    let explorer: SuiExplorer
    let usesSoftwareAuthenticator: Bool

    /// Returns `nil` when the configuration offers no authenticator.
    @MainActor
    static func live(configuration: WalletConfiguration) -> WalletDependencies? {
        switch configuration.authenticator {
        case let .platform(relyingPartyID):
            WalletDependencies(
                authenticator: PlatformPasskeyAuthenticator(relyingPartyID: relyingPartyID, presentationAnchor: keyWindow),
                store: KeychainPasskeyAccountStore(),
                hybridAccounts: KeychainHybridAccountStore(),
                client: SuiGraphQLClient(network: .devnet),
                faucet: DevnetFaucet(),
                explorer: SuiExplorer(network: "devnet"),
                usesSoftwareAuthenticator: false
            )
        case .software:
            WalletDependencies(
                authenticator: SoftwarePasskeyAuthenticator(
                    relyingPartyID: WalletConfiguration.softwareRelyingPartyID,
                    keyStore: KeychainSoftwareKeyStore()
                ),
                store: KeychainPasskeyAccountStore(service: softwareAccountService, isSynchronizable: false),
                hybridAccounts: KeychainHybridAccountStore(),
                client: SuiGraphQLClient(network: .devnet),
                faucet: DevnetFaucet(),
                explorer: SuiExplorer(network: "devnet"),
                usesSoftwareAuthenticator: true
            )
        case .unavailable:
            nil
        }
    }

    @MainActor
    private static func keyWindow() -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard let scene else {
            preconditionFailure("A passkey ceremony needs a connected window scene")
        }
        return scene.keyWindow ?? ASPresentationAnchor(windowScene: scene)
    }
}
