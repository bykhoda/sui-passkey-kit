import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { bcs, toBase58, toBase64 } from '@mysten/bcs';
import { messageWithIntent } from '@mysten/sui/cryptography';
import { PasskeyKeypair, PasskeyPublicKey, findCommonPublicKey } from '@mysten/sui/keypairs/passkey';
import { Transaction } from '@mysten/sui/transactions';
import { p256 } from '@noble/curves/nist.js';
import { blake2b } from '@noble/hashes/blake2.js';
import { sha256 } from '@noble/hashes/sha2.js';
import { bytesToHex, concatBytes, hexToBytes, utf8ToBytes } from '@noble/hashes/utils.js';

const RELYING_PARTY_ID = 'example.com';
const ORIGIN = 'https://example.com';
const CURVE_ORDER = p256.Point.Fn.ORDER;

const hex = (bytes) => bytesToHex(bytes);
const base64Url = (bytes) => toBase64(bytes).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const uint32 = (value) => new Uint8Array([(value >>> 24) & 0xff, (value >>> 16) & 0xff, (value >>> 8) & 0xff, value & 0xff]);

const cborHead = (major, length) => {
  if (length < 24) return new Uint8Array([(major << 5) | length]);
  if (length < 0x100) return new Uint8Array([(major << 5) | 24, length]);
  return new Uint8Array([(major << 5) | 25, length >> 8, length & 0xff]);
};
const cborInt = (value) => (value >= 0 ? cborHead(0, value) : cborHead(1, -1 - value));
const cborBytes = (bytes) => concatBytes(cborHead(2, bytes.length), bytes);
const cborText = (text) => concatBytes(cborHead(3, utf8ToBytes(text).length), utf8ToBytes(text));
const cborMap = (entries) => concatBytes(cborHead(5, entries.length), ...entries.flat());

const privateKey = sha256(utf8ToBytes('sui-passkey-kit/conformance-key'));
const uncompressed = p256.getPublicKey(privateKey, false);
const compressed = p256.getPublicKey(privateKey, true);
const x = uncompressed.slice(1, 33);
const y = uncompressed.slice(33, 65);
const credentialID = sha256(utf8ToBytes('sui-passkey-kit/credential')).slice(0, 16);
const relyingPartyIDHash = sha256(utf8ToBytes(RELYING_PARTY_ID));

const coseKey = cborMap([
  [cborInt(1), cborInt(2)],
  [cborInt(3), cborInt(-7)],
  [cborInt(-1), cborInt(1)],
  [cborInt(-2), cborBytes(x)],
  [cborInt(-3), cborBytes(y)],
]);
const registrationAuthenticatorData = concatBytes(
  relyingPartyIDHash,
  new Uint8Array([0x45]),
  uint32(0),
  new Uint8Array(16),
  new Uint8Array([credentialID.length >> 8, credentialID.length & 0xff]),
  credentialID,
  coseKey,
);
const attestationObject = cborMap([
  [cborText('fmt'), cborText('none')],
  [cborText('attStmt'), cborMap([])],
  [cborText('authData'), cborBytes(registrationAuthenticatorData)],
]);

const registrationChallenge = new Uint8Array(32).map((_, index) => index);
const registrationClientDataJSON = JSON.stringify({
  type: 'webauthn.create',
  challenge: base64Url(registrationChallenge),
  origin: ORIGIN,
  crossOrigin: false,
});

const assertionAuthenticatorData = concatBytes(relyingPartyIDHash, new Uint8Array([0x05]), uint32(1));

const makeAssertion = (challenge, forceHighS) => {
  const clientDataJSON = JSON.stringify({
    type: 'webauthn.get',
    challenge: base64Url(challenge),
    origin: ORIGIN,
    crossOrigin: false,
  });
  const message = concatBytes(assertionAuthenticatorData, sha256(utf8ToBytes(clientDataJSON)));
  const lowS = p256.Signature.fromBytes(p256.sign(message, privateKey), 'compact');
  const signature = forceHighS ? new p256.Signature(lowS.r, CURVE_ORDER - lowS.s) : lowS;
  return { clientDataJSON, derSignature: signature.toBytes('der'), lowSCompact: lowS.toBytes('compact') };
};

