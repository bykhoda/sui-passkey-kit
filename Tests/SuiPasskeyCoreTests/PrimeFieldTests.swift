@testable import SuiPasskeyCore
import Testing

@Suite("Prime field")
struct PrimeFieldTests {
    enum Modulus: String, CaseIterable, CustomTestStringConvertible {
        case coordinates
        case scalars

        var field: PrimeField {
            switch self {
            case .coordinates:
                P256Curve.shared.field
            case .scalars:
                P256Curve.shared.scalars
            }
        }

        var testDescription: String {
            rawValue
        }
    }

    @Test("Round-trips values through Montgomery form", arguments: Modulus.allCases)
    func roundTripsMontgomeryForm(modulus: Modulus) {
        let field = modulus.field
        let maximum = field.modulus - .one

        #expect(field.integer(field.element(.zero)) == .zero)
        #expect(field.integer(field.element(.one)) == .one)
        #expect(field.integer(field.element(maximum)) == maximum)
        #expect(field.integer(field.one) == .one)
    }

    @Test("Reduces values at and above the modulus", arguments: Modulus.allCases)
    func reducesValuesAboveModulus(modulus: Modulus) {
        let field = modulus.field
        let twoToThe256MinusOne = UInt256(words: [.max, .max, .max, .max])

        #expect(field.element(field.modulus) == field.zero)
        #expect(field.integer(field.element(twoToThe256MinusOne)) == twoToThe256MinusOne - field.modulus)
    }

    @Test("Wraps addition and subtraction around the modulus", arguments: Modulus.allCases)
    func wrapsAroundModulus(modulus: Modulus) {
        let field = modulus.field
        let minusOne = field.element(field.modulus - .one)

        #expect(field.add(minusOne, field.one) == field.zero)
        #expect(field.add(minusOne, minusOne) == field.negate(field.add(field.one, field.one)))
        #expect(field.subtract(field.zero, field.one) == minusOne)
        #expect(field.negate(field.zero) == field.zero)
    }

    @Test("Multiplies at the top of the range", arguments: Modulus.allCases)
    func multipliesLargeValues(modulus: Modulus) {
        let field = modulus.field
        let minusOne = field.element(field.modulus - .one)

        #expect(field.multiply(minusOne, minusOne) == field.one)
        #expect(field.multiply(minusOne, field.one) == minusOne)
        #expect(field.multiply(minusOne, field.zero) == field.zero)
    }

    @Test("Inverts every element it is given", arguments: Modulus.allCases)
    func inverts(modulus: Modulus) {
        let field = modulus.field
        let values = [
            UInt256.one,
            UInt256(words: [0, 0, 0, 2]),
            field.modulus - .one,
            UInt256(words: [0x0123_4567_89AB_CDEF, 0xFEDC_BA98_7654_3210, 0x0F1E_2D3C_4B5A_6978, 0x8796_A5B4_C3D2_E1F0]),
        ]

        for value in values {
            let element = field.element(value)

            #expect(field.multiply(element, field.inverse(element)) == field.one)
        }
    }

    @Test("Satisfies Fermat's little theorem", arguments: Modulus.allCases)
    func satisfiesFermat(modulus: Modulus) {
        let field = modulus.field
        let element = field.element(UInt256(words: [0, 0, 0, 0xC0FF_EE]))

        #expect(field.power(element, field.modulus - .one) == field.one)
        #expect(field.power(element, .zero) == field.one)
        #expect(field.power(element, .one) == element)
    }
}
