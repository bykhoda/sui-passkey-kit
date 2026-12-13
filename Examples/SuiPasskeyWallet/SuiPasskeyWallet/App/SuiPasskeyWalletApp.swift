import SwiftUI

@main
struct SuiPasskeyWalletApp: App {
    @State private var model = WalletDependencies.live(configuration: WalletConfiguration()).map { AppModel(dependencies: $0) }

    var body: some Scene {
        WindowGroup {
            if let model {
                RootView(model: model)
            } else {
                ConfigurationRequiredView()
            }
        }
    }
}
