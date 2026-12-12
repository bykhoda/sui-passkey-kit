import Foundation

/// A generic password item: its account attribute and its data.
struct KeychainItem: Equatable, Sendable {
    let account: String
    let data: Data
}
