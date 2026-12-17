/// Errors raised by ``PasskeyAccountUpgrader``.
public enum PasskeyAccountUpgradeError: Error, Equatable, Sendable {
    /// The account's alias set holds the hybrid account and no longer the passkey.
    case alreadyUpgraded
    /// The account's alias set holds these addresses besides the passkey and the hybrid account,
    /// and the upgrade would leave them able to sign for it, so nothing was signed.
    case otherAliases([SuiAddress])
    /// The network did not show in time the alias set that the last transaction changed.
    /// The passkey still signs for the account, and running the upgrade again goes on from there.
    case aliasesOutOfDate
}
