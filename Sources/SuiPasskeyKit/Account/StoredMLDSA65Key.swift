#if compiler(>=6.2)
import Foundation

/// The versioned storage record of an ML-DSA-65 key. The key's Sui address names the Keychain item.
@available(iOS 26, macOS 26, visionOS 26, *)
struct StoredMLDSA65Key: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case secureEnclave
        case software
    }

    static let currentVersion = 1

    let version: Int
    let kind: Kind
    let keyRepresentation: Data

    init(_ signer: SecureEnclaveMLDSA65Signer) {
        version = Self.currentVersion
        kind = .secureEnclave
        keyRepresentation = signer.dataRepresentation
    }

    init(_ signer: SoftwareMLDSA65Signer) {
        version = Self.currentVersion
        kind = .software
        keyRepresentation = signer.seedRepresentation
    }

    func signer(address: SuiAddress) throws -> any MLDSA65Signing {
        guard version == Self.currentVersion else {
            throw MLDSA65KeyStoreError.corruptedKey(address: address)
        }
        let signer: any MLDSA65Signing = switch kind {
        case .secureEnclave:
            try SecureEnclaveMLDSA65Signer(dataRepresentation: keyRepresentation)
        case .software:
            try softwareSigner(address: address)
        }
        guard signer.address == address else {
            throw MLDSA65KeyStoreError.corruptedKey(address: address)
        }
        return signer
    }

    private func softwareSigner(address: SuiAddress) throws(MLDSA65KeyStoreError) -> SoftwareMLDSA65Signer {
        guard let signer = try? SoftwareMLDSA65Signer(seedRepresentation: keyRepresentation) else {
            throw .corruptedKey(address: address)
        }
        return signer
    }
}
#endif
