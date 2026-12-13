import Foundation
import SuiPasskeyKit

/// Requests test SUI from the public devnet faucet.
struct DevnetFaucet: DevnetFunding {
    struct Failure: Error, Equatable {
        static let maximumBodyLength = 200

        let statusCode: Int?
        /// The start of the response body, which usually explains a refusal such as a rate limit.
        let body: String?
    }

    private struct Response: Decodable {
        let status: String
    }

    private let endpoint: URL
    private let session: URLSession

    init(session: URLSession = .shared) {
        guard let endpoint = URL(string: "https://faucet.devnet.sui.io/v2/gas") else {
            preconditionFailure("The devnet faucet endpoint is a valid URL")
        }
        self.endpoint = endpoint
        self.session = session
    }

    func fund(_ recipient: SuiAddress) async throws {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["FixedAmountRequest": ["recipient": recipient.description]])
        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode
        let status = try? JSONDecoder().decode(Response.self, from: data).status
        guard statusCode.map((200..<300).contains) == true, status == "Success" else {
            let body = String(bytes: data.prefix(Failure.maximumBodyLength), encoding: .utf8)
            throw Failure(statusCode: statusCode, body: body?.isEmpty == false ? body : nil)
        }
    }
}
