import Foundation

/// A Sui network reached through its GraphQL endpoint.
public struct SuiNetwork: Hashable, Sendable {
    public static let mainnet = SuiNetwork(name: "mainnet")
    public static let testnet = SuiNetwork(name: "testnet")
    public static let devnet = SuiNetwork(name: "devnet")

    private static let loopbackHosts: Set<String> = ["localhost", "127.0.0.1", "::1"]

    public let graphQLEndpoint: URL

    /// Returns `nil` unless `graphQLEndpoint` uses HTTPS, or plain HTTP on the loopback interface for a local network.
    public init?(graphQLEndpoint: URL) {
        switch graphQLEndpoint.scheme?.lowercased() {
        case "https":
            break
        case "http" where graphQLEndpoint.host.map(Self.loopbackHosts.contains) == true:
            break
        default:
            return nil
        }
        self.graphQLEndpoint = graphQLEndpoint
    }

    private init(name: String) {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "graphql.\(name).sui.io"
        components.path = "/graphql"
        guard let endpoint = components.url else {
            preconditionFailure("The public endpoint of \(name) is a valid URL")
        }
        graphQLEndpoint = endpoint
    }
}
