import Foundation

/// Reads gas data from a Sui network and simulates and executes transactions through its GraphQL endpoint.
public struct SuiGraphQLClient: Sendable {
    private static let coinPageSize = 50
    private static let maximumCoinPages = (SuiGasData.maximumPaymentCount + coinPageSize - 1) / coinPageSize
    private static let suiCoinType = "0x2::coin::Coin<0x2::sui::SUI>"
    private static let effectsFields = """
        effects { digest status executionError { message } \
        gasEffects { gasSummary { computationCost storageCost storageRebate } } }
        """

    private static let addressAliasesQuery = """
        query($address: SuiAddress!) { object(address: $address) { \
        owner { kind: __typename ... on ConsensusAddressOwner { startVersion address { address } } } \
        asMoveObject { contents { type { repr } json } } } }
        """
    private static let sharedObjectQuery = """
        query($address: SuiAddress!) { object(address: $address) { \
        owner { kind: __typename ... on Shared { initialSharedVersion } } } }
        """

    private let endpoint: URL
    private let transport: any HTTPTransporting

    public init(network: SuiNetwork, session: URLSession = .shared) {
        self.init(endpoint: network.graphQLEndpoint, transport: URLSessionTransport(session: session))
    }

    init(endpoint: URL, transport: any HTTPTransporting) {
        self.endpoint = endpoint
        self.transport = transport
    }

    /// Returns the reference gas price of the current epoch, in MIST per gas unit.
    public func referenceGasPrice() async throws -> UInt64 {
        let response: ReferenceGasPriceResponse = try await perform(
            query: "{ epoch { referenceGasPrice } }",
            variables: [String: String]()
        )
        guard let price = response.epoch.flatMap({ UInt64($0.referenceGasPrice) }) else {
            throw SuiGraphQLError.malformedResponse
        }
        return price
    }

    /// Returns up to `SuiGasData.maximumPaymentCount` SUI coins of `owner`, in the order the node lists them.
    public func suiCoins(owner: SuiAddress) async throws -> [SuiCoin] {
        var coins: [SuiCoin] = []
        var cursor: String?
        for _ in 0..<Self.maximumCoinPages {
            try Task.checkCancellation()
            let page = try await coinPage(owner: owner, after: cursor)
            guard let objects = page.address?.objects else {
                guard cursor == nil else {
                    throw SuiGraphQLError.malformedResponse
                }
                return []
            }
            let pageCoins = objects.nodes.compactMap(\.coin)
            guard pageCoins.count == objects.nodes.count else {
                throw SuiGraphQLError.malformedResponse
            }
            coins += pageCoins
            guard objects.pageInfo.hasNextPage, coins.count < SuiGasData.maximumPaymentCount else {
                break
            }
            guard let nextCursor = objects.pageInfo.endCursor, !pageCoins.isEmpty, nextCursor != cursor else {
                throw SuiGraphQLError.malformedResponse
            }
            cursor = nextCursor
        }
        return Array(coins.prefix(SuiGasData.maximumPaymentCount))
    }

    /// Runs `transaction` without committing it and returns its effects. No signature is needed.
    public func simulate(_ transaction: SuiTransactionData) async throws -> SuiTransactionEffects {
        let response: SimulationResponse = try await perform(
            query: "query($transaction: JSON!) { simulateTransaction(transaction: $transaction) { \(Self.effectsFields) } }",
            variables: SimulationVariables(
                transaction: SimulationVariables.Transaction(
                    bcs: SimulationVariables.Bcs(value: transaction.bcsRepresentation.base64EncodedString())
                )
            )
        )
        return try Self.effects(of: response.simulateTransaction)
    }

    /// Executes `transaction` with its serialized signatures and returns its effects once the network certified them.
    public func execute(_ transaction: SuiTransactionData, signatures: [Data]) async throws -> SuiTransactionEffects {
        let response: ExecutionResponse = try await perform(
            query: """
                mutation($transaction: Base64!, $signatures: [Base64!]!) { \
                executeTransaction(transactionDataBcs: $transaction, signatures: $signatures) { \(Self.effectsFields) } }
                """,
            variables: ExecutionVariables(
                transaction: transaction.bcsRepresentation.base64EncodedString(),
                signatures: signatures.map { $0.base64EncodedString() }
            )
        )
        return try Self.effects(of: response.executeTransaction)
    }

    /// Returns the addresses whose signatures Sui accepts for `address`.
    public func addressAliases(of address: SuiAddress) async throws -> SuiAddressAliases {
        let objectID = AddressAliasModule.aliasesObjectID(of: address)
        let response: AddressAliasesResponse = try await perform(
            query: Self.addressAliasesQuery,
            variables: ObjectVariables(address: objectID.description)
        )
        guard let object = response.object else {
            return SuiAddressAliases(address: address)
        }
        guard let aliases = object.aliases(of: address, objectID: objectID) else {
            throw SuiGraphQLError.malformedResponse
        }
        return aliases
    }

    func addressAliasStateVersion() async throws -> UInt64 {
        let response: SharedObjectResponse = try await perform(
            query: Self.sharedObjectQuery,
            variables: ObjectVariables(address: AddressAliasModule.stateObjectID.description)
        )
        guard let version = response.initialSharedVersion else {
            throw SuiGraphQLError.malformedResponse
        }
        return version
    }

    private func coinPage(owner: SuiAddress, after cursor: String?) async throws -> CoinPageResponse {
        try await perform(
            query: """
                query($owner: SuiAddress!, $type: String!, $first: Int!, $after: String) { \
                address(address: $owner) { objects(first: $first, after: $after, filter: { type: $type }) { \
                pageInfo { hasNextPage endCursor } nodes { address version digest contents { json } } } } }
                """,
            variables: CoinPageVariables(owner: owner.description, type: Self.suiCoinType, first: Self.coinPageSize, after: cursor)
        )
    }

    private static func effects(of result: EffectsResultResponse) throws -> SuiTransactionEffects {
        guard let effects = result.effects?.effects else {
            throw SuiGraphQLError.malformedResponse
        }
        return effects
    }

    private func perform<Variables: Encodable & Sendable, Payload: Decodable>(
        query: String,
        variables: Variables
    ) async throws -> Payload {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(GraphQLRequest(query: query, variables: variables))

        let (data, response) = try await transport.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SuiGraphQLError.malformedResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw SuiGraphQLError.httpStatus(httpResponse.statusCode)
        }
        let envelope: GraphQLResponse<Payload>
        do {
            envelope = try JSONDecoder().decode(GraphQLResponse<Payload>.self, from: data)
        } catch {
            throw SuiGraphQLError.malformedResponse
        }
        if let errors = envelope.errors, !errors.isEmpty {
            throw SuiGraphQLError.rejected(errors.map(\.message))
        }
        guard let payload = envelope.data else {
            throw SuiGraphQLError.malformedResponse
        }
        return payload
    }
}

// MARK: - SuiTransactionClient

extension SuiGraphQLClient: SuiTransactionClient {}
