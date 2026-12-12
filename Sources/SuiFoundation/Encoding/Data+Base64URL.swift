import Foundation

extension Data {
    /// Creates data from an unpadded base64url string as used by WebAuthn.
    public init?(base64URLEncoded string: String) {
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
        self.init(base64Encoded: base64)
    }

    /// Returns an unpadded base64url representation.
    public func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacing("+", with: "-")
            .replacing("/", with: "_")
            .replacing("=", with: "")
    }
}
