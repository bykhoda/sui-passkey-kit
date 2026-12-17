import Foundation

/// An amount of SUI held exactly in MIST, parsed from and formatted as decimal SUI.
struct SUIAmount: Hashable, Sendable {
    static let fractionDigits = 9
    static let mistPerSUI: UInt64 = 1_000_000_000

    let mist: UInt64

    init(mist: UInt64) {
        self.mist = mist
    }

    /// Parses digits with an optional `.` or `,` and up to nine fraction digits, such as `1.5` or `,25`.
    init?(_ text: String) {
        let parts = text.trimmingCharacters(in: .whitespaces)
            .replacing(",", with: ".")
            .split(separator: ".", omittingEmptySubsequences: false)
        guard
            parts.count <= 2,
            let whole = parts.first,
            parts.allSatisfy({ $0.allSatisfy(Self.isASCIIDigit) })
        else {
            return nil
        }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard !(whole.isEmpty && fraction.isEmpty), fraction.count <= Self.fractionDigits else {
            return nil
        }
        let paddedFraction = fraction + String(repeating: "0", count: Self.fractionDigits - fraction.count)
        guard
            let wholeSUI = whole.isEmpty ? 0 : UInt64(whole),
            let fractionMIST = UInt64(paddedFraction)
        else {
            return nil
        }
        let (wholeMIST, multiplicationOverflow) = wholeSUI.multipliedReportingOverflow(by: Self.mistPerSUI)
        let (mist, additionOverflow) = wholeMIST.addingReportingOverflow(fractionMIST)
        guard !multiplicationOverflow, !additionOverflow else {
            return nil
        }
        self.mist = mist
    }

    /// The sum of `balances`, or `nil` when it does not fit in 64 bits.
    static func total(of balances: some Sequence<UInt64>) -> SUIAmount? {
        var total: UInt64 = 0
        for balance in balances {
            let (sum, overflow) = total.addingReportingOverflow(balance)
            guard !overflow else {
                return nil
            }
            total = sum
        }
        return SUIAmount(mist: total)
    }

    /// The amount in SUI without trailing zeros, such as `1.5 SUI`.
    var formatted: String {
        let whole = mist / Self.mistPerSUI
        let fraction = String(mist % Self.mistPerSUI)
        var trimmedFraction = String(repeating: "0", count: Self.fractionDigits - fraction.count) + fraction
        while trimmedFraction.last == "0" {
            trimmedFraction.removeLast()
        }
        return trimmedFraction.isEmpty ? "\(whole) SUI" : "\(whole).\(trimmedFraction) SUI"
    }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        ("0"..."9").contains(character)
    }
}