const signingCase = async (name, intentScope, payload, signerMethod, forceHighS) => {
  const intentValue = intentScope === 'PersonalMessage' ? bcs.byteVector().serialize(payload).toBytes() : payload;
  const intentMessage = messageWithIntent(intentScope, intentValue);
  const digest = blake2b(intentMessage, { dkLen: 32 });
  const assertion = makeAssertion(digest, forceHighS);

  const provider = {
    create: async () => { throw new Error('unused'); },
    get: async (challenge) => {
      if (hex(challenge) !== hex(digest)) throw new Error(`challenge mismatch in ${name}`);
      return {
        response: {
          authenticatorData: assertionAuthenticatorData,
          clientDataJSON: utf8ToBytes(assertion.clientDataJSON),
          signature: assertion.derSignature,
        },
      };
    },
  };
  const keypair = new PasskeyKeypair(compressed, provider, credentialID);
  const { signature } = await keypair[signerMethod](payload);

  const publicKey = new PasskeyPublicKey(compressed);
  const verified = intentScope === 'PersonalMessage'
    ? await publicKey.verifyPersonalMessage(payload, signature)
    : await publicKey.verifyTransaction(payload, signature);
  if (!verified) throw new Error(`TS SDK rejected ${name}`);

  const recoveryCandidates = await PasskeyKeypair.signAndRecover(provider, digest);
  if (!recoveryCandidates.some((candidate) => candidate.equals(publicKey))) {
    throw new Error(`TS SDK did not recover the signer of ${name}`);
  }

  return {
    name,
    intentScope,
    payload: hex(payload),
    intentMessage: hex(intentMessage),
    digest: hex(digest),
    authenticatorData: hex(assertionAuthenticatorData),
    clientDataJSON: assertion.clientDataJSON,
    derSignature: hex(assertion.derSignature),
    normalizedSignature: hex(assertion.lowSCompact),
    serializedSignature: signature,
    recoveryCandidates: recoveryCandidates.map((candidate) => hex(candidate.toRawBytes())).sort(),
  };
};

const transactionBytes = concatBytes(...[0, 1, 2].map((index) => sha256(utf8ToBytes(`tx-${index}`))));
const personalMessage = utf8ToBytes('Hello from SuiPasskeyKit');

const blake2bInputs = ['', 'abc', 'The quick brown fox jumps over the lazy dog'];
const longInput = new Uint8Array(1000).map((_, index) => index & 0xff);

const signing = [
  await signingCase('transactionLowS', 'TransactionData', transactionBytes, 'signTransaction', false),
  await signingCase('transactionHighS', 'TransactionData', transactionBytes, 'signTransaction', true),
  await signingCase('personalMessage', 'PersonalMessage', personalMessage, 'signPersonalMessage', true),
];

const candidateKeys = (vector) => vector.recoveryCandidates.map((candidate) => new PasskeyPublicKey(hexToBytes(candidate)));
const recoveredKey = findCommonPublicKey(candidateKeys(signing[0]), candidateKeys(signing[2]));
if (hex(recoveredKey.toRawBytes()) !== hex(compressed)) throw new Error('TS SDK recovered a different key');

const transferCase = async (name, { sender, recipient, amount, gasPrice, gasBudget, gasPayment }) => {
  const transaction = new Transaction();
  transaction.setSender(sender);
  transaction.setGasPrice(gasPrice);
  transaction.setGasBudget(gasBudget);
  transaction.setExpiration({ None: true });
  transaction.setGasPayment(gasPayment);
  const [coin] = transaction.splitCoins(transaction.gas, [amount]);
  transaction.transferObjects([coin], recipient);
  const transactionData = await transaction.build();
  const digest = await transaction.getDigest();
  return { name, sender, recipient, amount: String(amount), gasPrice, gasBudget, gasPayment, transactionData: hex(transactionData), digest };
};

const objectReference = (fill, version) => ({
  objectId: `0x${hex(new Uint8Array(32).fill(fill))}`,
  version,
  digest: toBase58(sha256(new Uint8Array([fill]))),
});

