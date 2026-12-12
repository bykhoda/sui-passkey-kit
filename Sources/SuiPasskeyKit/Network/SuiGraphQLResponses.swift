internal import SuiFoundation
import Foundation

struct GraphQLRequest<Variables: Encodable & Sendable>: Encodable, Sendable {
    let query: String
    let variables: Variables
}

struct GraphQLResponse<Payload: Decodable>: Decodable {
    struct Message: Decodable {
        let message: String
    }

    let data: Payload?
    let errors: [Message]?
}

struct ReferenceGasPriceResponse: Decodable {
    struct Epoch: Decodable {
        let referenceGasPrice: String
    }

    let epoch: Epoch?
}

struct CoinPageResponse: Decodable {
    struct Address: Decodable {
        let objects: Objects
    }

    struct Objects: Decodable {
        let pageInfo: PageInfo
        let nodes: [Node]
    }

    struct PageInfo: Decodable {
        let hasNextPage: Bool
        let endCursor: String?
    }

    struct Node: Decodable {
        private static let maximumDigestLength = 44

        let address: String
        let version: UInt64
        let digest: String
        let contents: Contents

        var coin: SuiCoin? {
            guard
                digest.utf8.count <= Self.maximumDigestLength,
                let objectID = SuiAddress(address),
                let digestBytes = Data(base58Encoded: digest),
                let reference = SuiObjectReference(objectID: objectID, version: version, digest: digestBytes),
                let balance = UInt64(contents.json.balance)
            else {
                return nil
            }
            return SuiCoin(reference: reference, balance: balance)
        }
    }

    struct Contents: Decodable {
        let json: CoinFields
    }

    struct CoinFields: Decodable {
        let balance: String
    }

    let address: Address?
}

struct TransactionEffectsResponse: Decodable {
    struct ExecutionError: Decodable {
        let message: String
    }

    struct GasEffects: Decodable {
        let gasSummary: GasSummary
    }

    struct GasSummary: Decodable {
        let computationCost: UInt64
        let storageCost: UInt64
        let storageRebate: UInt64
    }

    let digest: String
    let status: String
    let executionError: ExecutionError?
    let gasEffects: GasEffects

    var effects: SuiTransactionEffects? {
        let status: SuiTransactionEffects.Status
        switch self.status {
        case "SUCCESS":
            status = .success
        case "FAILURE":
            status = .failure(executionError?.message)
        default:
            return nil
        }
        let summary = gasEffects.gasSummary
        let gasUsed = SuiGasCostSummary(
            computationCost: summary.computationCost,
            storageCost: summary.storageCost,
            storageRebate: summary.storageRebate
        )
        return SuiTransactionEffects(digest: digest, status: status, gasUsed: gasUsed)
    }
}

struct EffectsResultResponse: Decodable {
    let effects: TransactionEffectsResponse?
}

struct SimulationResponse: Decodable {
    let simulateTransaction: EffectsResultResponse
}

struct ExecutionResponse: Decodable {
    let executeTransaction: EffectsResultResponse
}
