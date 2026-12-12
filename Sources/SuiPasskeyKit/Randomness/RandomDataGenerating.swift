import Foundation

protocol RandomDataGenerating: Sendable {
    func randomData(count: Int) -> Data
}

extension RandomDataGenerating {
    func makeChallenge() -> Data {
        randomData(count: 32)
    }
}
