import Foundation

/// Moves a passkey account to a ``HybridAccount`` in place, so its address, coins and objects stay
/// and only the hybrid account's members sign for it afterwards.
public struct PasskeyAccountUpgrader: Sendable {
    private static let defaultAliasReadInterval: Duration = .milliseconds(500)
    private static let defaultMaximumAliasReads = 20

    private let account: SuiAddress
    private let hybridAddress: SuiAddress
    private let passkeySender: PasskeyTransactionSender
    private let hybridSender: PasskeyTransactionSender
    private let client: any SuiTransactionClient
    private let aliasReadInterval: Duration
    private let maximumAliasReads: Int

    init(
        passkey: any SuiTransactionSigning,
        hybrid: any SuiTransactionSigning,
        client: any SuiTransactionClient,
        aliasReadInterval: Duration,
        maximumAliasReads: Int
    ) {
        account = passkey.sender
        hybridAddress = hybrid.sender
        passkeySender = PasskeyTransactionSender(
            signer: passkey,
            client: client
        )
        hybridSender = PasskeyTransactionSender(
            signer: hybrid,
            account: passkey.sender,
            client: client
        )
        self.client = client
        self.aliasReadInterval = aliasReadInterval
        self.maximumAliasReads = maximumAliasReads
    }

    /// Adds the hybrid account to the alias set of the passkey account, then sets the alias set to the hybrid account
    /// alone in a transaction the hybrid account signs, and returns the effects of that transaction.
    ///
    /// The passkey signs a transaction that enables aliases, unless the account already did, and one that adds
    /// the hybrid account, unless it is already there. The account pays gas for each. The passkey leaves the set only
    /// through a transaction the network accepted from the hybrid account. The last transaction replaces the whole set,
    /// so no address the network did not report keeps signing for the account.
    ///
    /// Steps already done are skipped, so the upgrade can run again after any error. An error from the last
    /// transaction may come after the network applied it; the next run then throws
    /// ``PasskeyAccountUpgradeError/alreadyUpgraded``, and the hybrid account signs for the account.
    ///
    /// - Throws: ``PasskeyAccountUpgradeError`` when the alias set does not allow the upgrade or did not show a change
    ///   in time, ``PasskeyTransactionError`` when a transaction is refused before or after signing,
    ///   and ``SuiGraphQLError`` when the node rejects a request, such as a signature it does not accept.
    public func upgrade() async throws -> SuiTransactionEffects {
        var aliases = try await client.addressAliases(of: account)
        try check(aliases)
        if !aliases.isEnabled {
            let version = try await client.addressAliasStateVersion()
            _ = try await passkeySender.execute(.enableAddressAliases(stateInitialSharedVersion: version))
            aliases = try await updatedAliases { $0.isEnabled }
        }
        guard let object = aliases.object else {
            throw PasskeyAccountUpgradeError.aliasesOutOfDate
        }
        if !aliases.aliases.contains(hybridAddress) {
            _ = try await passkeySender.execute(.addAddressAlias(hybridAddress, to: object))
            aliases = try await updatedAliases { $0.aliases.contains(hybridAddress) }
        }
        return try await hybridSender.execute(
            .replaceAddressAliases(
                with: [hybridAddress],
                in: object
            )
        )
    }

    private func check(_ aliases: SuiAddressAliases) throws {
        let others = aliases.aliases.filter { $0 != account && $0 != hybridAddress }
        guard others.isEmpty else {
            throw PasskeyAccountUpgradeError.otherAliases(others)
        }
        guard aliases.aliases.contains(account) else {
            throw PasskeyAccountUpgradeError.alreadyUpgraded
        }
    }

    private func updatedAliases(where isUpdated: (SuiAddressAliases) -> Bool) async throws -> SuiAddressAliases {
        for _ in 0..<maximumAliasReads {
            try await Task.sleep(for: aliasReadInterval)
            let aliases = try await client.addressAliases(of: account)
            if isUpdated(aliases) {
                try check(aliases)
                return aliases
            }
        }
        throw PasskeyAccountUpgradeError.aliasesOutOfDate
    }
}

#if compiler(>=6.2)
@available(iOS 26, macOS 26, visionOS 26, *)
extension PasskeyAccountUpgrader {
    /// Creates an upgrader that moves the account of `passkey` to the hybrid account of `hybrid`.
    ///
    /// `hybrid` signs the transaction that removes the passkey, so give it the members that sign in daily use.
    public init(passkey: PasskeySigner, hybrid: HybridSigner, client: SuiGraphQLClient) {
        self.init(
            passkey: passkey,
            hybrid: hybrid,
            client: client,
            aliasReadInterval: Self.defaultAliasReadInterval,
            maximumAliasReads: Self.defaultMaximumAliasReads
        )
    }
}
#endif
