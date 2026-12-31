// Shared cryptographic helpers for the password-recovery Edge Functions.
//
// Extracted so the TOTP implementation is unit-testable (RFC 6238 vectors in
// recovery_crypto_test.ts) instead of living inline in two handlers with
// subtly different copies. Covered by the test report; change with care.

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(value),
  );
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

export function bytesToBase64(bytes: Uint8Array): string {
  let binary = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

export function base64ToBytes(value: string): Uint8Array<ArrayBuffer> {
  return Uint8Array.from(atob(value), (c) => c.charCodeAt(0)) as Uint8Array<ArrayBuffer>;
}

// ---------------------------------------------------------------------------
// AES-GCM key handling
// ---------------------------------------------------------------------------
// Encryption keys are supplied as base64 of exactly 32 random bytes
// (generate: `openssl rand -base64 32`). Earlier code passed the base64
// *string* as the raw key bytes, which only works when the string happens
// to be 16/24/32 characters long; decoding properly makes behaviour match
// what operators actually configure.

export async function importAesGcmKey(
  envValue: string | undefined,
  usages: KeyUsage[],
): Promise<CryptoKey> {
  if (!envValue) throw new Error('encryption key env var is not set');
  let raw: Uint8Array<ArrayBuffer>;
  try {
    raw = base64ToBytes(envValue.trim());
  } catch {
    throw new Error('encryption key is not valid base64');
  }
  if (![16, 24, 32].includes(raw.length)) {
    throw new Error(
      `encryption key must decode to 16, 24 or 32 bytes (got ${raw.length}); ` +
        'generate one with: openssl rand -base64 32',
    );
  }
  return crypto.subtle.importKey('raw', raw, {name: 'AES-GCM'}, false, usages);
}

export async function aesGcmEncrypt(
  key: CryptoKey,
  plaintext: string,
): Promise<{ciphertext: string; iv: string}> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ct = await crypto.subtle.encrypt(
    {name: 'AES-GCM', iv},
    key,
    new TextEncoder().encode(plaintext),
  );
  return {ciphertext: bytesToBase64(new Uint8Array(ct)), iv: bytesToBase64(iv)};
}

export async function aesGcmDecrypt(
  key: CryptoKey,
  ciphertextB64: string,
  ivB64: string,
): Promise<string> {
  const pt = await crypto.subtle.decrypt(
    {name: 'AES-GCM', iv: base64ToBytes(ivB64)},
    key,
    base64ToBytes(ciphertextB64),
  );
  return new TextDecoder().decode(pt);
}

// ---------------------------------------------------------------------------
// TOTP (RFC 6238) / HOTP (RFC 4226), Google Authenticator compatible
// ---------------------------------------------------------------------------

const BASE32_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

export function base32ToBytes(encoded: string): Uint8Array<ArrayBuffer> {
  let bits = 0;
  let bitCount = 0;
  const out: number[] = [];
  for (const ch of encoded.toUpperCase()) {
    const v = BASE32_ALPHABET.indexOf(ch);
    if (v === -1) continue; // ignore padding / whitespace / separators
    bits = (bits << 5) | v;
    bitCount += 5;
    if (bitCount >= 8) {
      bitCount -= 8;
      out.push((bits >> bitCount) & 0xff);
    }
  }
  return new Uint8Array(out) as Uint8Array<ArrayBuffer>;
}

export function randomBase32Secret(length = 32): string {
  // 256 % 32 === 0, so mapping random bytes by modulo is unbiased here.
  const bytes = crypto.getRandomValues(new Uint8Array(length));
  return Array.from(bytes, (b) => BASE32_ALPHABET[b % 32]).join('');
}

async function hotp(secretBytes: Uint8Array<ArrayBuffer>, counter: number, digits = 6): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    secretBytes,
    {name: 'HMAC', hash: 'SHA-1'},
    false,
    ['sign'],
  );
  const buf = new ArrayBuffer(8);
  const view = new DataView(buf);
  let c = counter;
  for (let i = 7; i >= 0; i--) {
    view.setUint8(i, c & 0xff);
    c = Math.floor(c / 256);
  }
  const mac = new Uint8Array(await crypto.subtle.sign('HMAC', key, buf));
  const offset = mac[mac.length - 1] & 0x0f;
  const binary =
    ((mac[offset] & 0x7f) << 24) |
    ((mac[offset + 1] & 0xff) << 16) |
    ((mac[offset + 2] & 0xff) << 8) |
    (mac[offset + 3] & 0xff);
  return (binary % 10 ** digits).toString().padStart(digits, '0');
}

export interface TotpCandidate {
  step: number;
  code: string;
}

/** Codes for the centre step and ± skewSteps around it, with their steps. */
export async function totpCandidates(
  secretB32: string,
  nowMs: number,
  skewSteps = 1,
  stepSeconds = 30,
): Promise<TotpCandidate[]> {
  const key = base32ToBytes(secretB32);
  const centre = Math.floor(nowMs / 1000 / stepSeconds);
  const out: TotpCandidate[] = [];
  for (let offset = -skewSteps; offset <= skewSteps; offset++) {
    const step = centre + offset;
    out.push({step, code: await hotp(key, step)});
  }
  return out;
}

/** Constant-time string equality (length mismatch is not secret here). */
export function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
