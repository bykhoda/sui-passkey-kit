internal import SuiFoundation
import Foundation

/// BCS-serialized `TransactionKind`: the commands of a transaction, without its sender and gas.
public struct SuiTransactionKind: Hashable, Sendable {
    private static let programmableTransactionTag: UInt8 = 0

    public let bcsRepresentation: Data

    /// Wraps transaction kind bytes produced by another builder.
    public init(bcsRepresentation: Data) {
        self.bcsRepresentation = bcsRepresentation
    }

    init(_ transaction: ProgrammableTransaction) {
        var encoder = BCSEncoder()
        encoder.encode(byte: Self.programmableTransactionTag)
        transaction.encode(into: &encoder)
        bcsRepresentation = encoder.data
    }

    /// Builds a transfer that splits `amount` MIST off the gas coin and sends it to `recipient`.
    public static func transferSUI(amount: UInt64, to recipient: SuiAddress) -> SuiTransactionKind {
        SuiTransactionKind(
            ProgrammableTransaction(
                inputs: [.pure(Self.encoded(amount)), .pure(recipient.rawValue)],
                commands: [
                    .splitCoins(.gasCoin, amounts: [.input(0)]),
                    .transferObjects([.nestedResult(command: 0, result: 0)], recipient: .input(1)),
                ]
            )
        )
    }

    /// Builds a transfer that sends the gas coin itself to `recipient`, after the gas payment coins are merged into it
    /// and gas is charged from it.
    public static func transferAllSUI(to recipient: SuiAddress) -> SuiTransactionKind {
        SuiTransactionKind(
            ProgrammableTransaction(
                inputs: [.pure(recipient.rawValue)],
                commands: [.transferObjects([.gasCoin], recipient: .input(0))]
            )
        )
    }

    /// Builds a transfer that merges `mergedCoins` into `coin`, splits `amount` MIST off it and sends it to `recipient`.
    ///
    /// The coins are the sender's own, so the transfer leaves the gas coin alone and someone else can pay for gas.
    public static func transferSUI(
        amount: UInt64,
        to recipient: SuiAddress,
        from coin: SuiObjectReference,
        merging mergedCoins: [SuiObjectReference] = []
    ) -> SuiTransactionKind {
        let merge = MergedCoins(coin: coin, merging: mergedCoins)
        let amountIndex = UInt16(merge.inputs.count)
        let splitIndex = UInt16(merge.commands.count)
        return SuiTransactionKind(
            ProgrammableTransaction(
                inputs: merge.inputs + [.pure(Self.encoded(amount)), .pure(recipient.rawValue)],
                commands: merge.commands + [
                    .splitCoins(.input(0), amounts: [.input(amountIndex)]),
                    .transferObjects([.nestedResult(command: splitIndex, result: 0)], recipient: .input(amountIndex + 1)),
                ]
            )
        )
    }

    /// Builds a transfer that merges `mergedCoins` into `coin` and sends `coin` to `recipient`.
    ///
    /// The coins are the sender's own, so the transfer leaves the gas coin alone and someone else can pay for gas.
    public static func transferAllSUI(
        to recipient: SuiAddress,
        from coin: SuiObjectReference,
        merging mergedCoins: [SuiObjectReference] = []
    ) -> SuiTransactionKind {
        let merge = MergedCoins(coin: coin, merging: mergedCoins)
        let recipientIndex = UInt16(merge.inputs.count)
        return SuiTransactionKind(
            ProgrammableTransaction(
                inputs: merge.inputs + [.pure(recipient.rawValue)],
                commands: merge.commands + [.transferObjects([.input(0)], recipient: .input(recipientIndex))]
            )
        )
    }

    package static func enableAddressAliases(stateInitialSharedVersion: UInt64) -> SuiTransactionKind {
        let state = SuiSharedObjectReference(
            objectID: AddressAliasModule.stateObjectID,
            initialSharedVersion: stateInitialSharedVersion
        )
        return addressAliasCall(
            .enable,
            inputs: [.sharedObject(state, isMutable: true)]
        )
    }

    package static func addAddressAlias(
        _ alias: SuiAddress,
        to aliases: SuiSharedObjectReference
    ) -> SuiTransactionKind {
        addressAliasCall(
            .add,
            inputs: [
                .sharedObject(aliases, isMutable: true),
                .pure(alias.rawValue),
            ]
        )
    }

    package static func replaceAddressAliases(
        with addresses: [SuiAddress],
        in aliases: SuiSharedObjectReference
    ) -> SuiTransactionKind {
        var encoder = BCSEncoder()
        encoder.encode(uleb128: addresses.count)
        addresses.forEach { encoder.encode(rawBytes: $0.rawValue) }
        return addressAliasCall(
            .replaceAll,
            inputs: [
                .sharedObject(aliases, isMutable: true),
                .pure(encoder.data),
            ]
        )
    }

    private static func addressAliasCall(
        _ function: AddressAliasModule.Function,
        inputs: [ProgrammableTransaction.Input]
    ) -> SuiTransactionKind {
        let call = ProgrammableTransaction.MoveCall(
            packageID: .suiFramework,
            module: AddressAliasModule.name,
            function: function.rawValue,
            arguments: inputs.indices.map { .input(UInt16($0)) }
        )
        return SuiTransactionKind(
            ProgrammableTransaction(
                inputs: inputs,
                commands: [.moveCall(call)]
            )
        )
    }

    private static func encoded(_ amount: UInt64) -> Data {
        var encoder = BCSEncoder()
        encoder.encode(uint64: amount)
        return encoder.data
    }
}

private struct MergedCoins {
    let inputs: [ProgrammableTransaction.Input]
    let commands: [ProgrammableTransaction.Command]

    init(coin: SuiObjectReference, merging mergedCoins: [SuiObjectReference]) {
        precondition(mergedCoins.count < Int(UInt16.max) - 2, "A programmable transaction indexes its inputs with u16")
        inputs = ([coin] + mergedCoins).map(ProgrammableTransaction.Input.ownedObject)
        let sources = mergedCoins.indices.map { ProgrammableTransaction.Argument.input(UInt16($0 + 1)) }
        commands = sources.isEmpty ? [] : [.mergeCoins(.input(0), sources: sources)]
    }
}
