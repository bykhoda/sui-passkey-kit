# ``SuiPasskeyKit``

Create seedless Sui accounts and sign transactions with passkeys.

## Overview

SuiPasskeyKit implements the Sui passkey signature scheme defined in SIP-9. A ``PasskeyRegistrar`` creates a passkey with the platform authenticator and derives the Sui address from its public key. A ``PasskeySigner`` asks the passkey to sign the intent digest of a transaction or personal message and returns a `PasskeySignature` ready to submit to Sui.

Every ceremony is verified before its result is used: the relying party, user presence and verification, the challenge and the credential are checked, and the signature is validated against the account's public key. Accounts are stored one Keychain item per credential and sync through iCloud Keychain with the passkeys by default.

## Topics

### Accounts

- ``PasskeyRegistrar``
- ``PasskeyAccountRecoverer``
- ``PasskeyPersistenceError``
- ``PasskeyAccount``
- ``PasskeyAccountStore``
- ``KeychainPasskeyAccountStore``
- ``PasskeyAccountStoreError``
- ``KeychainError``

### Signing

- ``PasskeySigner``

### Authenticators

- ``PasskeyAuthenticating``
- ``PlatformPasskeyAuthenticator``
- ``PasskeyAuthorizationError``
