internal import SuiFoundation
import Foundation

struct ProgrammableTransaction: Sendable {
    enum Input: Sendable {
        case pure(Data)
        case ownedObject(SuiObjectReference)

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .pure(let bytes):
                encoder.encode(byte: 0)
                encoder.encode(byteVector: bytes)
            case .ownedObject(let reference):
                encoder.encode(byte: 1)
                encoder.encode(byte: 0)
                reference.encode(into: &encoder)
            }
        }
    }

    enum Argument: Sendable {
        case gasCoin
        case input(UInt16)
        case nestedResult(command: UInt16, result: UInt16)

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

    enum Command: Sendable {
        case transferObjects([Argument], recipient: Argument)
        case splitCoins(Argument, amounts: [Argument])
        case mergeCoins(Argument, sources: [Argument])

        func encode(into encoder: inout BCSEncoder) {
            switch self {
            case .transferObjects(let objects, let recipient):
                encoder.encode(byte: 1)
                Self.encode(objects, into: &encoder)
                recipient.encode(into: &encoder)
            case .splitCoins(let coin, let amounts):
                encoder.encode(byte: 2)
                coin.encode(into: &encoder)
                Self.encode(amounts, into: &encoder)
            case .mergeCoins(let coin, let sources):
                encoder.encode(byte: 3)
                coin.encode(into: &encoder)
                Self.encode(sources, into: &encoder)
            }
        }

        private static func encode(_ arguments: [Argument], into encoder: inout BCSEncoder) {
            encoder.encode(uleb128: arguments.count)
            for argument in arguments {
                argument.encode(into: &encoder)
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
