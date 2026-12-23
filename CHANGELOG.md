# Changelog

## [0.5.1](https://github.com/bykhoda/sui-passkey-kit/compare/0.5.0...0.5.1) (2026-12-23)


### Documentation

* mention the account upgrade in the example app ([#26](https://github.com/bykhoda/sui-passkey-kit/issues/26)) ([81b1d14](https://github.com/bykhoda/sui-passkey-kit/commit/81b1d142551ec540d71f45fbab9347d1f56151c8))

## [0.5.0](https://github.com/bykhoda/sui-passkey-kit/compare/0.4.0...0.5.0) (2026-12-22)


### Features

* **core:** encode Move calls and shared object inputs ([#17](https://github.com/bykhoda/sui-passkey-kit/issues/17)) ([34214dc](https://github.com/bykhoda/sui-passkey-kit/commit/34214dcc8483275a2fcd20db56f826a9c0f2146b))
* **example:** upgrade the wallet to a quantum-safe account ([#23](https://github.com/bykhoda/sui-passkey-kit/issues/23)) ([649dbc6](https://github.com/bykhoda/sui-passkey-kit/commit/649dbc61cc062f6393118959a05c868c801c9d05))
* move a passkey account to a hybrid one without changing its address ([#19](https://github.com/bykhoda/sui-passkey-kit/issues/19)) ([a376e63](https://github.com/bykhoda/sui-passkey-kit/commit/a376e63d776429087acb51a713d7c02bee0f9a21))


### Bug Fixes

* **example:** ask for Face ID instead of the passcode ([#25](https://github.com/bykhoda/sui-passkey-kit/issues/25)) ([4d9e7c1](https://github.com/bykhoda/sui-passkey-kit/commit/4d9e7c185324529007a4b62b00b58721128d3316))


### Refactoring

* **example:** move the wallet to coordinators and routable screens ([#22](https://github.com/bykhoda/sui-passkey-kit/issues/22)) ([254f214](https://github.com/bykhoda/sui-passkey-kit/commit/254f21482f6448a29a2621128befcb9bbc90fdd7))


### Documentation

* rotate to a hybrid account in place with address aliases ([#21](https://github.com/bykhoda/sui-passkey-kit/issues/21)) ([cd9109f](https://github.com/bykhoda/sui-passkey-kit/commit/cd9109fbe15c5debe18912d1beb1c6f52c0c0f1b))

## [0.4.0](https://github.com/bykhoda/sui-passkey-kit/compare/0.3.0...0.4.0) (2026-12-17)


### ⚠ BREAKING CHANGES

* **core:** `PasskeyError` has four new cases: `malformedMLDSA65Signature`, `invalidMultiSigPublicKey`, `malformedMultiSigSignature` and `insufficientSignatureWeight`. A `switch` over it without a `default` case has to handle them.

### Features

* **core:** verify ML-DSA-65 signatures and hybrid multisig accounts ([#10](https://github.com/bykhoda/sui-passkey-kit/issues/10)) ([ad9f6ac](https://github.com/bykhoda/sui-passkey-kit/commit/ad9f6acd2acb64043b8b6955cecac4d3cc228d8f))
* move every SUI coin to another address, with own gas or a sponsor ([#13](https://github.com/bykhoda/sui-passkey-kit/issues/13)) ([b5abe6e](https://github.com/bykhoda/sui-passkey-kit/commit/b5abe6e36751e11fe13a65d9337310cbe9a7c073))
* send transactions from hybrid passkey and ML-DSA-65 accounts ([#12](https://github.com/bykhoda/sui-passkey-kit/issues/12)) ([c948d7d](https://github.com/bykhoda/sui-passkey-kit/commit/c948d7d6abff93c94462bc46f9220d92ab3f85e0))
* sign with ML-DSA-65 keys in software or the Secure Enclave ([#11](https://github.com/bykhoda/sui-passkey-kit/issues/11)) ([26ecc91](https://github.com/bykhoda/sui-passkey-kit/commit/26ecc914f85d30c66b00d8a4b7415a953568889e))


### Documentation

* correct the quantum section now that Sui accepts ML-DSA-65 ([#9](https://github.com/bykhoda/sui-passkey-kit/issues/9)) ([3559074](https://github.com/bykhoda/sui-passkey-kit/commit/3559074c6d4669e1652c357c057d96af5810b3f1))
* describe hybrid accounts and how to move funds to them ([#16](https://github.com/bykhoda/sui-passkey-kit/issues/16)) ([94ae953](https://github.com/bykhoda/sui-passkey-kit/commit/94ae953f50cfdc57151eaf1f966bbbb20fe6ed28))

## [0.3.0](https://github.com/bykhoda/sui-passkey-kit/compare/0.2.0...0.3.0) (2026-12-16)


### Features

* **example:** add a devnet wallet app built on the kit ([#5](https://github.com/bykhoda/sui-passkey-kit/issues/5)) ([464fce8](https://github.com/bykhoda/sui-passkey-kit/commit/464fce8f38b7cf7b183dfa8435efc2480e460241))
* let a sponsor pay gas for passkey transactions ([#8](https://github.com/bykhoda/sui-passkey-kit/issues/8)) ([a2fbbfd](https://github.com/bykhoda/sui-passkey-kit/commit/a2fbbfdd89b1a559149e9de775c7dda9f3849998))


### Documentation

* describe what quantum computers mean for passkey accounts ([#7](https://github.com/bykhoda/sui-passkey-kit/issues/7)) ([d46423c](https://github.com/bykhoda/sui-passkey-kit/commit/d46423ca655e2fa5b7c2989006e29bb3b2d97c08))

## [0.2.0](https://github.com/bykhoda/sui-passkey-kit/compare/0.1.0...0.2.0) (2026-12-12)


### Features

* recover passkey public keys from two assertions ([#2](https://github.com/bykhoda/sui-passkey-kit/issues/2)) ([5b5bf61](https://github.com/bykhoda/sui-passkey-kit/commit/5b5bf6158f57605c88add7c0776690cdd0f3a842))
* send SUI through GraphQL with a passkey signature ([#4](https://github.com/bykhoda/sui-passkey-kit/issues/4)) ([3685242](https://github.com/bykhoda/sui-passkey-kit/commit/36852428d5af623d1ebbab76efae9664f920e092))

## 0.1.0 (2026-12-12)


### Features

* **core:** parse WebAuthn ceremonies and encode SIP-9 passkey signatures ([1027c8c](https://github.com/bykhoda/sui-passkey-kit/commit/1027c8c4a65d8ce6b4acac2b1dc51dbc21e225c6))
* **core:** verify passkey signatures against an expected signer ([bb1a819](https://github.com/bykhoda/sui-passkey-kit/commit/bb1a8198d102c29a6140d2e173a09c10369cf1ef))
* **foundation:** add BLAKE2b, BCS and base64url primitives ([96cb5cc](https://github.com/bykhoda/sui-passkey-kit/commit/96cb5cccd261aff7954217910714c84fac93a1bf))
* **kit:** cancel passkey ceremonies with their task ([1c65df6](https://github.com/bykhoda/sui-passkey-kit/commit/1c65df6786abc4da0a50daf4026662c79ad60030))
* **kit:** register and sign with platform passkeys ([1a8c2e0](https://github.com/bykhoda/sui-passkey-kit/commit/1a8c2e0963035cc9812c029dd6a2d3b37bdd4a1f))
* **kit:** report the created account when saving it fails ([0f73717](https://github.com/bykhoda/sui-passkey-kit/commit/0f73717fbf2abc5fdaa569e0ab21aa3cb662a0f6))


### Bug Fixes

* **core:** enforce the WebAuthn authenticator data layout ([d2bd2c1](https://github.com/bykhoda/sui-passkey-kit/commit/d2bd2c1ad51a666b0fbc5f2cb5b6e9065f050316))
* **core:** reject ECDSA scalars outside [1, n - 1] ([bd3728b](https://github.com/bykhoda/sui-passkey-kit/commit/bd3728bb1350c747c86acb1e35a22c026da4b612))
* **foundation:** accept only canonical base64url and hex digits ([529b65d](https://github.com/bykhoda/sui-passkey-kit/commit/529b65d87bdba9dd1982cc7f77a6654a6925fbde))
* **foundation:** decode BCS strings exactly and cap sequence lengths ([231a084](https://github.com/bykhoda/sui-passkey-kit/commit/231a084622f354cf2a3f70be18120f2667557f7e))
* **foundation:** split BLAKE2b word packing for older Swift compilers ([b3671aa](https://github.com/bykhoda/sui-passkey-kit/commit/b3671aaa5b7f654bca271c36ce50f3d7936aed8c))
* **kit:** order Keychain items created at the same time by name ([c53f386](https://github.com/bykhoda/sui-passkey-kit/commit/c53f386a0a7c51d4716813aea98d2662dd93a6ea))
* **kit:** store each passkey account in its own Keychain item ([9f0bccc](https://github.com/bykhoda/sui-passkey-kit/commit/9f0bccc01bbde3fcd6ffac62b5975ed259f38598))


### Refactoring

* **foundation:** limit encoding and hashing helpers to the package ([1ae5d35](https://github.com/bykhoda/sui-passkey-kit/commit/1ae5d35ca58261fae2988801bc02a1ff903a9a3c))


### Documentation

* add DocC catalog and contributor workflow ([c56b187](https://github.com/bykhoda/sui-passkey-kit/commit/c56b187010a55c6f0acbf7d809be81510860f4a8))
* add README and changelog ([9e73b22](https://github.com/bykhoda/sui-passkey-kit/commit/9e73b22e9f2bfacc7954e060f669b9a0b9687437))
* document the public API and state the security limits ([1ef5a81](https://github.com/bykhoda/sui-passkey-kit/commit/1ef5a81d42dc09a6f948b10cabfaa9abdfa9c32d))
