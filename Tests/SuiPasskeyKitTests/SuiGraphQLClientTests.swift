import Foundation
import SuiFoundation
@testable import SuiPasskeyKit
import Testing

@Suite("Sui GraphQL client")
struct SuiGraphQLClientTests {
    private static let endpoint = SuiNetwork.devnet.graphQLEndpoint
    private static let owner = "0x" + String(repeating: "ab", count: 32)
    private static let coinDigest = Data(repeating: 0x22, count: 32).base58EncodedString()
    private static let effects = """
        {"digest":"D1g3st","status":"SUCCESS","executionError":null,\
        "gasEffects":{"gasSummary":{"computationCost":1000000,"storageCost":1976000,"storageRebate":978120}}}
        """

    @Test("Points the public networks at their GraphQL endpoints")
    func publicEndpoints() {
        #expect(SuiNetwork.mainnet.graphQLEndpoint.absoluteString == "https://graphql.mainnet.sui.io/graphql")
        #expect(SuiNetwork.testnet.graphQLEndpoint.absoluteString == "https://graphql.testnet.sui.io/graphql")
        #expect(SuiNetwork.devnet.graphQLEndpoint.absoluteString == "https://graphql.devnet.sui.io/graphql")
    }

    @Test(
        "Accepts HTTPS anywhere and plain HTTP only on the loopback interface",
        .tags(.security),
        arguments: [
            ("https://graphql.example.com/graphql", true),
            ("http://127.0.0.1:9125/graphql", true),
            ("http://localhost:9125/graphql", true),
            ("http://[::1]:9125/graphql", true),
            ("http://graphql.example.com/graphql", false),
            ("ftp://graphql.example.com/graphql", false),
        ]
    )
    func validatesEndpointScheme(endpoint: String, isAccepted: Bool) throws {
        let url = try #require(URL(string: endpoint))

        #expect((SuiNetwork(graphQLEndpoint: url) != nil) == isAccepted)
    }

