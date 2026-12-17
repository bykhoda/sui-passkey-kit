import Foundation
@testable import SuiPasskeyCore
import SuiPasskeyTestSupport
import Testing

@Suite("Programmable transaction")
struct ProgrammableTransactionTests {
    @Test("Serializes Move calls like the TS SDK", .tags(.conformance), arguments: ConformanceVectors.shared.moveCalls)
    func serializesMoveCallLikeTypeScript(vector: MoveCallVector) throws {
        let inputs = try vector.sharedObject.map { shared in
            let reference = try #require(shared.reference)
            let isMutable = try #require(shared.mutable as Bool?)
            return [ProgrammableTransaction.Input.sharedObject(reference, isMutable: isMutable)]
        }
        let call = ProgrammableTransaction.MoveCall(
            packageID: try #require(SuiAddress(vector.package)),
            module: vector.module,
            function: vector.function,
            arguments: vector.arguments.map(ProgrammableTransaction.Argument.input)
        )

        let kind = SuiTransactionKind(
            ProgrammableTransaction(
                inputs: inputs ?? [],
                commands: [.moveCall(call)]
            )
        )

        #expect(kind.bcsRepresentation == vector.transactionKind)
    }

    @Test("Calls Move functions in the Sui framework")
    func locatesSuiFramework() throws {
        let vector = try #require(ConformanceVectors.shared.moveCalls.first)

        #expect(SuiAddress.suiFramework.description == vector.package)
    }
}
