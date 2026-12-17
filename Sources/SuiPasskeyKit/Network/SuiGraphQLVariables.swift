struct CoinPageVariables: Encodable, Sendable {
    let owner: String
    let type: String
    let first: Int
    let after: String?
}

struct SimulationVariables: Encodable, Sendable {
    struct Transaction: Encodable, Sendable {
        let bcs: Bcs
    }

    struct Bcs: Encodable, Sendable {
        let value: String
    }

    let transaction: Transaction
}

struct ExecutionVariables: Encodable, Sendable {
    let transaction: String
    let signatures: [String]
}

struct ObjectVariables: Encodable, Sendable {
    let address: String
}
