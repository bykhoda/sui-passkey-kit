enum SignatureScheme: UInt8, Sendable {
    case secp256r1 = 0x02
    case multiSig = 0x03
    case passkey = 0x06
    case mldsa65 = 0x07
}
