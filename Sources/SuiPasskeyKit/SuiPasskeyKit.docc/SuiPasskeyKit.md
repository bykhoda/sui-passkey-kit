# ``SuiPasskeyKit``

Create seedless Sui accounts and sign transactions with passkeys.

## Overview

SuiPasskeyKit implements the Sui passkey signature scheme defined in SIP-9. A ``PasskeyRegistrar`` creates a passkey with the platform authenticator and derives the Sui address from its public key. A ``PasskeySigner`` asks the passkey to sign the intent digest of a transaction or personal message and returns a `PasskeySignature` ready to submit to Sui. A ``PasskeyTransactionSender`` goes one step further: it builds a SUI transfer, budgets its gas from a simulation, has the passkey sign it and executes it through the network's GraphQL endpoint with ``SuiGraphQLClient``, using URLSession only. With a ``SuiTransactionSponsor`` the transfer spends the account's own coins while the sponsor pays for gas.

A passkey signs with ECDSA over P-256, which a large enough quantum computer could break. A ``HybridAccount`` is a multisig of the passkey and ML-DSA-65 keys in which no key signs alone, so such a computer cannot spend from it while the ML-DSA-65 keys stay secret. A ``HybridSigner`` signs for it with enough of its keys to reach the threshold. A ``PasskeyAccountUpgrader`` hands an existing passkey account to a hybrid account through Sui address aliases, so the account keeps its address, coins and objects and only the hybrid account signs its transactions afterwards. Aliases do not cover personal messages: a passkey signature still verifies for the old address off chain. Where aliases are not an option, ``PasskeyTransactionSender/transferAllSUI(to:)`` moves the account's SUI to the hybrid address instead.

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

### Quantum-Safe Accounts

- ``HybridAccount``
- ``HybridSigner``
- ``PasskeyAccountUpgrader``
- ``PasskeyAccountUpgradeError``
- ``MLDSA65Signing``
- ``SecureEnclaveMLDSA65Signer``
- ``SoftwareMLDSA65Signer``
- ``KeychainMLDSA65KeyStore``
- ``MLDSA65KeyStoreError``

### Transactions

- ``PasskeyTransactionSender``
- ``PasskeyTransactionError``
- ``SuiTransactionSponsor``
- ``SuiGraphQLClient``
- ``SuiNetwork``
- ``SuiCoin``
- ``SuiAddressAliases``
- ``SuiTransactionEffects``
- ``SuiGraphQLError``

### Authenticators

- ``PasskeyAuthenticating``
- ``PlatformPasskeyAuthenticator``
- ``PasskeyAuthorizationError``
