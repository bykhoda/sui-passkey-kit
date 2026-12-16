#if compiler(>=6.2)
import CryptoKit
import Foundation
import SuiPasskeyKit
import SuiPasskeyTestSupport
import Testing

@Suite("ML-DSA-65 signers")
struct MLDSA65SignerTests {
    private static let deviceKey = ConformanceVectors.shared.mldsa65.keys[0]
    private static let transaction = Data("transaction bytes".utf8)

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Restores the TS SDK key from its seed", .tags(.conformance), arguments: ConformanceVectors.shared.mldsa65.keys)
    func restoresTypeScriptKey(vector: MLDSA65KeyVector) throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: vector.seed)

        #expect(signer.publicKey.rawRepresentation == vector.publicKey)
        #expect(signer.address.description == vector.suiAddress)
        #expect(signer.seedRepresentation == vector.seed)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Signs the transaction intent digest")
    func signsTransactionIntent() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)

        let signature = try await signer.signTransaction(Self.transaction)

        #expect(signature.publicKey == signer.publicKey)
        #expect(signature.isValid(for: .transaction(Self.transaction), signer: signer.address))
        #expect(!signature.isValid(for: .personalMessage(Self.transaction), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Signs the personal message intent digest")
    func signsPersonalMessageIntent() async throws {
        let signer = try SoftwareMLDSA65Signer(seedRepresentation: Self.deviceKey.seed)

        let signature = try await signer.signPersonalMessage(Self.transaction)

        #expect(signature.isValid(for: .personalMessage(Self.transaction), signer: signer.address))
        #expect(!signature.isValid(for: .transaction(Self.transaction), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Generates distinct keys that restore from their seeds")
    func generatesRestorableKeys() throws {
        let first = try SoftwareMLDSA65Signer()
        let second = try SoftwareMLDSA65Signer()

        let restored = try SoftwareMLDSA65Signer(seedRepresentation: first.seedRepresentation)

        #expect(first.publicKey != second.publicKey)
        #expect(restored.publicKey == first.publicKey)
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Refuses a seed of another length", arguments: [0, 31, 33, 64])
    func refusesSeedOfAnotherLength(length: Int) {
        let error = #expect(throws: CryptoKitError.self) {
            try SoftwareMLDSA65Signer(seedRepresentation: Data(count: length))
        }
        guard case .incorrectParameterSize = error else {
            Issue.record("Expected incorrectParameterSize, got \(String(describing: error))")
            return
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Never returns a signature that does not verify", .tags(.security), arguments: [
        MLDSA65SignerStub.Output.truncated,
        .tampered,
        .signedByAnotherKey,
    ])
    func neverReturnsInvalidSignature(output: MLDSA65SignerStub.Output) async throws {
        let signer = try MLDSA65SignerStub(output: output)
        let expectedError: PasskeyError = output == .truncated ? .malformedMLDSA65Signature : .invalidSignature

        await #expect(throws: expectedError) {
            try await signer.signTransaction(Self.transaction)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Passes on the key's own error")
    func passesOnKeyError() async throws {
        let signer = try MLDSA65SignerStub(output: .failure)

        await #expect(throws: MLDSA65SignerStub.Failure()) {
            try await signer.signTransaction(Self.transaction)
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Signs with a Secure Enclave key", .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable))
    func signsWithSecureEnclaveKey() async throws {
        let signer = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])

        let signature = try await signer.signTransaction(Self.transaction)

        #expect(signature.isValid(for: .transaction(Self.transaction), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Restores a Secure Enclave key from its data representation", .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable))
    func restoresSecureEnclaveKey() async throws {
        let signer = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])

        let restored = try SecureEnclaveMLDSA65Signer(dataRepresentation: signer.dataRepresentation)
        let signature = try await restored.signTransaction(Self.transaction)

        #expect(restored.publicKey == signer.publicKey)
        #expect(signature.isValid(for: .transaction(Self.transaction), signer: signer.address))
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @Test("Never signs with altered Secure Enclave data", .tags(.security), .enabled(if: SecureEnclaveMLDSA65Signer.isAvailable))
    func neverSignsWithAlteredData() async throws {
        let signer = try SecureEnclaveMLDSA65Signer(accessControlFlags: [])
        let data = signer.dataRepresentation
        let embeddedKey = try #require(data.range(of: signer.publicKey.rawRepresentation))
        var altered = Data(data)
        altered[embeddedKey.lowerBound + 100] ^= 0xFF

        let restored = try SecureEnclaveMLDSA65Signer(dataRepresentation: altered)

        #expect(restored.publicKey != signer.publicKey)
        await #expect(throws: (any Error).self) {
            try await restored.signTransaction(Self.transaction)
        }
        #expect(throws: (any Error).self) {
            try SecureEnclaveMLDSA65Signer(dataRepresentation: Data(count: 40))
        }
    }
}
#endif
