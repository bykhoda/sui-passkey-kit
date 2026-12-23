# SuiPasskeyKit

[![CI](https://github.com/bykhoda/sui-passkey-kit/actions/workflows/ci.yml/badge.svg)](https://github.com/bykhoda/sui-passkey-kit/actions/workflows/ci.yml)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://swift.org)
[![Platforms](https://img.shields.io/badge/platforms-iOS%2016%20%7C%20macOS%2013%20%7C%20visionOS%201-blue)](#requirements)
[![SwiftPM](https://img.shields.io/badge/SwiftPM-compatible-brightgreen)](https://swift.org/package-manager)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)
[![Documentation](https://img.shields.io/badge/docs-DocC-orange)](https://bykhoda.github.io/sui-passkey-kit/documentation/suipasskeykit)

Seedless Sui accounts on Apple platforms. SuiPasskeyKit implements the Sui passkey signature scheme ([SIP-9](https://github.com/sui-foundation/sips/blob/main/sips/sip-9.md)) natively in Swift: users create an account and approve transactions with Face ID or Touch ID, while the private key stays in the system passkey store and is never exposed to the app.

- **Zero dependencies.** CryptoKit, AuthenticationServices and Security only. BLAKE2b, BCS and CBOR are implemented in the package.
- **Byte-for-byte compatible.** Addresses, intent digests, BCS, BLAKE2b and serialized signatures are tested against vectors produced by the official `@mysten/sui` TypeScript SDK.
- **Quantum-safe accounts.** A hybrid multisig adds ML-DSA-65 keys to the passkey, so a quantum computer that breaks the passkey cannot spend what the account holds. An existing passkey account becomes one in place and keeps its address, coins and objects.
- **Talks to Sui directly.** A URLSession-only GraphQL client builds, simulates, signs and executes SUI transfers, including sponsored ones; a nightly job proves on devnet that validators accept the signatures.
- **Verified before use.** Registration and assertion ceremonies are validated and signatures are verified locally before they are returned.
- **Swift 6 strict concurrency.** Sendable value types, actors and `async`/`await` throughout.

## Requirements

- iOS 16, macOS 13 or visionOS 1
- Xcode 16.4 or later
- Signing for hybrid accounts: iOS 26, macOS 26 or visionOS 26, built with Xcode 26
- An associated domain that serves `webcredentials` for your app

## Installation

<!-- x-release-please-start-version -->
```swift
dependencies: [
    .package(url: "https://github.com/bykhoda/sui-passkey-kit.git", from: "0.5.1")
]
```
<!-- x-release-please-end -->

Then add `SuiPasskeyKit` to your target.

## Setup

Passkeys are bound to a domain. Add the Associated Domains capability with `webcredentials:example.com` and serve `https://example.com/.well-known/apple-app-site-association`:

```json
{
  "webcredentials": {
    "apps": ["TEAMID.com.example.wallet"]
  }
}
```

## Usage

### Create an account

```swift
import SuiPasskeyKit

let authenticator = PlatformPasskeyAuthenticator(relyingPartyID: "example.com") {
    windowScene.keyWindow ?? ASPresentationAnchor()
}
let store = KeychainPasskeyAccountStore()
let registrar = PasskeyRegistrar(authenticator: authenticator, store: store)

let account = try await registrar.register(userName: "alice")
print(account.address) // 0x…
```

The public key of a passkey is only available during registration, so the registrar saves the account before returning it. If only saving fails, it throws `PasskeyPersistenceError` with the created account so that you can save it again. Read accounts back from the store instead of keeping copies elsewhere:

```swift
let accounts = try await store.accounts()
```

### Recover an account

A passkey synced to a new device has no account there until the app learns its public key, which is only returned at registration. Keep accounts in the store as the primary source, and recover the key when it is missing:

```swift
let recoverer = PasskeyAccountRecoverer(authenticator: authenticator, store: store)
let account = try await recoverer.recoverAccount(userName: "alice")
```

The user confirms two prompts. One ECDSA signature fits up to four public keys, so the recoverer asks the same passkey for two assertions over fresh random challenges, takes the only key they share, verifies both ceremonies against it and saves the account. Assertions do not carry the passkey's user name, so the app supplies it.

To get by with one prompt, list the candidates of a single assertion and pick the one whose address already holds objects on chain:

```swift
let candidates = try PasskeyPublicKey.recoveryCandidates(from: assertion)
```

### Send SUI

```swift
let signer = PasskeySigner(account: account, authenticator: authenticator)
let sender = PasskeyTransactionSender(signer: signer, client: SuiGraphQLClient(network: .mainnet))

let effects = try await sender.transferSUI(amount: 1_000_000_000, to: recipient)  // 1 SUI in MIST
print(effects.digest)
```

The sender reads the reference gas price and the account's SUI coins, builds the transaction locally, budgets gas from a simulation as the TypeScript SDK does, and asks the passkey to sign only once the simulation succeeds. It then executes the transaction and checks that the effects belong to it. Public Sui fullnodes no longer serve JSON-RPC, so the client uses the GraphQL endpoint of each network. `execute(_:)` runs the same flow for `SuiTransactionData` built by another library.

### Let a sponsor pay for gas

```swift
struct AppSponsor: SuiTransactionSponsor {
    func sponsor(_ kind: SuiTransactionKind, sender: SuiAddress) async throws -> SuiTransactionData {
        // Ask your backend or Enoki to add its gas to the transaction kind.
    }

    func execute(_ transaction: SuiTransactionData, senderSignature: Data) async throws -> SuiTransactionEffects {
        // Let the sponsor execute, or execute with both signatures through SuiGraphQLClient.
    }
}

let effects = try await sender.transferSUI(amount: 1_000_000_000, to: recipient, sponsor: AppSponsor())
```

A sponsored transfer spends the account's own coins and leaves gas to the sponsor, so an account with no SUI for gas can still send. Before the passkey signs, the sender checks that the transaction the sponsor returned runs exactly the commands it asked for, for this account, with gas the account does not pay, and that it succeeds in simulation. The sponsor keeps the signed transaction and can still execute it after a failed or cancelled call, until the coins it spends change. `execute(_:sponsor:)` runs the same flow for a `SuiTransactionKind` built by another library.

### Move to a quantum-safe account

```swift
if #available(iOS 26, macOS 26, visionOS 26, *) {
    let device = try SecureEnclaveMLDSA65Signer()
    let hybrid = try HybridAccount(
        passkeyPublicKey: account.publicKey,
        devicePublicKey: device.publicKey,
        backupPublicKey: backupPublicKey
    )
    try await KeychainMLDSA65KeyStore().save(device)
    try saveHybridAccount(JSONEncoder().encode(hybrid))  // wherever the app keeps its accounts

    let client = SuiGraphQLClient(network: .mainnet)
    let hybridSigner = try HybridSigner(account: hybrid, members: [.passkey(signer), .mldsa65(device)])
    let upgrade = try await PasskeyAccountUpgrader(passkey: signer, hybrid: hybridSigner, client: client).upgrade()
    print(upgrade.digest)

    let sender = PasskeyTransactionSender(signer: hybridSigner, account: account.address, client: client)
    let effects = try await sender.transferSUI(amount: 1_000_000_000, to: recipient)
}
```

`backupPublicKey` belongs to an ML-DSA-65 key kept away from the device, such as one in the Secure Enclave of another device. Leaving it out makes a 2-of-2 that does not survive losing the device or the passkey. Save the device key and the `HybridAccount`, which is `Codable`, before the upgrade: once it lands, the passkey alone no longer signs for the account, and it cannot rebuild the hybrid account's address. Reading the key back with `KeychainMLDSA65KeyStore.signer(for:)` first shows that it restores.

Set `NSFaceIDUsageDescription` in the app's Info.plist. The device key asks for the user's presence on every signature, and without that entry iOS skips Face ID and goes straight to the passcode.

The upgrade keeps the address. The passkey signs two transactions: one enables address aliases and one adds the hybrid account to them. Then the hybrid account signs a third that leaves itself as the only alias. The account pays gas for all three. Between the second and the third, the passkey and the hybrid account both sign for the account.

Steps that already happened are skipped, so `upgrade()` can run again after any error. Until the third transaction is sent, the passkey still signs for the account. An error after that, such as a lost response, may come before or after the network applied it. Run `upgrade()` again: it finishes the job or throws `PasskeyAccountUpgradeError.alreadyUpgraded`, which means the hybrid account already signs. `aliasesOutOfDate` means the node had not yet shown a step the passkey signed, and a new run continues from there. `otherAliases` means nothing was signed. Switch the app to the hybrid account once `upgrade()` returns or throws `alreadyUpgraded`, and from then on send from `account.address` with a `PasskeyTransactionSender` built from the hybrid signer and that address. To recover without the passkey, or without the device, pass the two keys that remain to `HybridSigner`.

When the upgrade is not an option, `transferAllSUI(to: hybrid.address)` moves the account's SUI to the hybrid address instead, with its own gas or, through `transferAllSUI(to:sponsor:)`, a sponsor's. Each call moves up to 256 coins, so call it again while `client.suiCoins(owner: account.address)` still returns coins. The old address then stays exposed, as [Quantum computers](#quantum-computers) explains.

On the Simulator, which has no Secure Enclave, `SoftwareMLDSA65Signer` stands in for the device key on test networks only: its seed is the whole key, it sits in the Simulator's Keychain, and it is gone once the Simulator is erased.

### Sign a transaction

```swift
let signature = try await signer.signTransaction(transactionBytes)

// Submit `signature.base64EncodedString()` with the transaction bytes,
// e.g. via the GraphQL `executeTransaction` mutation.
```

Personal messages work the same way with `signPersonalMessage(_:)`, and `sign(_:)` accepts any `IntentMessage`.

### Verify a signature

A serialized signature carries its own public key, so always verify it against the address you expect:

```swift
let signature = try PasskeySignature(serializedRepresentation: bytes)
try signature.verify(.personalMessage(message), signer: expectedAddress)
```

`verify(_:signer:)` applies the same checks as a Sui validator and throws a `PasskeyError` that explains a rejection; `isValid(for:signer:)` returns a `Bool`.

## Example app

[`Examples/SuiPasskeyWallet`](Examples/SuiPasskeyWallet) is a devnet wallet for iOS that creates, recovers and funds an account and sends SUI. On iOS 26 and later it also upgrades the account to a quantum-safe one that keeps its address. It runs on the simulator without a signing team, with a software authenticator in place of the passkey, and switches to real passkeys once you add your team and domain.

## Architecture

```mermaid
graph TD
    App --> Kit[SuiPasskeyKit]
    Kit --> Core[SuiPasskeyCore]
    Core --> Foundation[SuiFoundation]
    Kit -. AuthenticationServices .-> OS[Platform authenticator]
    Kit -. Security .-> Keychain
```

| Module | Responsibility |
| --- | --- |
| `SuiFoundation` | BLAKE2b, BCS, base58 and base64url primitives |
| `SuiPasskeyCore` | WebAuthn parsing, intent messages, SIP-9 encoding, ceremony verification, P-256 public key recovery, ML-DSA-65 and upgraded multisig verification and BCS `TransactionData`, using Foundation and CryptoKit only |
| `SuiPasskeyKit` | `PlatformPasskeyAuthenticator`, `PasskeyRegistrar`, `PasskeyAccountRecoverer`, `PasskeySigner`, `HybridAccount`, `HybridSigner`, `PasskeyAccountUpgrader`, the ML-DSA-65 signers, `PasskeyTransactionSender`, the GraphQL client and the Keychain stores |

The registrar, the recoverer and the signer depend on protocols (`PasskeyAuthenticating`, `PasskeyAccountStore`) rather than on AuthenticationServices and the Keychain, so they run unchanged against another authenticator, another store or a test double.

## Security model

For every ceremony SuiPasskeyKit checks that:

- the relying party ID hash matches the configured domain;
- the authenticator reports both user presence and user verification;
- the client data type matches the ceremony and its challenge equals the issued challenge or the intent digest;
- the assertion comes from the account's credential;
- the ECDSA signature verifies against the account's public key, normalized to low-S as Sui requires.

Key recovery follows SEC 1 v2, section 4.1.6. It only shows that both signatures come from one key, so the recoverer issues its own random challenges and verifies both ceremonies before it saves the account. Recovery handles public data only, so its arithmetic is not constant time.

The GraphQL node is not trusted with what the passkey signs. The recipient and the amount are encoded locally and the passkey never signs bytes built by the node. The node does choose the gas coins, the gas price and the simulated gas use: prices above the protocol maximum are refused, the budget is capped at the protocol maximum, and every coin reference and response field is validated rather than skipped. Pagination is bounded, so a node cannot keep the client fetching. Execution results are what the node reports; confirm them through a second endpoint where that matters. For an upgrade the node also reports the alias set and the versions of the shared objects the transactions name. The upgrader refuses a set that holds other addresses, and its last transaction replaces the set whole, so once it executes an alias the node hid no longer signs. A node that lies about the set can at most make the upgrade stop or fail. What `upgrade()` returns is still the node's report: read the alias set through a second endpoint before relying on the upgrade.

Attestation statements are not verified: registration requests no attestation, platform passkeys use the `none` format, and a self-custodial wallet trusts the device that created the key.

### Quantum computers

Sui passkey signatures are ECDSA over P-256, and ES256 is the only algorithm AuthenticationServices names for passkeys, so neither this package nor an app can choose another one. A large enough quantum computer could derive the private key from the public key. Every passkey signature carries that key, so it is public once an account has sent a transaction, and whoever derives the private key can move the account's funds. A Sui address is derived from the key that created it, but it can also name other addresses whose signatures the network accepts for it: its aliases. That lets the key behind an address be swapped without moving anything.

Sui already accepts a quantum-safe scheme of its own: ML-DSA-65 from FIPS 204, under signature flag `0x07`. The `mldsa65_auth` protocol flag has been on since protocol version 145, and in December 2026 mainnet ran version 145, testnet 146 and devnet 147. Version 145 also refuses ML-DSA-65 members in the deprecated multisig format, so an account that holds one signs in the upgraded format only.

A `HybridAccount` keeps the passkey and adds what it lacks. It is an upgraded multisig of the passkey, an ML-DSA-65 device key and an optional ML-DSA-65 backup key, each of weight 1 under a threshold of 2. No key reaches the threshold alone, so a quantum adversary who derives the passkey's private key still needs one of the ML-DSA-65 keys, and no known classical attack breaks either kind. The quantum resistance rests on the ML-DSA-65 keys alone, and it lasts while they stay secret: whoever holds one of them and derives the passkey's key, or holds both, can spend. `HybridSigner` signs with enough of the keys to reach the threshold and verifies each signature before combining them, and the nightly devnet job confirms that validators accept the passkey with the device key, and the two ML-DSA-65 keys without the passkey.

The threshold cuts the other way too. A Secure Enclave key is bound to one device and never syncs, and `KeychainMLDSA65KeyStore` keeps keys on the device that saved them. Without a backup key the account is a 2-of-2 that a lost, wiped or replaced device leaves unspendable, however many devices hold the passkey. With one, the passkey and the backup key sign when the device is gone, and the device and backup keys sign when the passkey is. The package does not choose where the backup key lives, and that has to be settled before the account holds anything. A backup key is worth as much to an attacker as the device key. Keep it out of the iCloud Keychain that syncs the passkey, since whoever takes over that account would then hold two keys.

`PasskeyAccountUpgrader` moves a passkey account to a hybrid account through `0x2::address_alias`. The passkey enables aliases and adds the hybrid address. Then the hybrid account replaces the alias set with itself alone. After that, validators accept transactions for the old address only from the hybrid account. Coins, other objects and anything sent to the address later all stay where they are, behind the hybrid account's keys. The passkey leaves the set only through a transaction the network has accepted from the hybrid account. Simulation does not check signatures, so it cannot prove that the hybrid account signs. The last transaction replaces the whole set rather than removing the passkey, so an alias that the GraphQL node did not report does not survive it. Each night the devnet job runs the upgrade and checks that the passkey alone is refused afterwards. In December 2026 address aliases were on in mainnet, testnet and devnet.

Until the last transaction executes, the passkey still signs for the account, and so does anyone who has derived its private key. Such a person can spend from the account, or put their own address in the alias set before the hybrid account gets there. The upgrade then stops with `otherAliases`, and the `transferAllSUI` fallback is no way out either, since the passkey signs that too. An alias set that holds addresses the user never added most likely means the passkey is compromised. The upgrade's own transactions publish the passkey's public key if no earlier one did, so the time to run it is before a quantum computer can break P-256. The upgrade does not take that key back. It stays in the chain's history for good, which is safe only because the passkey never signs a transaction alone again.

Aliases govern transactions only. A personal message the passkey signs still names the old address, and a verifier that derives the address from the key accepts it. `PasskeySignature.verify(_:signer:)` and `isValid(for:signer:)` do exactly that, so after an upgrade they must not be the only check that a personal message comes from that address. A service that signs users in with personal messages has to check the alias set as well, as the GraphQL `verifySignature` query does with `checkAddressAliases`, through a node it trusts. The account is also only as safe as the protocol's enforcement of aliases, and whoever can sign for the hybrid account can change the set again.

The fallback, `transferAllSUI(to:)` or `transferAllSUI(to:sponsor:)`, sends every SUI coin of the passkey account to the hybrid address. That moves the funds, not the signer, because a multisig address follows from its committee. The old address stays exposed: signing the move publishes the passkey's public key if no earlier transaction did, and objects other than SUI coins left there, along with anything sent to it later, remain within reach of a quantum computer. Once the move lands, treat the old address as exposed for good and send nothing more to it. A multisig of a passkey and a Secure Enclave secp256r1 key is not an alternative either. It keeps a key out of reach of software on the device, but not of a quantum computer, since both keys are P-256.

Recorded traffic is a smaller risk. The client sends signed transactions and reads public chain state, so a recording reveals little beyond which addresses a client looked up. URLSession offers the hybrid `X25519MLKEM768` key exchange from iOS 26 and macOS 26, and in December 2026 the public Sui GraphQL endpoints negotiated it. Older systems and endpoints you configure yourself may fall back to a classical key exchange.

### Limitations

- The client data origin is not compared. AuthenticationServices builds the client data itself and the relying party ID hash already binds the ceremony to your domain; a server that verifies assertions from browsers must check the origin on its own.
- `PasskeySignature.verify(_:signer:)` mirrors a Sui validator, which does not know the relying party, so it checks the challenge, the signer and the signature but not the relying party or the flags. Use `PasskeyAssertionVerifier` for a ceremony you started.
- `PasskeyTransactionSender.execute(_:)` signs the bytes it is given as they are, and the system passkey sheet does not show what a transaction does. Pass only transactions your app built or decoded and checked.
- Gas is paid with up to 256 coins, the protocol limit. An account that holds more SUI coins may need to merge them first. `transferAllSUI` moves up to 256 coins per call too, so call it again while `SuiGraphQLClient.suiCoins(owner:)` still returns coins.
- No store keeps a `HybridAccount`. It is `Codable`, and the app keeps it next to the passkey account.
- `PasskeyAccountUpgrader` pays gas from the account, so the account needs SUI for up to three transactions; no sponsor can pay for the upgrade yet. It refuses an account whose alias set already holds addresses other than the passkey and the hybrid account. The upgrade is not atomic: an interrupted run can leave the passkey and the hybrid account both signing until `upgrade()` runs again.
- A passkey's public key is only returned at registration. `KeychainPasskeyAccountStore` syncs accounts through iCloud Keychain by default, like the passkeys themselves; with sync turned off, a passkey used on a new device has no account until `PasskeyAccountRecoverer` recovers its key.

## Testing

```bash
swift test
SUI_DEVNET_TESTS=1 swift test --filter SuiPasskeyIntegrationTests
```

The suite uses Swift Testing and covers:

- **Conformance**: fixtures in `Tests/SuiPasskeyTestSupport/Fixtures` are generated by `Tools/VectorGenerator` with `@mysten/sui`, and the TypeScript SDK verifies each one before it is written.
- **Differential**: P-256 arithmetic and key recovery are checked against CryptoKit on random keys, and the recovery candidates of every fixture match `PasskeyKeypair.signAndRecover` from the TypeScript SDK.
- **Security**: tampered flags, foreign relying parties, mismatched challenges and credentials, signatures from other keys, a hostile GraphQL node that stalls pagination, inflates gas or answers with foreign effects, and a sponsor that changes the commands, the sender or who pays for gas.
- **Integration**: `SuiPasskeyIntegrationTests` funds a fresh account from the devnet faucet and sends a passkey-signed transfer through GraphQL, then a sponsored transfer whose gas an Ed25519 sponsor pays. It also moves every coin of a passkey account to a hybrid account, with its own gas and with a sponsor, and sends SUI from the hybrid account signed by the passkey and the device key, then by the device and backup keys alone. It upgrades a passkey account in place and checks that the alias set holds only the hybrid account. The node then refuses the passkey alone, while the hybrid keys send from the old address, both with its own gas and with a sponsor. The hybrid and upgrade tests need Xcode 26 and macOS 26. It runs when `SUI_DEVNET_TESTS=1` is set. `make devnet` runs it and fails if any test was skipped or the hybrid or upgrade tests did not run, and the Devnet workflow runs `make devnet` every night.
- **Memory**: `LeakTracker` asserts that the authenticator and its authorization session are released once a ceremony completes.

Test doubles live in `SuiPasskeyTestSupport` and keep distinct roles: a stub returns canned ceremonies, a spy records requests, a mock verifies the exact calls an account store receives, an in-memory fake behaves like a real store, and a software authenticator signs real assertions with CryptoKit for any challenge.

## Development

```bash
make bootstrap   # install the pre-commit and commit-msg hooks
make lint        # SwiftLint in strict mode
make test        # Swift Testing suite
make coverage    # tests with a line coverage report
make vectors     # regenerate conformance vectors with @mysten/sui
```

The hooks lint staged Swift files and enforce [Conventional Commits](https://www.conventionalcommits.org). CI runs the same checks on every pull request, together with tests on the oldest and newest supported Xcode with a coverage report, tests under the thread and address sanitizers, builds for iOS, macOS and visionOS, the example app's tests on an iOS simulator, and a DocC build with warnings treated as errors. Actions are pinned to commit SHAs.

Releases are automated with release-please once CI passes on `main`: merging its release pull request tags a semantic version, publishes a GitHub release with notes generated from the commit history and deploys the documentation to GitHub Pages.

## Roadmap

- Move calls and object transfers in the transaction builder
- Sponsored gas for the upgrade to a hybrid account

## License

Apache 2.0. See [LICENSE](LICENSE).
