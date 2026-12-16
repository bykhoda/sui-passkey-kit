#if compiler(>=6.2)
import Foundation
import SuiPasskeyKit

/// Signs with a software key, then hands back what a faulty or hostile key would return.
@available(iOS 26, macOS 26, visionOS 26, *)
struct MLDSA65SignerStub: MLDSA65Signing {
    enum Output: Sendable, CustomStringConvertible {
        case truncated
        case tampered
        case signedByAnotherKey
        case failure

        var description: String {
            switch self {
            case .truncated:
                "truncated"
            case .tampered:
                "tampered"
            case .signedByAnotherKey:
                "signed by another key"
            case .failure:
                "failure"
            }
        }
    }

    struct Failure: Error, Equatable {}

    let publicKey: MLDSA65PublicKey

    private let key: SoftwareMLDSA65Signer
    private let otherKey: SoftwareMLDSA65Signer
    private let output: Output

    init(output: Output) throws {
        key = try SoftwareMLDSA65Signer()
        otherKey = try SoftwareMLDSA65Signer()
        publicKey = key.publicKey
        self.output = output
    }

    func signature(for digest: Data) throws -> Data {
        switch output {
        case .truncated:
            try key.signature(for: digest).dropLast()
        case .tampered:
            try Self.flippingFirstByte(of: key.signature(for: digest))
        case .signedByAnotherKey:
            try otherKey.signature(for: digest)
        case .failure:
            throw Failure()
        }
    }

    private static func flippingFirstByte(of signature: Data) -> Data {
        var tampered = Data(signature)
        tampered[0] ^= 0xFF
        return tampered
    }
}
#endif
