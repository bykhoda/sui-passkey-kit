import Foundation
import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Intent message", .tags(.conformance))
struct IntentMessageTests {
    @Test("Matches the reference serialization and digest", arguments: ConformanceVectors.shared.signing)
    func matchesReference(vector: SigningVector) {
        let message = vector.makeIntentMessage()

        #expect(message.serializedRepresentation == vector.intentMessage)
        #expect(message.digest == vector.digest)
    }

    @Test("Separates transaction and personal message domains")
    func separatesDomains() {
        let payload = Data("same bytes".utf8)

        #expect(IntentMessage.transaction(payload).digest != IntentMessage.personalMessage(payload).digest)
    }
}
