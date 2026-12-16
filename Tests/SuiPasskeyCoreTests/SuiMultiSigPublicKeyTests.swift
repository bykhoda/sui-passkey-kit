import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Multisig public key")
struct SuiMultiSigPublicKeyTests {
    private static let vectors = ConformanceVectors.shared

    @Test("Derives the committee address like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.multiSigs)
    func derivesAddressLikeTypeScript(vector: MultiSigVector) throws {
        let publicKey = try vector.makePublicKey()

        #expect(publicKey.suiAddress.description == vector.suiAddress)
        #expect(publicKey.threshold == vector.threshold)
        #expect(publicKey.members.map(\.weight) == vector.members.map(\.weight))
    }

    @Test("Gives the same keys in another order another address")
    func bindsAddressToMemberOrder() throws {
        let members = try Self.members(weights: [1, 1])

        let forward = try SuiMultiSigPublicKey(members: members, threshold: 2)
        let reversed = try SuiMultiSigPublicKey(members: members.reversed(), threshold: 2)

        #expect(forward.suiAddress != reversed.suiAddress)
    }

    @Test("Binds the address to the threshold and the weights")
    func bindsAddressToThresholdAndWeights() throws {
        let reference = try SuiMultiSigPublicKey(members: Self.members(weights: [1, 1]), threshold: 2)
        let lowerThreshold = try SuiMultiSigPublicKey(members: Self.members(weights: [1, 1]), threshold: 1)
        let heavierMember = try SuiMultiSigPublicKey(members: Self.members(weights: [2, 1]), threshold: 2)

        #expect(reference.suiAddress != lowerThreshold.suiAddress)
        #expect(reference.suiAddress != heavierMember.suiAddress)
    }

    @Test("Accepts the largest committee Sui allows")
    func acceptsLargestCommittee() throws {
        let members = try Self.distinctMLDSA65Members(count: SuiMultiSigPublicKey.maximumMemberCount)

        let publicKey = try SuiMultiSigPublicKey(members: members, threshold: UInt16(members.count))

        #expect(publicKey.members.count == SuiMultiSigPublicKey.maximumMemberCount)
    }

    @Test("Refuses committees that Sui would refuse", arguments: try SuiMultiSigPublicKeyTests.invalidCommittees())
    func refusesInvalidCommittee(committee: Committee) {
        #expect(throws: PasskeyError.invalidMultiSigPublicKey) {
            try SuiMultiSigPublicKey(members: committee.members, threshold: committee.threshold)
        }
    }

    @Test("Accepts signers whose weights reach the threshold, in any order")
    func acceptsAuthorizingSigners() throws {
        let members = try Self.members(weights: [2, 1])
        let publicKey = try SuiMultiSigPublicKey(members: members, threshold: 2)

        try publicKey.validate(signers: [members[0].publicKey])
        try publicKey.validate(signers: [members[1].publicKey, members[0].publicKey])
    }

    @Test("Refuses signers that cannot authorize a transaction")
    func refusesUnauthorizedSigners() throws {
        let members = try Self.members(weights: [1, 1])
        let publicKey = try SuiMultiSigPublicKey(members: members, threshold: 2)
        let outsider = try Self.distinctMLDSA65Members(count: 1)[0].publicKey

        #expect(throws: PasskeyError.signerMismatch) {
            try publicKey.validate(signers: [members[0].publicKey, outsider])
        }
        #expect(throws: PasskeyError.malformedMultiSigSignature) {
            try publicKey.validate(signers: [members[0].publicKey, members[0].publicKey])
        }
        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try publicKey.validate(signers: [members[1].publicKey])
        }
        #expect(throws: PasskeyError.insufficientSignatureWeight) {
            try publicKey.validate(signers: [])
        }
    }
}

extension SuiMultiSigPublicKeyTests {
    struct Committee: Sendable, CustomStringConvertible {
        let name: String
        let members: [SuiMultiSigPublicKey.Member]
        let threshold: UInt16

        var description: String {
            name
        }
    }

    static func invalidCommittees() throws -> [Committee] {
        let pair = try members(weights: [1, 1])
        return [
            Committee(name: "no members", members: [], threshold: 1),
            Committee(
                name: "eleven members",
                members: try distinctMLDSA65Members(count: SuiMultiSigPublicKey.maximumMemberCount + 1),
                threshold: 1
            ),
            Committee(name: "zero threshold", members: pair, threshold: 0),
            Committee(name: "zero weight", members: try members(weights: [0, 1]), threshold: 1),
            Committee(name: "repeated key", members: [pair[0], pair[0]], threshold: 2),
            Committee(name: "repeated key with another weight", members: [pair[0], member(pair[0].publicKey, weight: 2)], threshold: 2),
            Committee(name: "unreachable threshold", members: pair, threshold: 3),
        ]
    }

    static func members(weights: [UInt8]) throws -> [SuiMultiSigPublicKey.Member] {
        let passkey = try PasskeyPublicKey(compressedRepresentation: vectors.publicKey.compressed)
        let device = try MLDSA65PublicKey(rawRepresentation: vectors.mldsa65.keys[0].publicKey)
        return zip([SuiMultiSigPublicKey.PublicKey.passkey(passkey), .mldsa65(device)], weights).map { publicKey, weight in
            SuiMultiSigPublicKey.Member(publicKey: publicKey, weight: weight)
        }
    }

    static func distinctMLDSA65Members(count: Int) throws -> [SuiMultiSigPublicKey.Member] {
        try (0..<count).map { index in
            let key = try MLDSA65PublicKey(rawRepresentation: Data(repeating: UInt8(index), count: MLDSA65PublicKey.rawLength))
            return SuiMultiSigPublicKey.Member(publicKey: .mldsa65(key), weight: 1)
        }
    }

    private static func member(_ publicKey: SuiMultiSigPublicKey.PublicKey, weight: UInt8) -> SuiMultiSigPublicKey.Member {
        SuiMultiSigPublicKey.Member(publicKey: publicKey, weight: weight)
    }
}
