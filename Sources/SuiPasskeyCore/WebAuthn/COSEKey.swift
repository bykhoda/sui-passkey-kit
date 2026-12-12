import Foundation

struct COSEKey: Equatable, Sendable {
    private static let keyTypeLabel = CBORValue(1)
    private static let algorithmLabel = CBORValue(3)
    private static let curveLabel = CBORValue(-1)
    private static let xCoordinateLabel = CBORValue(-2)
    private static let yCoordinateLabel = CBORValue(-3)
    private static let ellipticCurveKeyType = 2
    private static let es256Algorithm = -7
    private static let p256Curve = 1
    private static let coordinateLength = 32
    private static let uncompressedPointPrefix: UInt8 = 0x04

    let x: Data
    let y: Data

    init(cbor: CBORValue) throws(PasskeyError) {
        guard
            cbor[Self.keyTypeLabel]?.integerValue == Self.ellipticCurveKeyType,
            cbor[Self.algorithmLabel]?.integerValue == Self.es256Algorithm,
            cbor[Self.curveLabel]?.integerValue == Self.p256Curve
        else {
            throw .unsupportedPublicKeyAlgorithm
        }
        guard
            let x = cbor[Self.xCoordinateLabel]?.dataValue,
            let y = cbor[Self.yCoordinateLabel]?.dataValue,
            x.count == Self.coordinateLength,
            y.count == Self.coordinateLength
        else {
            throw .invalidPublicKey
        }
        self.x = x
        self.y = y
    }

    var x963Representation: Data {
        Data([Self.uncompressedPointPrefix]) + x + y
    }
}
