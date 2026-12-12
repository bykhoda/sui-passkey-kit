import Foundation
@testable import SuiPasskeyKit

struct PlatformRegistrationCredentialStub: PlatformRegistrationCredential {
    var credentialID = Data([0x01])
    var rawAttestationObject: Data? = Data([0x02])
    var rawClientDataJSON = Data([0x03])
}

struct PlatformAssertionCredentialStub: PlatformAssertionCredential {
    var credentialID = Data([0x01])
    var authenticatorDataIfPresent: Data? = Data([0x02])
    var rawClientDataJSON = Data([0x03])
    var signatureIfPresent: Data? = Data([0x04])
}
