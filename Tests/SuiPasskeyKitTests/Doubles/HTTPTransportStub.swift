import Foundation
@testable import SuiPasskeyKit

actor HTTPTransportStub: HTTPTransporting {
    struct Response: Sendable {
        let statusCode: Int
        let body: Data

        static func json(_ body: String, statusCode: Int = 200) -> Response {
            Response(statusCode: statusCode, body: Data(body.utf8))
        }
    }

    private(set) var requests: [URLRequest] = []
    private var responses: [Response]

    init(responses: [Response]) {
        self.responses = responses
    }

    func data(for request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)
        guard !responses.isEmpty, let url = request.url else {
            throw URLError(.badServerResponse)
        }
        let response = responses.removeFirst()
        guard let httpResponse = HTTPURLResponse(url: url, statusCode: response.statusCode, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badServerResponse)
        }
        return (response.body, httpResponse)
    }

    nonisolated func variables() async throws -> [[String: Any]] {
        try await requests.map { request in
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
            guard let variables = body?["variables"] as? [String: Any] else {
                throw URLError(.cannotParseResponse)
            }
            return variables
        }
    }
}
