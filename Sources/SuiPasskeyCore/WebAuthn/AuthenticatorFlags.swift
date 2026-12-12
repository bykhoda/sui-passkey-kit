struct AuthenticatorFlags: OptionSet, Sendable {
    static let userPresent = AuthenticatorFlags(rawValue: 1 << 0)
    static let userVerified = AuthenticatorFlags(rawValue: 1 << 2)
    static let backupEligible = AuthenticatorFlags(rawValue: 1 << 3)
    static let backedUp = AuthenticatorFlags(rawValue: 1 << 4)
    static let attestedCredentialData = AuthenticatorFlags(rawValue: 1 << 6)
    static let extensionData = AuthenticatorFlags(rawValue: 1 << 7)

    let rawValue: UInt8
}
