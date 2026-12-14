@testable import SuiPasskeyWallet
import Testing

@Suite("SUI amount")
struct SUIAmountTests {
    @Test(
        "Parses decimal SUI into MIST",
        arguments: [
            ("1", 1_000_000_000),
            ("1.5", 1_500_000_000),
            ("0,25", 250_000_000),
            (".000000001", 1),
            ("2.", 2_000_000_000),
            (" 3 ", 3_000_000_000),
            ("18446744073.709551615", UInt64.max),
        ] as [(String, UInt64)]
    )
    func parses(text: String, mist: UInt64) {
        #expect(SUIAmount(text)?.mist == mist)
    }

    @Test(
        "Rejects text that is not an exact amount",
        arguments: ["", ".", "abc", "1.2.3", "-1", "+1", "1e9", "0.0000000001", "18446744073.709551616", "1 000"]
    )
    func rejects(text: String) {
        #expect(SUIAmount(text) == nil)
    }

    @Test(
        "Formats MIST as SUI without trailing zeros",
        arguments: [
            (0, "0 SUI"),
            (1, "0.000000001 SUI"),
            (1_500_000_000, "1.5 SUI"),
            (10_000_000_000, "10 SUI"),
        ] as [(UInt64, String)]
    )
    func formats(mist: UInt64, text: String) {
        #expect(SUIAmount(mist: mist).formatted == text)
    }

    @Test("Sums balances and refuses a sum that overflows")
    func total() {
        #expect(SUIAmount.total(of: [1, 2, 3])?.mist == 6)
        #expect(SUIAmount.total(of: [UInt64.max, 1]) == nil)
    }
}
