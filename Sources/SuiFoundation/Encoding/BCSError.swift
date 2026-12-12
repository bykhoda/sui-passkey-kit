public enum BCSError: Error, Equatable, Sendable {
    case unexpectedEndOfData
    case malformedULEB128
    case nonCanonicalULEB128
    case invalidUTF8
}
