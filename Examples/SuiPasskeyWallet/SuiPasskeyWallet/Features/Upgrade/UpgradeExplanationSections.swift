import SwiftUI

struct UpgradeExplanationSections: View {
    let usesSoftwareDeviceKey: Bool

    var body: some View {
        Section {
            Text("""
                The account keeps its address, coins and objects. Afterwards the passkey and a new ML-DSA-65 key \
                on this device sign together, so breaking the passkey's P-256 key alone cannot move the funds.
                """)
        } header: {
            Text("What changes")
        } footer: {
            Text("""
                The passkey signs two transactions, then the passkey and the device key sign the third. The account pays \
                gas for each, and a step already done is skipped, so the upgrade can run again after an error.
                """)
        }
        Section {
            Label(
                "This devnet demo adds no backup key. Losing this device or the passkey loses the account.",
                systemImage: "exclamationmark.triangle"
            )
            if usesSoftwareDeviceKey {
                Label(
                    "On the simulator the device key is a software key in the app's Keychain, not a Secure Enclave key.",
                    systemImage: "desktopcomputer"
                )
            }
        } header: {
            Text("Before you upgrade")
        }
    }
}
