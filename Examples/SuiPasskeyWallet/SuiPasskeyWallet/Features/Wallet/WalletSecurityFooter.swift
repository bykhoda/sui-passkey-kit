import SwiftUI

struct WalletSecurityFooter: View {
    let security: AccountSecurity?
    let supportsHybridAccounts: Bool

    var body: some View {
        switch security {
        case .passkey, .upgradeStarted:
            if supportsHybridAccounts {
                Text("""
                    A quantum computer could break the passkey's P-256 key. The upgrade adds an ML-DSA-65 key on this device \
                    and keeps the address. It needs SUI for the gas of three transactions.
                    """)
            } else {
                Text("Upgrading to a quantum-safe account needs iOS 26.")
            }
        case .hybrid:
            if supportsHybridAccounts {
                Text("The passkey and an ML-DSA-65 key on this device sign together. There is no backup key.")
            } else {
                Text("Signing with the passkey and the device key needs iOS 26.")
            }
        case .otherSigners:
            Text("""
                The passkey no longer signs alone. If you upgraded this account on another device, send from there; \
                otherwise someone else can move its funds.
                """)
        case nil:
            EmptyView()
        }
    }
}
