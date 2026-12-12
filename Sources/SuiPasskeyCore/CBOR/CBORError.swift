enum CBORError: Error, Equatable, Sendable {
    case unexpectedEndOfData
    case unsupportedMajorType(UInt8)
    case unsupportedAdditionalInformation(UInt8)
    case unsupportedSimpleValue(UInt8)
    case invalidUTF8
    case duplicateMapKey
    case nestingTooDeep
}