    @Test("Posts JSON and reads the reference gas price")
    func readsReferenceGasPrice() async throws {
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"epoch":{"referenceGasPrice":"750"}}}"#)])

        let price = try await client(transport).referenceGasPrice()

        let request = try #require(await transport.requests.first)
        #expect(price == 750)
        #expect(request.url == Self.endpoint)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test("Follows coin pages with the cursor of the previous page")
    func followsCoinPages() async throws {
        let transport = HTTPTransportStub(responses: [
            .json(coinPage(objectIDs: ["01"], hasNextPage: true, endCursor: "next")),
            .json(coinPage(objectIDs: ["02", "03"], hasNextPage: false, endCursor: nil)),
        ])

        let coins = try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))

        let variables = try await transport.variables()
        #expect(coins.map(\.reference.objectID.description) == ["01", "02", "03"].map(Self.objectID))
        #expect(coins.allSatisfy { $0.balance == 10_000_000_000 && $0.reference.version == 7 })
        #expect(variables.map { $0["after"] as? String } == [nil, "next"])
        #expect(variables.first?["owner"] as? String == Self.owner)
        #expect(variables.first?["type"] as? String == "0x2::coin::Coin<0x2::sui::SUI>")
    }

    @Test("Stops after the most coins a transaction can pay with")
    func stopsAtPaymentLimit() async throws {
        let ids = (1...300).map { String(format: "%02x", $0 % 256) }
        let pages = stride(from: 0, to: ids.count, by: 50).map { start in
            HTTPTransportStub.Response.json(
                coinPage(objectIDs: Array(ids[start..<start + 50]), hasNextPage: true, endCursor: "page\(start)")
            )
        }
        let transport = HTTPTransportStub(responses: pages)

        let coins = try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))

        #expect(coins.count == SuiGasData.maximumPaymentCount)
        #expect(await transport.requests.count == 6)
    }

    @Test(
        "Rejects pagination that cannot make progress",
        .tags(.security),
        arguments: [
            (#"[]"#, #""next""#),
            (#"[COIN]"#, "null"),
            (#"[COIN]"#, #""first""#),
        ]
    )
    func rejectsStalledPagination(nodes: String, secondCursor: String) async throws {
        let firstPage = coinPage(objectIDs: ["01"], hasNextPage: true, endCursor: "first")
        let coin = try #require(firstPage.firstMatch(of: /"nodes":\[(.*)\]/)?.1)
        let secondPage = """
            {"data":{"address":{"objects":{"pageInfo":{"hasNextPage":true,"endCursor":\(secondCursor)},\
            "nodes":\(nodes.replacing("COIN", with: coin))}}}}
            """
        let transport = HTTPTransportStub(responses: [.json(firstPage), .json(secondPage)])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))
        }
    }

    @Test("Rejects an address that disappears in the middle of pagination")
    func rejectsVanishingAddress() async throws {
        let transport = HTTPTransportStub(responses: [
            .json(coinPage(objectIDs: ["01"], hasNextPage: true, endCursor: "next")),
            .json(#"{"data":{"address":null}}"#),
        ])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))
        }
    }

    @Test("Returns no coins for an address the network has never seen")
    func returnsNoCoinsForUnknownAddress() async throws {
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"address":null}}"#)])

        let coins = try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))

        #expect(coins.isEmpty)
    }

    @Test(
        "Rejects a coin it cannot reference instead of skipping it",
        .tags(.security),
        arguments: ["0OIl", String(repeating: "z", count: 45)]
    )
    func rejectsMalformedCoin(digest: String) async throws {
        let page = coinPage(objectIDs: ["01"], hasNextPage: false, endCursor: nil).replacing(Self.coinDigest, with: digest)
        let transport = HTTPTransportStub(responses: [.json(page)])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).suiCoins(owner: try #require(SuiAddress(Self.owner)))
        }
    }

    @Test("Simulates the BCS bytes and maps the effects")
    func simulatesBCS() async throws {
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"simulateTransaction":{"effects":\#(Self.effects)}}}"#)])
        let transaction = SuiTransactionData(bcsRepresentation: Data([1, 2, 3]))

        let effects = try await client(transport).simulate(transaction)

        let variables = try #require(try await transport.variables().first)
        let bcs = (variables["transaction"] as? [String: Any])?["bcs"] as? [String: Any]
        #expect(bcs?["value"] as? String == "AQID")
        #expect(effects.digest == "D1g3st")
        #expect(effects.status == .success)
        #expect(effects.gasUsed == SuiGasCostSummary(computationCost: 1_000_000, storageCost: 1_976_000, storageRebate: 978_120))
    }

    @Test(
        "Executes with base64 signatures and reports a failed execution",
        arguments: [
            (#"{"message":"InsufficientGas"}"#, SuiTransactionEffects.Status.failure("InsufficientGas")),
            ("null", .failure(nil)),
        ]
    )
    func executesWithSignatures(executionError: String, expected: SuiTransactionEffects.Status) async throws {
        let failed = Self.effects.replacing(
            #""status":"SUCCESS","executionError":null"#,
            with: #""status":"FAILURE","executionError":\#(executionError)"#
        )
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"executeTransaction":{"effects":\#(failed)}}}"#)])

        let transaction = SuiTransactionData(bcsRepresentation: Data([1]))

        let effects = try await client(transport).execute(transaction, signatures: [Data([0xFF])])

        let variables = try #require(try await transport.variables().first)
        #expect(variables["transaction"] as? String == "AQ==")
        #expect(variables["signatures"] as? [String] == ["/w=="])
        #expect(effects.status == expected)
    }

    @Test(
        "Turns transport, protocol and shape problems into typed errors",
        arguments: [
            (HTTPTransportStub.Response.json("busy", statusCode: 503), SuiGraphQLError.httpStatus(503)),
            (.json(#"{"data":null,"errors":[{"message":"Invalid signature"}]}"#), .rejected(["Invalid signature"])),
            (.json("not json"), .malformedResponse),
            (.json(#"{"data":null}"#), .malformedResponse),
            (.json(#"{"data":{"epoch":null}}"#), .malformedResponse),
            (.json(#"{"data":{"epoch":{"referenceGasPrice":"-1"}}}"#), .malformedResponse),
        ]
    )
    func mapsErrors(response: HTTPTransportStub.Response, expected: SuiGraphQLError) async {
        let transport = HTTPTransportStub(responses: [response])

        await #expect(throws: expected) {
            try await client(transport).referenceGasPrice()
        }
    }

    @Test("Rejects effects with an unknown status", .tags(.security))
    func rejectsUnknownStatus() async {
        let unknown = Self.effects.replacing("SUCCESS", with: "PENDING")
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"simulateTransaction":{"effects":\#(unknown)}}}"#)])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).simulate(SuiTransactionData(bcsRepresentation: Data([1])))
        }
    }

    @Test("Reads an address that never enabled aliases as its only alias")
    func readsDisabledAliases() async throws {
        let owner = try #require(SuiAddress(Self.owner))
        let transport = HTTPTransportStub(responses: [.json(#"{"data":{"object":null}}"#)])

        let aliases = try await client(transport).addressAliases(of: owner)

        let variables = try await transport.variables()
        #expect(aliases.aliases == [owner])
        #expect(!aliases.isEnabled)
        #expect(variables.first?["address"] as? String == AddressAliasModule.aliasesObjectID(of: owner).description)
    }

    @Test("Reads the alias set of an address and the object that holds it")
    func readsEnabledAliases() async throws {
        let owner = try #require(SuiAddress(Self.owner))
        let alias = Self.objectID("cd")
        let transport = HTTPTransportStub(responses: [.json(Self.aliasesObject(aliases: [Self.owner, alias]))])

        let aliases = try await client(transport).addressAliases(of: owner)

        let object = SuiSharedObjectReference(objectID: AddressAliasModule.aliasesObjectID(of: owner), initialSharedVersion: 8)
        #expect(aliases.aliases == [owner, try #require(SuiAddress(alias))])
        #expect(aliases.isEnabled)
        #expect(aliases.object == object)
    }

    @Test(
        "Refuses an alias set that is not the address's own or not an alias set",
        .tags(.security),
        arguments: [
            Self.aliasesObject(ownerAddress: Self.objectID("cd")),
            Self.aliasesObject(ownerKind: "AddressOwner"),
            Self.aliasesObject(type: "0x2::address_alias::AddressAliases"),
            Self.aliasesObject(startVersion: "null"),
            Self.aliasesObject(aliases: []),
            Self.aliasesObject(aliases: ["0x2"]),
            Self.aliasesObject(aliases: [Self.owner, Self.owner]),
        ]
    )
    func rejectsForeignAliases(body: String) async throws {
        let transport = HTTPTransportStub(responses: [.json(body)])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).addressAliases(of: try #require(SuiAddress(Self.owner)))
        }
    }

    @Test("Reads the initial shared version of the alias state")
    func readsAliasStateVersion() async throws {
        let body = #"{"data":{"object":{"owner":{"kind":"Shared","initialSharedVersion":830599660}}}}"#
        let transport = HTTPTransportStub(responses: [.json(body)])

        let version = try await client(transport).addressAliasStateVersion()

        let variables = try await transport.variables()
        #expect(version == 830_599_660)
        #expect(variables.first?["address"] as? String == AddressAliasModule.stateObjectID.description)
    }

    @Test(
        "Refuses an alias state that is missing or not shared",
        arguments: [
            #"{"data":{"object":null}}"#,
            #"{"data":{"object":{"owner":{"kind":"Immutable"}}}}"#,
            #"{"data":{"object":{"owner":{"kind":"Shared","initialSharedVersion":null}}}}"#,
        ]
    )
    func rejectsUnsharedAliasState(body: String) async {
        let transport = HTTPTransportStub(responses: [.json(body)])

        await #expect(throws: SuiGraphQLError.malformedResponse) {
            try await client(transport).addressAliasStateVersion()
        }
    }

    private func client(_ transport: HTTPTransportStub) -> SuiGraphQLClient {
        SuiGraphQLClient(endpoint: Self.endpoint, transport: transport)
    }

    private func coinPage(objectIDs: [String], hasNextPage: Bool, endCursor: String?) -> String {
        let nodes = objectIDs.map { id in
            """
            {"address":"\(Self.objectID(id))","version":7,"digest":"\(Self.coinDigest)",\
            "contents":{"json":{"id":"\(Self.objectID(id))","balance":"10000000000"}}}
            """
        }
        let cursor = endCursor.map { "\"\($0)\"" } ?? "null"
        return """
            {"data":{"address":{"objects":{"pageInfo":{"hasNextPage":\(hasNextPage),"endCursor":\(cursor)},\
            "nodes":[\(nodes.joined(separator: ","))]}}}}
            """
    }

    private static func aliasesObject(
        ownerKind: String = "ConsensusAddressOwner",
        ownerAddress: String = owner,
        startVersion: String = "8",
        type: String = AddressAliasModule.aliasesType,
        aliases: [String] = [owner]
    ) -> String {
        let contents = aliases.map { "\"\($0)\"" }.joined(separator: ",")
        return """
            {"data":{"object":{"owner":{"kind":"\(ownerKind)","startVersion":\(startVersion),\
            "address":{"address":"\(ownerAddress)"}},"asMoveObject":{"contents":{"type":{"repr":"\(type)"},\
            "json":{"id":"\(objectID("ee"))","aliases":{"contents":[\(contents)]}}}}}}}
            """
    }

    private static func objectID(_ byte: String) -> String {
        "0x" + String(repeating: byte, count: 32)
    }
}
