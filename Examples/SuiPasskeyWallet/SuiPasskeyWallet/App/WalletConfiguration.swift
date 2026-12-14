import Foundation

/// Chooses the authenticator from the `SuiRelyingPartyID` Info.plist key, which `Local.xcconfig` sets.
struct WalletConfiguration: Equatable, Sendable {
    enum Authenticator: Equatable, Sendable {
        case platform(relyingPartyID: String)
        /// Only on the simulator: a device build without a relying party has no authenticator.
        case software
        case unavailable
    }

    static let relyingPartyIDKey = "SuiRelyingPartyID"
    static let softwareRelyingPartyID = "wallet.sui-passkey-kit.example"

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    let authenticator: Authenticator

    init(infoDictionary: [String: Any]? = Bundle.main.infoDictionary, isSimulator: Bool = Self.isSimulator) {
        let relyingPartyID = (infoDictionary?[Self.relyingPartyIDKey] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !relyingPartyID.isEmpty {
            authenticator = .platform(relyingPartyID: relyingPartyID)
        } else if isSimulator {
            authenticator = .software
        } else {
            authenticator = .unavailable
        }
    }
}
