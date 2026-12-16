/// Errors raised while parsing or verifying passkey ceremonies.
public enum PasskeyError: Error, Equatable, Sendable {
    case malformedAttestationObject
    case malformedAuthenticatorData
    case malformedClientData
    case missingAttestedCredentialData
    case unsupportedPublicKeyAlgorithm
    case invalidPublicKey
    case unexpectedCeremony(String)
    case challengeMismatch
    case relyingPartyMismatch
    case credentialMismatch
    case userNotPresent
    case userNotVerified
    case invalidSignatureEncoding
    case invalidSignature
    case signerMismatch
    case malformedPasskeySignature
    case publicKeyNotRecovered
    case malformedMLDSA65Signature
    case invalidMultiSigPublicKey
    case malformedMultiSigSignature
    case insufficientSignatureWeight
}
