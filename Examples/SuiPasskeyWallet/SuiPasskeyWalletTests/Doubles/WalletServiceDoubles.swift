import Foundation
import SuiPasskeyKit
@testable import SuiPasskeyWallet

struct TransferRequest: Equatable {
    let amount: UInt64
    let recipient: SuiAddress
}

actor SUITransferSpy: SUITransferring {
    private(set) var requests: [TransferRequest] = []

    private let result: Result<SuiTransactionEffects, any Error>

    init(result: Result<SuiTransactionEffects, any Error>) {
        self.result = result
    }

    func transferSUI(amount: UInt64, to recipient: SuiAddress) throws -> SuiTransactionEffects {
        requests.append(TransferRequest(amount: amount, recipient: recipient))
        return try result.get()
    }
}

/// Answers each balance request with the next balance of a script, repeating the last one.
actor SuiCoinReaderStub: SuiCoinReading {
    private(set) var requestCount = 0

    private let balances: [UInt64]

    init(balances: [UInt64]) {
        self.balances = balances
    }

    func suiCoins(owner: SuiAddress) -> [SuiCoin] {
        defer { requestCount += 1 }
        guard let balance = balances.indices.contains(requestCount) ? balances[requestCount] : balances.last else {
            return []
        }
        guard let reference = SuiObjectReference(objectID: owner, version: 1, digest: Data(count: 32)) else {
            preconditionFailure("A 32-byte digest is a valid object digest")
        }
        return [SuiCoin(reference: reference, balance: balance)]
    }
}

actor DevnetFundingSpy: DevnetFunding {
    private(set) var recipients: [SuiAddress] = []

    private let error: (any Error)?

    init(error: (any Error)? = nil) {
        self.error = error
    }

    func fund(_ recipient: SuiAddress) throws {
        recipients.append(recipient)
        if let error {
            throw error
        }
    }
}

enum WalletFixtures {
    static let explorer = SuiExplorer(network: "devnet")
    static let recipient = SuiAddress(rawValue: Data(repeating: 0xAB, count: SuiAddress.length))
    static let recipientText = "0x" + String(repeating: "ab", count: SuiAddress.length)

    static func effects(digest: String = "digest") -> SuiTransactionEffects {
        SuiTransactionEffects(
            digest: digest,
            status: .success,
            gasUsed: SuiGasCostSummary(computationCost: 0, storageCost: 0, storageRebate: 0)
        )
    }

    static func authenticator() -> SoftwarePasskeyAuthenticator {
        SoftwarePasskeyAuthenticator(relyingPartyID: WalletConfiguration.softwareRelyingPartyID, keyStore: InMemorySoftwareKeyStore())
    }

    @available(iOS 26, *)
    static func hybridAccount(for account: PasskeyAccount) throws -> HybridAccount {
        try HybridAccount(passkeyPublicKey: account.publicKey, devicePublicKey: SoftwareMLDSA65Signer().publicKey)
    }

    static func account() async throws -> PasskeyAccount {
        try await PasskeyRegistrar(authenticator: authenticator(), store: InMemoryAccountStore()).register(userName: "alice")
    }
}
