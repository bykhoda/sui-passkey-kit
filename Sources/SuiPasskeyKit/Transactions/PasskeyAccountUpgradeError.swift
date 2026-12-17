/// Errors raised by ``PasskeyAccountUpgrader``.
public enum PasskeyAccountUpgradeError: Error, Equatable, Sendable {
    /// The account's alias set holds the hybrid account and no longer the passkey.
    /// A run whose last transaction landed before an error ends here, so the upgrade is done.
    case alreadyUpgraded
    /// The account's alias set holds these addresses besides the passkey and the hybrid account,
    /// and the upgrade would leave them able to sign for it, so nothing was signed.
    /// Addresses the user never added mean someone else can sign for the account.
    case otherAliases([SuiAddress])
    /// The network did not show in time the alias set that the last transaction changed.
    /// The passkey still signs for the account, and running the upgrade again goes on from there.
    case aliasesOutOfDate
}
