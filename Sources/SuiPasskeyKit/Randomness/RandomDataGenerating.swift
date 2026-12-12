import Foundation

protocol RandomDataGenerating: Sendable {
    func randomData(count: Int) -> Data
}
