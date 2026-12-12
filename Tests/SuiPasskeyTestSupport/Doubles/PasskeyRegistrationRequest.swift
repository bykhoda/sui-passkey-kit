import Foundation

public struct PasskeyRegistrationRequest: Equatable, Sendable {
    public let challenge: Data
    public let userID: Data
    public let userName: String

    public init(challenge: Data, userID: Data, userName: String) {
        self.challenge = challenge
        self.userID = userID
        self.userName = userName
    }
}
