/// What executing or simulating a transaction did, as the node reports it.
public struct SuiTransactionEffects: Hashable, Sendable {
    public enum Status: Hashable, Sendable {
        case success
        /// The transaction failed, with the reason when the node gives one.
        case failure(String?)
    }

    /// The digest of the transaction the effects belong to.
    public let digest: String
    public let status: Status
    public let gasUsed: SuiGasCostSummary

    public init(digest: String, status: Status, gasUsed: SuiGasCostSummary) {
        self.digest = digest
        self.status = status
        self.gasUsed = gasUsed
    }
}
