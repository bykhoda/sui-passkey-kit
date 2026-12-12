import Foundation
import SuiPasskeyCore

extension RegistrationVector {
    public func makeRegistration(
        credentialID: Data = ConformanceVectors.shared.credentialID,
        attestationObject: Data? = nil,
        clientDataJSON: String? = nil
    ) -> PasskeyRegistration {
        PasskeyRegistration(
            credentialID: credentialID,
            attestationObject: attestationObject ?? self.attestationObject,
            clientDataJSON: Data((clientDataJSON ?? self.clientDataJSON).utf8)
        )
    }
}
