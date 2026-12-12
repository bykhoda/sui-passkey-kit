import Foundation
import SuiPasskeyCore

extension SigningVector {
    public func makeIntentMessage() -> IntentMessage {
        intentScope == "PersonalMessage" ? .personalMessage(payload) : .transaction(payload)
    }

    public func makeAssertion(
        credentialID: Data = ConformanceVectors.shared.credentialID,
        authenticatorData: Data? = nil,
        clientDataJSON: String? = nil,
        signature: Data? = nil
    ) -> PasskeyAssertion {
        PasskeyAssertion(
            credentialID: credentialID,
            authenticatorData: authenticatorData ?? self.authenticatorData,
            clientDataJSON: Data((clientDataJSON ?? self.clientDataJSON).utf8),
            signature: signature ?? derSignature
        )
    }
}
