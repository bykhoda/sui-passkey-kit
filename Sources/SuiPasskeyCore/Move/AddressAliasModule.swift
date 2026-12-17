internal import SuiFoundation
import Foundation

package enum AddressAliasModule {
    enum Function: String {
        case enable
        case add
        case replaceAll = "replace_all"
    }

    package static let stateObjectID = SuiAddress(systemAddress: 0xa)
    package static let aliasesType = MoveStructTag(
        address: .suiFramework,
        module: name,
        name: "AddressAliases"
    ).description

    static let name = "address_alias"

    private static let childObjectIDScope: UInt8 = 0xf0
    private static let derivedObjectKey = MoveStructTag(
        address: .suiFramework,
        module: "derived_object",
        name: "DerivedObjectKey",
        typeParameters: [
            MoveStructTag(
                address: .suiFramework,
                module: name,
                name: "AliasKey"
            ),
        ]
    )

    package static func aliasesObjectID(of owner: SuiAddress) -> SuiAddress {
        var encoder = BCSEncoder()
        encoder.encode(byte: childObjectIDScope)
        encoder.encode(rawBytes: stateObjectID.rawValue)
        encoder.encode(uint64: UInt64(SuiAddress.length))
        encoder.encode(rawBytes: owner.rawValue)
        derivedObjectKey.encodeAsTypeTag(into: &encoder)
        return SuiAddress(hashing: encoder.data)
    }
}