const transfers = [
  await transferCase('singleCoin', {
    sender: new PasskeyPublicKey(compressed).toSuiAddress(),
    recipient: `0x${'cd'.repeat(32)}`,
    amount: 1_000_000_000n,
    gasPrice: 1000,
    gasBudget: 2_000_000,
    gasPayment: [objectReference(0x11, '7')],
  }),
  await transferCase('manyCoinsLargeValues', {
    sender: new PasskeyPublicKey(compressed).toSuiAddress(),
    recipient: `0x${'00'.repeat(31)}02`,
    amount: 18_446_744_073_709_551_615n,
    gasPrice: 750,
    gasBudget: 50_000_000_000,
    gasPayment: [objectReference(0x01, '1'), objectReference(0x02, '9007199254740991'), objectReference(0x03, '300')],
  }),
];

const sponsoredTransferCase = async (name, { sender, sponsor, recipient, amount, coins, gasPrice, gasBudget, gasPayment }) => {
  const transaction = new Transaction();
  transaction.setSender(sender);
  transaction.setGasOwner(sponsor);
  transaction.setGasPrice(gasPrice);
  transaction.setGasBudget(gasBudget);
  transaction.setExpiration({ None: true });
  transaction.setGasPayment(gasPayment);
  const [primary, ...merged] = coins.map((reference) => transaction.objectRef(reference));
  if (merged.length > 0) transaction.mergeCoins(primary, merged);
  const [coin] = transaction.splitCoins(primary, [amount]);
  transaction.transferObjects([coin], recipient);
  const transactionKind = await transaction.build({ onlyTransactionKind: true });
  const transactionData = await transaction.build();
  const digest = await transaction.getDigest();
  return {
    name,
    sender,
    sponsor,
    recipient,
    amount: String(amount),
    coins,
    gasPrice,
    gasBudget,
    gasPayment,
    transactionKind: hex(transactionKind),
    transactionData: hex(transactionData),
    digest,
  };
};

const sponsoredTransfers = [
  await sponsoredTransferCase('singleCoin', {
    sender: new PasskeyPublicKey(compressed).toSuiAddress(),
    sponsor: `0x${'5a'.repeat(32)}`,
    recipient: `0x${'cd'.repeat(32)}`,
    amount: 1_000_000_000n,
    coins: [objectReference(0x21, '4')],
    gasPrice: 1000,
    gasBudget: 2_000_000,
    gasPayment: [objectReference(0x31, '12')],
  }),
  await sponsoredTransferCase('mergedCoins', {
    sender: new PasskeyPublicKey(compressed).toSuiAddress(),
    sponsor: `0x${'5b'.repeat(32)}`,
    recipient: `0x${'00'.repeat(31)}02`,
    amount: 18_446_744_073_709_551_615n,
    coins: [objectReference(0x22, '1'), objectReference(0x23, '9007199254740991'), objectReference(0x24, '300')],
    gasPrice: 750,
    gasBudget: 50_000_000_000,
    gasPayment: [objectReference(0x32, '5'), objectReference(0x33, '6')],
  }),
];

const vectors = {
  generator: '@mysten/sui 3.1.2',
  relyingPartyID: RELYING_PARTY_ID,
  origin: ORIGIN,
  credentialID: hex(credentialID),
  publicKey: {
    compressed: hex(compressed),
    uncompressed: hex(uncompressed),
    suiAddress: new PasskeyPublicKey(compressed).toSuiAddress(),
  },
  registration: {
    authenticatorData: hex(registrationAuthenticatorData),
    attestationObject: hex(attestationObject),
    coseKey: hex(coseKey),
    challenge: hex(registrationChallenge),
    clientDataJSON: registrationClientDataJSON,
  },
  signing,
  transfers,
  sponsoredTransfers,
  blake2b: [
    ...blake2bInputs.map((input) => ({ input: hex(utf8ToBytes(input)), outputLength: 32, digest: hex(blake2b(utf8ToBytes(input), { dkLen: 32 })) })),
    { input: hex(longInput), outputLength: 32, digest: hex(blake2b(longInput, { dkLen: 32 })) },
    { input: hex(utf8ToBytes('abc')), outputLength: 64, digest: hex(blake2b(utf8ToBytes('abc'))) },
  ],
  uleb128: [0, 1, 127, 128, 255, 300, 16384, 2097151].map((value) => ({ value, encoded: hex(bcs.uleb128().serialize(value).toBytes()) })),
};

const output = process.argv[2] ?? 'ConformanceVectors.json';
mkdirSync(dirname(output), { recursive: true });
writeFileSync(output, `${JSON.stringify(vectors, null, 2)}\n`);
console.log(`wrote ${output}`);
