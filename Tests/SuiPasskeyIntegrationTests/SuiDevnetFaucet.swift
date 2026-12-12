import Foundation
import SuiPasskeyKit

struct SuiDevnetFaucet: Sendable {
    struct Failure: Error, CustomStringConvertible {
        let statusCode: Int?
        let body: String?

        var description: String {
            "Faucet answered \(statusCode.map(String.init) ?? "without HTTP"): \(body ?? "a binary body")"
        }
    }

    private struct Response: Decodable {
        let status: String
    }

    private static let endpoint = URL(string: "https://faucet.devnet.sui.io/v2/gas")

    func fund(_ recipient: SuiAddress) async throws {
        guard let endpoint = Self.endpoint else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["FixedAmountRequest": ["recipient": recipient.description]])
        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode
        guard
            statusCode.map((200..<300).contains) == true,
            (try? JSONDecoder().decode(Response.self, from: data))?.status == "Success"
        else {
            throw Failure(statusCode: statusCode, body: String(bytes: data, encoding: .utf8))
        }
    }
}
