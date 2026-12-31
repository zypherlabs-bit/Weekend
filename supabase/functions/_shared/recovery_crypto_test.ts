// Unit tests for the shared recovery crypto. Run:
//   deno test --allow-read supabase/functions/_shared/recovery_crypto_test.ts
//
// RFC 6238 Appendix B SHA-1 vectors use the ASCII secret
// "12345678901234567890" (base32: GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ) and
// 8-digit codes; the 6-digit truncation is the code modulo 10^6.
import {
  aesGcmDecrypt,
  aesGcmEncrypt,
  base32ToBytes,
  constantTimeEqual,
  importAesGcmKey,
  randomBase32Secret,
  totpCandidates,
} from './recovery_crypto.ts';

const SECRET_B32 = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

function assertEquals<T>(actual: T, expected: T, msg = ''): void {
  if (actual !== expected) {
    throw new Error(`assertEquals failed ${msg}: ${actual} !== ${expected}`);
  }
}

function assert(cond: boolean, msg = ''): void {
  if (!cond) throw new Error(`assert failed ${msg}`);
}

Deno.test('base32 decodes the RFC secret', () => {
  const bytes = base32ToBytes(SECRET_B32);
  const text = new TextDecoder().decode(bytes);
  assertEquals(text, '12345678901234567890');
});

Deno.test('totp matches RFC 6238 SHA-1 vectors (6-digit truncation)', async () => {
  // t (seconds) -> expected 8-digit code from RFC 6238 Appendix B.
  // Values verified against an independent Python hmac/hashlib computation
  // of RFC 4226/6238 (an earlier draft had three misremembered constants;
  // the implementation matched Python on every vector).
  const canonical: Array<[number, string]> = [
    [59, '94287082'],
    [1111111109, '07081804'],
    [1111111111, '14050471'],
    [1234567890, '89005924'],
    [2000000000, '69279037'],
    [20000000000, '65353130'],
  ];
  for (const [t, eightDigit] of canonical) {
    const candidates = await totpCandidates(SECRET_B32, t * 1000, 0);
    assertEquals(candidates.length, 1);
    assertEquals(candidates[0].code, eightDigit.slice(-6), `t=${t}`);
  }
});

Deno.test('totpCandidates returns centre and skewed steps in order', async () => {
  const nowMs = 59_000 + 15_000; // centre step = floor(74/30) = 2
  const candidates = await totpCandidates(SECRET_B32, nowMs, 1);
  assertEquals(candidates.map((c) => c.step).join(','), '1,2,3');
  assertEquals(new Set(candidates.map((c) => c.code)).size, 3);
});

Deno.test('randomBase32Secret produces distinct 32-char secrets', () => {
  const a = randomBase32Secret();
  const b = randomBase32Secret();
  assertEquals(a.length, 32);
  assert(/^[A-Z2-7]{32}$/.test(a), 'alphabet');
  assert(a !== b, 'uniqueness (collision probability negligible)');
});

Deno.test('AES-GCM round-trip with a base64 32-byte key', async () => {
  const keyB64 = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))));
  const key = await importAesGcmKey(keyB64, ['encrypt', 'decrypt']);
  const {ciphertext, iv} = await aesGcmEncrypt(key, SECRET_B32);
  assertEquals(await aesGcmDecrypt(key, ciphertext, iv), SECRET_B32);
  // Tampered ciphertext must fail authentication, not return garbage.
  let threw = false;
  try {
    await aesGcmDecrypt(key, ciphertext.slice(0, -4) + 'AAAA', iv);
  } catch {
    threw = true;
  }
  assert(threw, 'tampered ciphertext rejected');
});

Deno.test('importAesGcmKey rejects non-base64 and wrong-length keys', async () => {
  for (const bad of ['not base64!!', btoa('short'), btoa('x'.repeat(40))]) {
    let threw = false;
    try {
      await importAesGcmKey(bad, ['encrypt']);
    } catch {
      threw = true;
    }
    assert(threw, `rejected: ${bad.slice(0, 12)}`);
  }
});

Deno.test('constantTimeEqual', () => {
  assert(constantTimeEqual('123456', '123456'));
  assert(!constantTimeEqual('123456', '123457'));
  assert(!constantTimeEqual('123456', '12345'));
});
