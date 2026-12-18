enum AccountUpgradeResult: Equatable, Sendable {
    case upgraded(digest: String)
    case alreadyUpgraded
}
