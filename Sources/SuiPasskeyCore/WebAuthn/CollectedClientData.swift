internal import SuiFoundation
import Foundation

struct CollectedClientData: Decodable, Equatable, Sendable {
    let type: String
    let challenge: String
    let origin: String

    init(json: Data) throws(PasskeyError) {
        do {
            self = try JSONDecoder().decode(Self.self, from: json)
        } catch {
            throw .malformedClientData
        }
    }

    func validate(ceremony: WebAuthnCeremony, expectedChallenge: Data) throws(PasskeyError) {
        guard type == ceremony.rawValue else {
            throw .unexpectedCeremony(type)
        }
        guard Data(base64URLEncoded: challenge) == expectedChallenge else {
            throw .challengeMismatch
        }
    }
}
