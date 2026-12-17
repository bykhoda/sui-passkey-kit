internal import SuiFoundation
import Foundation

struct ProgrammableTransaction: Sendable {
    enum Input: Sendable {
        case pure(Data)
        case ownedObject(SuiObjectReference)
        case sharedObject(SuiSharedObjectReference, isMutable: Bool)

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .pure(let bytes):
                encoder.encode(byte: 0)
                encoder.encode(byteVector: bytes)
            case .ownedObject(let reference):
                encoder.encode(byte: 1)
                encoder.encode(byte: 0)
                reference.encode(into: &encoder)
            case .sharedObject(let reference, let isMutable):
                encoder.encode(byte: 1)
                encoder.encode(byte: 1)
                encoder.encode(rawBytes: reference.objectID.rawValue)
                encoder.encode(uint64: reference.initialSharedVersion)
                encoder.encode(byte: isMutable ? 1 : 0)
            }
        }
    }

    enum Argument: Sendable {
        case gasCoin
        case input(UInt16)
        case nestedResult(command: UInt16, result: UInt16)

        static func encode(_ arguments: [Argument], into encoder: inout BCSEncoder) {
            encoder.encode(uleb128: arguments.count)
            for argument in arguments {
                argument.encode(into: &encoder)
            }
        }

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .gasCoin:
                encoder.encode(byte: 0)
            case .input(let index):
                encoder.encode(byte: 1)
                encoder.encode(uint16: index)
            case .nestedResult(let command, let result):
                encoder.encode(byte: 3)
                encoder.encode(uint16: command)
                encoder.encode(uint16: result)
            }
        }
    }

    struct MoveCall: Sendable {
        let packageID: SuiAddress
        let module: String
        let function: String
        let arguments: [Argument]

        private static let typeArgumentCount = 0

        func encode(into encoder: inout BCSEncoder) {
            encoder.encode(rawBytes: packageID.rawValue)
            encoder.encode(string: module)
            encoder.encode(string: function)
            encoder.encode(uleb128: Self.typeArgumentCount)
            Argument.encode(arguments, into: &encoder)
        }
    }

    enum Command: Sendable {
        case moveCall(MoveCall)
        case transferObjects([Argument], recipient: Argument)
        case splitCoins(Argument, amounts: [Argument])
        case mergeCoins(Argument, sources: [Argument])

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .moveCall(let call):
                encoder.encode(byte: 0)
                call.encode(into: &encoder)
            case .transferObjects(let objects, let recipient):
                encoder.encode(byte: 1)
                Argument.encode(objects, into: &encoder)
                recipient.encode(into: &encoder)
            case .splitCoins(let coin, let amounts):
                encoder.encode(byte: 2)
                coin.encode(into: &encoder)
                Argument.encode(amounts, into: &encoder)
            case .mergeCoins(let coin, let sources):
                encoder.encode(byte: 3)
                coin.encode(into: &encoder)
                Argument.encode(sources, into: &encoder)
            }
        }
    }

    let inputs: [Input]
    let commands: [Command]

    func encode(into encoder: inout BCSEncoder) {
        encoder.encode(uleb128: inputs.count)
        for input in inputs {
            input.encode(into: &encoder)
        }
        encoder.encode(uleb128: commands.count)
        for command in commands {
            command.encode(into: &encoder)
        }
    }
}
