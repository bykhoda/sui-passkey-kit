/// Montgomery arithmetic for public values only: it is not constant time.
struct PrimeField: Sendable {
    struct Element: Equatable, Sendable {
        fileprivate let montgomeryValue: UInt256
    }

    let modulus: UInt256
    let zero = Element(montgomeryValue: .zero)
    let one: Element

    private let negatedModulusInverse: UInt64
    private let montgomeryRSquared: UInt256

    init(modulus: UInt256) {
        precondition(modulus.isOdd && modulus.bit(at: UInt256.bitWidth - 1), "The modulus must be odd and above 2^255")
        self.modulus = modulus

        var inverse: UInt64 = 1
        for _ in 0..<6 {
            inverse = inverse &* (2 &- modulus.limbs[0] &* inverse)
        }
        negatedModulusInverse = 0 &- inverse

        var rSquared = UInt256.zero.subtractingReportingOverflow(modulus).partialValue
        for _ in 0..<UInt256.bitWidth {
            rSquared = Self.add(rSquared, rSquared, modulo: modulus)
        }
        montgomeryRSquared = rSquared
        one = Element(montgomeryValue: UInt256.zero.subtractingReportingOverflow(modulus).partialValue)
    }

    func reduce(_ value: UInt256) -> UInt256 {
        value < modulus ? value : value - modulus
    }

    func element(_ value: UInt256) -> Element {
        Element(montgomeryValue: montgomeryProduct(reduce(value), montgomeryRSquared))
    }

    func integer(_ element: Element) -> UInt256 {
        montgomeryProduct(element.montgomeryValue, .one)
    }

    func add(_ lhs: Element, _ rhs: Element) -> Element {
        Element(montgomeryValue: Self.add(lhs.montgomeryValue, rhs.montgomeryValue, modulo: modulus))
    }

    func subtract(_ lhs: Element, _ rhs: Element) -> Element {
        let (difference, borrow) = lhs.montgomeryValue.subtractingReportingOverflow(rhs.montgomeryValue)
        let value = borrow ? difference.addingReportingOverflow(modulus).partialValue : difference
        return Element(montgomeryValue: value)
    }

    func negate(_ element: Element) -> Element {
        subtract(zero, element)
    }

    func multiply(_ lhs: Element, _ rhs: Element) -> Element {
        Element(montgomeryValue: montgomeryProduct(lhs.montgomeryValue, rhs.montgomeryValue))
    }

    func square(_ element: Element) -> Element {
        multiply(element, element)
    }

    func power(_ base: Element, _ exponent: UInt256) -> Element {
        var result = one
        for index in stride(from: UInt256.bitWidth - 1, through: 0, by: -1) {
            result = square(result)
            if exponent.bit(at: index) {
                result = multiply(result, base)
            }
        }
        return result
    }

    func inverse(_ element: Element) -> Element {
        precondition(element != zero, "Zero has no multiplicative inverse")
        return power(element, modulus - UInt256(words: [0, 0, 0, 2]))
    }

    private static func add(_ lhs: UInt256, _ rhs: UInt256, modulo modulus: UInt256) -> UInt256 {
        let (sum, carry) = lhs.addingReportingOverflow(rhs)
        guard carry || sum >= modulus else {
            return sum
        }
        return sum.subtractingReportingOverflow(modulus).partialValue
    }

    private func montgomeryProduct(_ lhs: UInt256, _ rhs: UInt256) -> UInt256 {
        let count = UInt256.limbCount
        let lhsLimbs = lhs.limbs
        let modulusLimbs = modulus.limbs
        var accumulator = [UInt64](repeating: 0, count: count + 2)

        for rhsLimb in rhs.limbs {
            var carry: UInt64 = 0
            for index in 0..<count {
                let product = lhsLimbs[index].multipliedFullWidth(by: rhsLimb)
                (accumulator[index], carry) = Self.addWithCarry(accumulator[index], product, carry)
            }
            let (top, topOverflow) = accumulator[count].addingReportingOverflow(carry)
            accumulator[count] = top
            accumulator[count + 1] = topOverflow ? 1 : 0

            let quotient = accumulator[0] &* negatedModulusInverse
            let firstProduct = quotient.multipliedFullWidth(by: modulusLimbs[0])
            (_, carry) = Self.addWithCarry(accumulator[0], firstProduct, 0)
            for index in 1..<count {
                let product = quotient.multipliedFullWidth(by: modulusLimbs[index])
                (accumulator[index - 1], carry) = Self.addWithCarry(accumulator[index], product, carry)
            }
            let (shiftedTop, shiftedOverflow) = accumulator[count].addingReportingOverflow(carry)
            accumulator[count - 1] = shiftedTop
            accumulator[count] = accumulator[count + 1] &+ (shiftedOverflow ? 1 : 0)
        }

        let result = UInt256(limbs: Array(accumulator[0..<count]))
        guard accumulator[count] != 0 || result >= modulus else {
            return result
        }
        return result.subtractingReportingOverflow(modulus).partialValue
    }

    private static func addWithCarry(
        _ addend: UInt64,
        _ product: (high: UInt64, low: UInt64),
        _ carry: UInt64
    ) -> (low: UInt64, high: UInt64) {
        let (partial, firstOverflow) = addend.addingReportingOverflow(product.low)
        let (low, secondOverflow) = partial.addingReportingOverflow(carry)
        let high = product.high &+ (firstOverflow ? 1 : 0) &+ (secondOverflow ? 1 : 0)
        return (low, high)
    }
}
