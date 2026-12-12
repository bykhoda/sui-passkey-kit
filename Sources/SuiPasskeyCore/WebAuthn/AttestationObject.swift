import Foundation

struct AttestationObject: Equatable, Sendable {
    private static let formatKey = CBORValue.textString("fmt")
    private static let authenticatorDataKey = CBORValue.textString("authData")

    let format: String
    let authenticatorData: AuthenticatorData

    init(rawValue: Data) throws(PasskeyError) {
        var decoder = CBORDecoder(data: rawValue)
        let value: CBORValue
        do {
            value = try decoder.decodeValue()
        } catch {
            throw .malformedAttestationObject
        }
        guard
            decoder.isAtEnd,
            let format = value[Self.formatKey]?.stringValue,
            let authenticatorData = value[Self.authenticatorDataKey]?.dataValue
        else {
            throw .malformedAttestationObject
        }
        self.format = format
        self.authenticatorData = try AuthenticatorData(rawValue: authenticatorData)
    }
}
