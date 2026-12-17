internal import SuiFoundation
import Foundation

struct MoveStructTag: Hashable, Sendable {
    let address: SuiAddress
    let module: String
    let name: String
    let typeParameters: [MoveStructTag]

    private static let structTypeTag: UInt8 = 7

    init(address: SuiAddress, module: String, name: String, typeParameters: [MoveStructTag] = []) {
        self.address = address
        self.module = module
        self.name = name
        self.typeParameters = typeParameters
    }

    func encodeAsTypeTag(into encoder: inout BCSEncoder) {
        encoder.encode(byte: Self.structTypeTag)
        encoder.encode(rawBytes: address.rawValue)
        encoder.encode(string: module)
        encoder.encode(string: name)
        encoder.encode(uleb128: typeParameters.count)
        for parameter in typeParameters {
            parameter.encodeAsTypeTag(into: &encoder)
        }
    }
}

// MARK: - CustomStringConvertible

extension MoveStructTag: CustomStringConvertible {
    var description: String {
        let path = "\(address)::\(module)::\(name)"
        guard !typeParameters.isEmpty else { return path }
        return path + "<" + typeParameters.map(\.description).joined(separator: ", ") + ">"
    }
}
