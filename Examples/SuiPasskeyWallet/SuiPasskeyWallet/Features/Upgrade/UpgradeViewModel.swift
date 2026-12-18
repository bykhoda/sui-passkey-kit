import Foundation
import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class UpgradeViewModel {
    let usesSoftwareDeviceKey: Bool

    var errorMessage: String?

    private(set) var isUpgrading = false
    private(set) var result: AccountUpgradeResult?

    private let account: PasskeyAccount
    private let upgrader: any AccountUpgrading
    private let explorer: SuiExplorer

    @ObservationIgnored private weak var coordinator: (any UpgradeRoutable)?

    init(
        account: PasskeyAccount,
        upgrader: any AccountUpgrading,
        explorer: SuiExplorer,
        usesSoftwareDeviceKey: Bool,
        coordinator: any UpgradeRoutable
    ) {
        self.account = account
        self.upgrader = upgrader
        self.explorer = explorer
        self.usesSoftwareDeviceKey = usesSoftwareDeviceKey
        self.coordinator = coordinator
    }

    var canUpgrade: Bool {
        !isUpgrading && result == nil
    }

    var transactionURL: URL? {
        guard case let .upgraded(digest) = result else {
            return nil
        }
        return explorer.transactionURL(digest: digest)
    }

    func upgrade() async {
        guard canUpgrade else {
            return
        }
        isUpgrading = true
        do {
            result = try await upgrader.upgrade(account)
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
        isUpgrading = false
        guard result != nil else {
            await coordinator?.didFailUpgrade()
            return
        }
        await coordinator?.didUpgrade()
    }

    func close() {
        coordinator?.closeUpgrade()
    }
}

extension UpgradeViewModel: Identifiable {}
