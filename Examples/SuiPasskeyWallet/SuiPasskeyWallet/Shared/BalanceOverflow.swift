import Foundation

struct BalanceOverflow: LocalizedError {
    var errorDescription: String? {
        "The node reported coin balances whose sum does not fit in 64 bits."
    }
}
