import SwiftUI

struct ConfigurationRequiredView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Passkeys are not configured", systemImage: "person.badge.key")
        } description: {
            Text(
                "On a device the app signs only with real passkeys. "
                    + "Copy Configuration/Local.xcconfig.example to Local.xcconfig and set your team and domain."
            )
        }
    }
}
