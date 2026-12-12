import Foundation

/// SEC 2 v2, section 2.4.2. Not constant time, like ``PrimeField``.
struct P256Curve: Sendable {
    struct Point: Sendable {
        fileprivate let x: PrimeField.Element
        fileprivate let y: PrimeField.Element
        fileprivate let z: PrimeField.Element
    }

    static let shared = P256Curve()

    static let order = UInt256(
        words: [0xFFFF_FFFF_0000_0000, 0xFFFF_FFFF_FFFF_FFFF, 0xBCE6_FAAD_A717_9E84, 0xF3B9_CAC2_FC63_2551]
    )

    private static let prime = UInt256(
        words: [0xFFFF_FFFF_0000_0001, 0x0000_0000_0000_0000, 0x0000_0000_FFFF_FFFF, 0xFFFF_FFFF_FFFF_FFFF]
    )
    private static let coefficientB = UInt256(
        words: [0x5AC6_35D8_AA3A_93E7, 0xB3EB_BD55_7698_86BC, 0x651D_06B0_CC53_B0F6, 0x3BCE_3C3E_27D2_604B]
    )
    private static let generatorX = UInt256(
        words: [0x6B17_D1F2_E12C_4247, 0xF8BC_E6E5_63A4_40F2, 0x7703_7D81_2DEB_33A0, 0xF4A1_3945_D898_C296]
    )
    private static let generatorY = UInt256(
        words: [0x4FE3_42E2_FE1A_7F9B, 0x8EE7_EB4A_7C0F_9E16, 0x2BCE_3357_6B31_5ECE, 0xCBB6_4068_37BF_51F5]
    )
    private static let squareRootExponent = UInt256(
        words: [0x3FFF_FFFF_C000_0000, 0x4000_0000_0000_0000, 0x0000_0000_4000_0000, 0x0000_0000_0000_0000]
    )
    private static let compressedEvenPrefix: UInt8 = 0x02
    private static let compressedOddPrefix: UInt8 = 0x03

    let field = PrimeField(modulus: prime)
    let scalars = PrimeField(modulus: order)
    let generator: Point

    private let coefficientB: PrimeField.Element

    private init() {
        coefficientB = field.element(Self.coefficientB)
        generator = Point(x: field.element(Self.generatorX), y: field.element(Self.generatorY), z: field.one)
    }

    var infinity: Point {
        Point(x: field.one, y: field.one, z: field.zero)
    }

    func isInfinity(_ point: Point) -> Bool {
        point.z == field.zero
    }

    func point(x: UInt256, hasOddY: Bool) -> Point? {
        guard x < Self.prime else {
            return nil
        }
        let x = field.element(x)
        let rightHandSide = field.add(
            field.subtract(field.multiply(field.square(x), x), field.add(field.add(x, x), x)),
            coefficientB
        )
        var y = field.power(rightHandSide, Self.squareRootExponent)
        guard field.square(y) == rightHandSide else {
            return nil
        }
        if field.integer(y).isOdd != hasOddY {
            y = field.negate(y)
        }
        return Point(x: x, y: y, z: field.one)
    }

    func compressedRepresentation(of point: Point) -> Data? {
        guard !isInfinity(point) else {
            return nil
        }
        let inverseZ = field.inverse(point.z)
        let inverseZSquared = field.square(inverseZ)
        let x = field.integer(field.multiply(point.x, inverseZSquared))
        let y = field.integer(field.multiply(point.y, field.multiply(inverseZSquared, inverseZ)))
        let prefix = y.isOdd ? Self.compressedOddPrefix : Self.compressedEvenPrefix
        return Data([prefix]) + x.bigEndianBytes
    }

    func multiply(_ point: Point, by scalar: UInt256) -> Point {
        var result = infinity
        for index in stride(from: UInt256.bitWidth - 1, through: 0, by: -1) {
            result = double(result)
            if scalar.bit(at: index) {
                result = add(result, point)
            }
        }
        return result
    }

    func add(_ lhs: Point, _ rhs: Point) -> Point {
        if isInfinity(lhs) {
            return rhs
        }
        if isInfinity(rhs) {
            return lhs
        }
        let lhsZSquared = field.square(lhs.z)
        let rhsZSquared = field.square(rhs.z)
        let lhsU = field.multiply(lhs.x, rhsZSquared)
        let rhsU = field.multiply(rhs.x, lhsZSquared)
        let lhsS = field.multiply(lhs.y, field.multiply(rhsZSquared, rhs.z))
        let rhsS = field.multiply(rhs.y, field.multiply(lhsZSquared, lhs.z))
        let xDifference = field.subtract(rhsU, lhsU)
        let yDifference = field.subtract(rhsS, lhsS)
        guard xDifference != field.zero else {
            return yDifference == field.zero ? double(lhs) : infinity
        }
        let xDifferenceSquared = field.square(xDifference)
        let xDifferenceCubed = field.multiply(xDifferenceSquared, xDifference)
        let lhsUXDifferenceSquared = field.multiply(lhsU, xDifferenceSquared)
        let doubledLhsUXDifferenceSquared = field.add(lhsUXDifferenceSquared, lhsUXDifferenceSquared)
        let x = field.subtract(field.subtract(field.square(yDifference), xDifferenceCubed), doubledLhsUXDifferenceSquared)
        let yProduct = field.multiply(yDifference, field.subtract(lhsUXDifferenceSquared, x))
        let y = field.subtract(yProduct, field.multiply(lhsS, xDifferenceCubed))
        let z = field.multiply(xDifference, field.multiply(lhs.z, rhs.z))
        return Point(x: x, y: y, z: z)
    }

    func double(_ point: Point) -> Point {
        guard !isInfinity(point), point.y != field.zero else {
            return infinity
        }
        let delta = field.square(point.z)
        let gamma = field.square(point.y)
        let beta = field.multiply(point.x, gamma)
        let product = field.multiply(field.subtract(point.x, delta), field.add(point.x, delta))
        let alpha = field.add(field.add(product, product), product)
        let fourBeta = field.add(field.add(beta, beta), field.add(beta, beta))
        let x = field.subtract(field.square(alpha), field.add(fourBeta, fourBeta))
        let yZSum = field.add(point.y, point.z)
        let z = field.subtract(field.subtract(field.square(yZSum), gamma), delta)
        let gammaSquared = field.square(gamma)
        let fourGammaSquared = field.add(field.add(gammaSquared, gammaSquared), field.add(gammaSquared, gammaSquared))
        let y = field.subtract(field.multiply(alpha, field.subtract(fourBeta, x)), field.add(fourGammaSquared, fourGammaSquared))
        return Point(x: x, y: y, z: z)
    }
}
