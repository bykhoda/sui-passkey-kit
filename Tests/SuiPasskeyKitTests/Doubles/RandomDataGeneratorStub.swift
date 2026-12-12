import Foundation
@testable import SuiPasskeyKit

struct RandomDataGeneratorStub: RandomDataGenerating {
    func randomData(count: Int) -> Data {
        Data((0..<count).map { UInt8(truncatingIfNeeded: $0) })
    }
}
