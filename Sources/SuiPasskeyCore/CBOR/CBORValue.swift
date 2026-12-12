import Foundation

indirect enum CBORValue: Hashable, Sendable {
    case unsignedInteger(UInt64)
    case negativeInteger(UInt64)
    case byteString(Data)
    case textString(String)
    case array([CBORValue])
    case map([CBORValue: CBORValue])
    case boolean(Bool)
    case null

    init(_ integer: Int) {
        self = integer >= 0 ? .unsignedInteger(UInt64(integer)) : .negativeInteger(UInt64(-1 - integer))
    }

    subscript(key: CBORValue) -> CBORValue? {
        guard case .map(let entries) = self else {
            return nil
        }
        return entries[key]
    }

    var integerValue: Int? {
        switch self {
        case .unsignedInteger(let value):
            Int(exactly: value)
        case .negativeInteger(let value):
            Int(exactly: value).map { -1 - $0 }
        default:
            nil
        }
    }

    var dataValue: Data? {
        guard case .byteString(let data) = self else {
            return nil
        }
        return data
    }

    var stringValue: String? {
        guard case .textString(let string) = self else {
            return nil
        }
        return string
    }
}
