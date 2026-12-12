# SuiPasskeyKit

[![CI](https://github.com/bykhoda/sui-passkey-kit/actions/workflows/ci.yml/badge.svg)](https://github.com/bykhoda/sui-passkey-kit/actions/workflows/ci.yml)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://swift.org)
[![Platforms](https://img.shields.io/badge/platforms-iOS%2016%20%7C%20macOS%2013%20%7C%20visionOS%201-blue)](#requirements)
[![SwiftPM](https://img.shields.io/badge/SwiftPM-compatible-brightgreen)](https://swift.org/package-manager)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)
[![Documentation](https://img.shields.io/badge/docs-DocC-orange)](https://bykhoda.github.io/sui-passkey-kit/documentation/suipasskeykit)

Seedless Sui accounts on Apple platforms. SuiPasskeyKit implements the Sui passkey signature scheme ([SIP-9](https://github.com/sui-foundation/sips/blob/main/sips/sip-9.md)) natively in Swift: users create an account and approve transactions with Face ID or Touch ID, while the private key stays in the system passkey store and is never exposed to the app.

- **Zero dependencies.** CryptoKit, AuthenticationServices and Security only. BLAKE2b, BCS and CBOR are implemented in the package.
- **Byte-for-byte compatible.** Every signature is checked against vectors produced by the official `@mysten/sui` TypeScript SDK.
- **Verified before use.** Registration and assertion ceremonies are validated and signatures are verified locally before they are returned.
- **Swift 6 strict concurrency.** Sendable value types, actors and `async`/`await` throughout.

## Requirements

- iOS 16, macOS 13 or visionOS 1
- Swift 6 / Xcode 16
- An associated domain that serves `webcredentials` for your app

## Installation

```swift
dependencies: [
    .package(url: "https://github.com/bykhoda/sui-passkey-kit.git", from: "0.1.0")
]
```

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

### Sign a transaction

```swift
let signer = PasskeySigner(account: account, authenticator: authenticator)
let signature = try await signer.signTransaction(transactionBytes)

// Submit `signature.base64EncodedString()` with the transaction bytes,
// e.g. via `sui_executeTransactionBlock` or the GraphQL `executeTransaction` mutation.
```

Personal messages work the same way with `signPersonalMessage(_:)`, and `sign(_:)` accepts any `IntentMessage`.

### Verify a signature

A serialized signature carries its own public key, so always verify it against the address you expect:

```swift
let signature = try PasskeySignature(serializedRepresentation: bytes)
try signature.verify(.personalMessage(message), signer: expectedAddress)
```

`verify(_:signer:)` applies the same checks as a Sui validator and throws a `PasskeyError` that explains a rejection; `isValid(for:signer:)` returns a `Bool`.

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
| `SuiFoundation` | BLAKE2b, BCS and base64url primitives |
| `SuiPasskeyCore` | WebAuthn parsing, intent messages, SIP-9 encoding and ceremony verification. Pure and platform-independent. |
| `SuiPasskeyKit` | `PlatformPasskeyAuthenticator`, `PasskeyRegistrar`, `PasskeySigner` and the Keychain account store |

Every dependency is injected through a protocol (`PasskeyAuthenticating`, `PasskeyAccountStore`), so the signing flow can run against a hardware key, a remote authenticator or a test double without changes.

## Security model

For every ceremony SuiPasskeyKit checks that:

- the relying party ID hash matches the configured domain;
- the authenticator reports both user presence and user verification;
- the client data type matches the ceremony and its challenge equals the issued challenge or the intent digest;
- the assertion comes from the account's credential;
- the ECDSA signature verifies against the account's public key, normalized to low-S as Sui requires.

Attestation statements are not verified: platform passkeys use the `none` format, and a self-custodial wallet trusts the device that created the key.

## Testing

```bash
swift test
```

The suite uses Swift Testing and covers:

- **Conformance**: fixtures in `Tests/SuiPasskeyTestSupport/Fixtures` are generated by `Tools/VectorGenerator` with `@mysten/sui`, and the TypeScript SDK verifies each one before it is written.
- **Security**: tampered flags, foreign relying parties, mismatched challenges and credentials, and signatures from other keys.
- **Memory**: `LeakTracker` asserts that the authenticator and its authorization session are released once a ceremony completes.

Test doubles live in `SuiPasskeyTestSupport` and keep distinct roles: a stub returns canned ceremonies, a spy records requests, a mock verifies the exact calls an account store receives, and an in-memory fake behaves like a real store.

## Development

```bash
make bootstrap   # install the pre-commit and commit-msg hooks
make lint        # SwiftLint in strict mode
make test        # Swift Testing suite
make vectors     # regenerate conformance vectors with @mysten/sui
```

The hooks lint staged Swift files and enforce [Conventional Commits](https://www.conventionalcommits.org). CI runs the same checks on every pull request, together with tests under the thread and address sanitizers, builds for iOS and macOS, and a DocC build with warnings treated as errors.

Releases are automated with release-please: merging its release pull request tags a semantic version, publishes a GitHub release with notes generated from the commit history and deploys the documentation to GitHub Pages.

## Roadmap

- Public key recovery from two assertions, for passkeys synced to a new device
- Passkey multisig with a Secure Enclave secp256r1 key
- Adapter for [SuiKit](https://github.com/opendive/SuiKit)

## License

Apache 2.0. See [LICENSE](LICENSE).
