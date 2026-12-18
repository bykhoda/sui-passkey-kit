import Foundation
import Observation
import SuiPasskeyKit

@MainActor
@Observable
final class WalletViewModel {
    static let pollAttempts = 10
    static let pollInterval = Duration.seconds(1)

    let account: PasskeyAccount
    let usesSoftwareAuthenticator: Bool
    let supportsHybridAccounts: Bool

    var errorMessage: String?

    private(set) var balance: SUIAmount?
    private(set) var isFunding = false
    private(set) var security: AccountSecurity?

    private let coins: any SuiCoinReading
    private let signers: any AccountSignerReading
    private let hybridAccounts: any HybridAccountStoring
    private let faucet: any DevnetFunding
    private let store: any PasskeyAccountStore
    private let explorer: SuiExplorer
    private let sleep: @Sendable (Duration) async throws -> Void

    @ObservationIgnored private weak var coordinator: (any WalletRoutable)?

    init(
        account: PasskeyAccount,
        coins: any SuiCoinReading,
        signers: any AccountSignerReading,
        hybridAccounts: any HybridAccountStoring,
        faucet: any DevnetFunding,
        store: any PasskeyAccountStore,
        explorer: SuiExplorer,
        usesSoftwareAuthenticator: Bool,
        supportsHybridAccounts: Bool,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        coordinator: any WalletRoutable
    ) {
        self.account = account
        self.coins = coins
        self.signers = signers
        self.hybridAccounts = hybridAccounts
        self.faucet = faucet
        self.store = store
        self.explorer = explorer
        self.usesSoftwareAuthenticator = usesSoftwareAuthenticator
        self.supportsHybridAccounts = supportsHybridAccounts
        self.sleep = sleep
        self.coordinator = coordinator
    }

    var accountURL: URL? {
        explorer.accountURL(account.address)
    }

    var hasBalance: Bool {
        (balance?.mist ?? 0) > 0
    }

    var canSend: Bool {
        hasBalance && signsOnThisDevice
    }

    var canUpgrade: Bool {
        guard
            supportsHybridAccounts,
            hasBalance
        else {
            return false
        }
        switch security {
        case .passkey, .upgradeStarted:
            return true
        case .hybrid, .otherSigners, nil:
            return false
        }
    }

    func refresh() async {
        await updateAccount()
    }

    func refreshAfterTransfer() async {
        let previousBalance = balance
        await poll(
            staleMessage: "The transfer went through, but the balance has not changed yet. Pull to refresh in a moment."
        ) { balance, _ in
            balance != previousBalance
        }
    }

    func refreshAfterUpgrade() async {
        await poll(
            staleMessage: "The upgrade went through, but the network does not show it yet. Pull to refresh in a moment."
        ) { _, security in
            guard case .hybrid = security else {
                return false
            }
            return true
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
            for _ in 0..<Self.pollAttempts {
                try await sleep(Self.pollInterval)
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
        guard case let .hybrid(hybridAccount) = security else {
            coordinator?.openSend(hybridAccount: nil)
            return
        }
        coordinator?.openSend(hybridAccount: hybridAccount)
    }

    func openUpgrade() {
        coordinator?.openUpgrade()
    }

    func forget() async {
        do {
            try await store.removeAccount(credentialID: account.credentialID)
            coordinator?.closeWallet()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private var signsOnThisDevice: Bool {
        switch security {
        case .passkey, .upgradeStarted:
            true
        case .hybrid:
            supportsHybridAccounts
        case .otherSigners, nil:
            false
        }
    }

    private func poll(staleMessage: String, until isUpdated: (SUIAmount, AccountSecurity) -> Bool) async {
        for attempt in 0..<Self.pollAttempts {
            if attempt > 0 {
                do {
                    try await sleep(Self.pollInterval)
                } catch {
                    errorMessage = ErrorMessage.text(for: error)
                    return
                }
            }
            guard await updateAccount() else {
                return
            }
            if let balance,
               let security,
               isUpdated(balance, security) {
                return
            }
        }
        errorMessage = staleMessage
    }

    @discardableResult
    private func updateAccount() async -> Bool {
        async let balanceRead = updateBalance()
        async let securityRead = updateSecurity()
        let (balanceUpdated, securityUpdated) = await (balanceRead, securityRead)
        return balanceUpdated && securityUpdated
    }

    private func updateBalance() async -> Bool {
        do {
            balance = try await fetchBalance()
            return true
        } catch {
            errorMessage = ErrorMessage.text(for: error)
            return false
        }
    }

    private func updateSecurity() async -> Bool {
        do {
            security = try await fetchSecurity()
            return true
        } catch {
            errorMessage = ErrorMessage.text(for: error)
            return false
        }
    }

    private func fetchSecurity() async throws -> AccountSecurity {
        async let signers = signers.signers(of: account.address)
        async let hybridAccount = hybridAccounts.hybridAccount(for: account.address)
        return try await AccountSecurity(account: account.address, signers: signers, hybridAccount: hybridAccount)
    }

    private func fetchBalance() async throws -> SUIAmount {
        let coins = try await coins.suiCoins(owner: account.address)
        guard let total = SUIAmount.total(of: coins.map(\.balance)) else {
            throw BalanceOverflow()
        }
        return total
    }
}
