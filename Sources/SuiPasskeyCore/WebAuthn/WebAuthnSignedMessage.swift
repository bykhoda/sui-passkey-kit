internal import CryptoKit
import Foundation

struct WebAuthnSignedMessage: Sendable {
    let rawValue: Data

    init(authenticatorData: Data, clientDataJSON: Data) {
        rawValue = authenticatorData + Data(SHA256.hash(data: clientDataJSON))
    }

    var digest: Data {
        Data(SHA256.hash(data: rawValue))
    }
}
