import SwiftUI

@main
struct SuiPasskeyWalletApp: App {
    @State private var coordinator = WalletDependencies.live(configuration: WalletConfiguration()).map { dependencies in
        AppCoordinator(
            startupProcessor: StartupProcessor(store: dependencies.store),
            factory: CommonModuleFactory(dependencies: dependencies)
        )
    }

    var body: some Scene {
        WindowGroup {
            if let coordinator {
                AppCoordinatorView(coordinator: coordinator)
            } else {
                ConfigurationRequiredView()
            }
        }
    }
}
