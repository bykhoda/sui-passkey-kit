import Foundation

extension Data {
    /// Creates data from a canonical, unpadded base64url string (RFC 4648, section 5).
    ///
    /// Padding, characters of the standard base64 alphabet and non-zero trailing bits are rejected,
    /// so every byte sequence has exactly one accepted encoding, matching the decoder Sui validators use.
    package init?(base64URLEncoded string: String) {
        var base64 = string
            .replacing("-", with: "+")
            .replacing("_", with: "/")
        switch base64.count % 4 {
        case 0:
            break
        case 2:
            base64 += "=="
        case 3:
            base64 += "="
        default:
            return nil
        }
        guard
            let decoded = Data(base64Encoded: base64),
            decoded.base64URLEncodedString() == string
        else {
            return nil
        }
        self = decoded
    }

    /// Returns an unpadded base64url representation.
    package func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacing("+", with: "-")
            .replacing("/", with: "_")
            .replacing("=", with: "")
    }
}
