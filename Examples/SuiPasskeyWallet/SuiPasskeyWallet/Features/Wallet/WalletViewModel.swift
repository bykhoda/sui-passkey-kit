import Foundation
import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class WalletViewModel {
    static let fundingPollAttempts = 10
    static let fundingPollInterval = Duration.seconds(1)

    let account: PasskeyAccount
    let usesSoftwareAuthenticator: Bool

    var errorMessage: String?

    private(set) var balance: SUIAmount?
    private(set) var isFunding = false

    private let coins: any SuiCoinReading
    private let faucet: any DevnetFunding
    private let store: any PasskeyAccountStore
    private let explorer: SuiExplorer
    private let sleep: @Sendable (Duration) async throws -> Void

    @ObservationIgnored private weak var coordinator: (any WalletRoutable)?

    init(
        account: PasskeyAccount,
        coins: any SuiCoinReading,
        faucet: any DevnetFunding,
        store: any PasskeyAccountStore,
        explorer: SuiExplorer,
        usesSoftwareAuthenticator: Bool,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        coordinator: any WalletRoutable
    ) {
        self.account = account
        self.coins = coins
        self.faucet = faucet
        self.store = store
        self.explorer = explorer
        self.usesSoftwareAuthenticator = usesSoftwareAuthenticator
        self.sleep = sleep
        self.coordinator = coordinator
    }

    var accountURL: URL? {
        explorer.accountURL(account.address)
    }

    var canSend: Bool {
        (balance?.mist ?? 0) > 0
    }

    func refresh() async {
        do {
            balance = try await fetchBalance()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    /// Asks the faucet for SUI and polls until the balance grows, reporting when it does not in time.
    func requestSUI() async {
        guard !isFunding else {
            return
        }
        isFunding = true
        defer { isFunding = false }
        do {
            let previousBalance = try await fetchBalance()
            try await faucet.fund(account.address)
            for _ in 0..<Self.fundingPollAttempts {
                try await sleep(Self.fundingPollInterval)
                let currentBalance = try await fetchBalance()
                balance = currentBalance
                if currentBalance.mist > previousBalance.mist {
                    return
                }
            }
            errorMessage = "The faucet accepted the request, but the balance has not changed yet. Pull to refresh in a moment."
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    func openSend() {
        coordinator?.openSend()
    }

    func forget() async {
        do {
            try await store.removeAccount(credentialID: account.credentialID)
            coordinator?.closeWallet()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func fetchBalance() async throws -> SUIAmount {
        let coins = try await coins.suiCoins(owner: account.address)
        guard let total = SUIAmount.total(of: coins.map(\.balance)) else {
            throw BalanceOverflow()
        }
        return total
    }
}
