# Sui Passkey Wallet

A minimal iOS wallet on devnet built with SuiPasskeyKit. It creates an account, recovers it from two signatures, requests SUI from the devnet faucet and sends SUI.

## Run on the simulator

Open `SuiPasskeyWallet.xcodeproj` and run the `SuiPasskeyWallet` scheme. No signing team or domain is needed.

Without a relying party the app signs with `SoftwarePasskeyAuthenticator`, which builds the same WebAuthn structures as the platform authenticator from CryptoKit keys kept in the app's Keychain. Everything after the authenticator is the production code path: `PasskeyRegistrar` verifies the registration, `PasskeyAccountRecoverer` recovers the key, and devnet validators check the SIP-9 signatures. The keys are not passkeys, so the app labels this mode.

## Use real passkeys

1. Serve `https://<your-domain>/.well-known/apple-app-site-association` with your app ID under `webcredentials`, as described in the package [setup](../../README.md#setup).
2. Copy `Configuration/Local.xcconfig.example` to `Configuration/Local.xcconfig` and set your team, bundle identifier and domain. Git ignores this file.
3. Run on a device or a simulator signed in to iCloud.

The app then uses `PlatformPasskeyAuthenticator`: Face ID or Touch ID approves every signature, and the passkey syncs through iCloud Keychain.

## Try recovery

Tap **Forget account on this device**, enter the same name and tap **Recover account**. The key stays with the authenticator, so two assertions are enough to bring the account back with the same address.

## Structure

| Folder | Contents |
| --- | --- |
| `App` | Composition root, configuration, `AppCoordinator` and the `ModuleFactory` that builds each screen |
| `Authentication` | `SoftwarePasskeyAuthenticator` and its key store |
| `Features` | One folder per screen: its view, view model and `Routable` protocol, plus `WalletCoordinator` for the wallet flow |
| `Network` | Devnet faucet and Suiscan links |
| `Services` | The protocols view models depend on, and the package types that conform to them |
| `Shared` | Amount parsing and error messages |

A view model asks its coordinator to navigate through the screen's `Routable` protocol and holds it weakly. Coordinators own the view models and decide what is on screen, and view models reach the network and the Keychain only through `Services` protocols, so the tests replace both.
