import SwiftUI

struct SoftwareAuthenticatorNotice: View {
    var body: some View {
        Section {
            Label {
                Text("Keys are CryptoKit keys the app keeps in its Keychain, not passkeys. Add Local.xcconfig to use real passkeys.")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        } header: {
            Text("Simulator mode")
        }
    }
}
