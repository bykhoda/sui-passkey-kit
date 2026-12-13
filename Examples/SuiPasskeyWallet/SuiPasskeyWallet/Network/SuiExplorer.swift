import Foundation
import SuiPasskeyKit

/// Links to Suiscan pages of one network.
struct SuiExplorer: Sendable {
    private let network: String

    init(network: String) {
        self.network = network
    }

    func accountURL(_ address: SuiAddress) -> URL? {
        URL(string: "https://suiscan.xyz/\(network)/account/\(address)")
    }

    func transactionURL(digest: String) -> URL? {
        URL(string: "https://suiscan.xyz/\(network)/tx/\(digest)")
    }
}
