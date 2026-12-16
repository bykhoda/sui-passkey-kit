import Foundation

/// A Sui account that a passkey and ML-DSA-65 keys control together, so that breaking the passkey's P-256 key
/// alone cannot move its funds.
///
/// Each key adds a weight of 1 toward a threshold of 2: the passkey and the device key sign in daily use,
/// and the backup key signs with either of them to recover the account.
public struct HybridAccount: Hashable, Sendable {
    /// The passkey's public key.
    public let passkeyPublicKey: PasskeyPublicKey
    /// The public key of the ML-DSA-65 key kept on the device.
    public let devicePublicKey: MLDSA65PublicKey
    /// The public key of the ML-DSA-65 key kept off the device for recovery, if any.
    public let backupPublicKey: MLDSA65PublicKey?
    /// The multisig committee of the keys, which derives the address and checks signatures.
    public let committee: SuiMultiSigPublicKey

    private static let memberWeight: UInt8 = 1
    private static let threshold: UInt16 = 2

    /// Creates the account of a passkey, a device key and, for recovery, a backup key.
    ///
    /// Without a backup key, losing either the passkey or the device key loses the account.
    ///
    /// - Throws: ``PasskeyError/invalidMultiSigPublicKey`` when the device and backup keys are the same.
    public init(
        passkeyPublicKey: PasskeyPublicKey,
        devicePublicKey: MLDSA65PublicKey,
        backupPublicKey: MLDSA65PublicKey? = nil
    ) throws(PasskeyError) {
        let keys: [SuiMultiSigPublicKey.PublicKey] = [.passkey(passkeyPublicKey), .mldsa65(devicePublicKey)]
            + (backupPublicKey.map { [.mldsa65($0)] } ?? [])
        committee = try SuiMultiSigPublicKey(
            members: keys.map { SuiMultiSigPublicKey.Member(publicKey: $0, weight: Self.memberWeight) },
            threshold: Self.threshold
        )
        self.passkeyPublicKey = passkeyPublicKey
        self.devicePublicKey = devicePublicKey
        self.backupPublicKey = backupPublicKey
    }

    /// The Sui address of the committee.
    public var address: SuiAddress {
        committee.suiAddress
    }
}

// MARK: - Codable

extension HybridAccount: Codable {
    private enum CodingKeys: String, CodingKey {
        case passkeyPublicKey
        case devicePublicKey
        case backupPublicKey
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            passkeyPublicKey: container.decode(PasskeyPublicKey.self, forKey: .passkeyPublicKey),
            devicePublicKey: container.decode(MLDSA65PublicKey.self, forKey: .devicePublicKey),
            backupPublicKey: container.decode(MLDSA65PublicKey?.self, forKey: .backupPublicKey)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(passkeyPublicKey, forKey: .passkeyPublicKey)
        try container.encode(devicePublicKey, forKey: .devicePublicKey)
        try container.encode(backupPublicKey, forKey: .backupPublicKey)
    }
}
