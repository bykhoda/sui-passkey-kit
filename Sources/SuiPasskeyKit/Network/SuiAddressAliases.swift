/// The addresses whose signatures Sui accepts for an address.
public struct SuiAddressAliases: Hashable, Sendable {
    /// The address the aliases sign for.
    public let address: SuiAddress
    /// The addresses whose signatures are accepted for ``address``. An address that never enabled aliases is only its own.
    public let aliases: [SuiAddress]

    let object: SuiSharedObjectReference?

    /// Whether ``address`` enabled aliases, so its alias set lives on chain and can change.
    public var isEnabled: Bool {
        object != nil
    }

    init(address: SuiAddress) {
        self.address = address
        aliases = [address]
        object = nil
    }

    init(address: SuiAddress, aliases: [SuiAddress], object: SuiSharedObjectReference) {
        self.address = address
        self.aliases = aliases
        self.object = object
    }
}
