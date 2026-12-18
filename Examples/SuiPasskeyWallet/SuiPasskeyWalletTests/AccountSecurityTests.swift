import SuiPasskeyKit
@testable import SuiPasskeyWallet
import Testing

@Suite("Account security")
struct AccountSecurityTests {
    @available(iOS 26, *)
    @Test("The passkey alone signs until this device saves a hybrid account")
    func passkey() async throws {
        let account = try await WalletFixtures.account()

        #expect(AccountSecurity(account: account.address, signers: [account.address], hybridAccount: nil) == .passkey)
    }

    @available(iOS 26, *)
    @Test("A saved hybrid account is an unfinished upgrade while the passkey still signs")
    func upgradeStarted() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)

        let beforeAdding = AccountSecurity(account: account.address, signers: [account.address], hybridAccount: hybridAccount)
        let afterAdding = AccountSecurity(
            account: account.address,
            signers: [account.address, hybridAccount.address],
            hybridAccount: hybridAccount
        )

        #expect(beforeAdding == .upgradeStarted(hybridAccount))
        #expect(afterAdding == .upgradeStarted(hybridAccount))
    }

    @available(iOS 26, *)
    @Test("The hybrid account alone signs once the passkey left the set")
    func hybrid() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)

        let security = AccountSecurity(account: account.address, signers: [hybridAccount.address], hybridAccount: hybridAccount)

        #expect(security == .hybrid(hybridAccount))
    }

    @available(iOS 26, *)
    @Test("Any address this device did not save is reported, including a hybrid account of another device")
    func otherSigners() async throws {
        let account = try await WalletFixtures.account()
        let hybridAccount = try WalletFixtures.hybridAccount(for: account)
        let other = try #require(WalletFixtures.recipient)

        let foreign = AccountSecurity(account: account.address, signers: [account.address, other], hybridAccount: hybridAccount)
        let elsewhere = AccountSecurity(account: account.address, signers: [hybridAccount.address], hybridAccount: nil)

        #expect(foreign == .otherSigners([other]))
        #expect(elsewhere == .otherSigners([hybridAccount.address]))
    }
}
