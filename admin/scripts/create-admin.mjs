#!/usr/bin/env node
/**
 * Generates a secure admin account for the Weekend Release Control Center.
 *
 * Outputs values to copy into admin/.env.local. Never prints the plaintext
 * password after this run — store it in a password manager and delete it from
 * your terminal history.
 *
 * Self-contained on purpose: the previous version imported
 * `./src/lib/auth/crypto.js`, which does not exist (the source is TypeScript
 * under admin/), so `npm run admin:create` crashed for every operator. The
 * scrypt/base32/TOTP formats below mirror src/lib/auth/crypto.ts exactly;
 * keep them in step.
 */
import { createHmac, randomBytes, scryptSync } from 'node:crypto';

const SCRYPT_N = 16384;
const SCRYPT_R = 8;
const SCRYPT_P = 1;
const KEY_LENGTH = 64;

function hashPassword(password) {
  const salt = randomBytes(16).toString('base64url');
  const derived = scryptSync(password, salt, KEY_LENGTH, {
    N: SCRYPT_N,
    r: SCRYPT_R,
    p: SCRYPT_P,
    maxmem: 64 * 1024 * 1024,
  });
  return `scrypt$${SCRYPT_N}$${SCRYPT_R}$${SCRYPT_P}$${salt}$${derived.toString('base64url')}`;
}

const BASE32_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

function base32Encode(buffer) {
  let bits = 0;
  let value = 0;
  let output = '';
  for (const byte of buffer) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      output += BASE32_ALPHABET[(value >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) output += BASE32_ALPHABET[(value << (5 - bits)) & 31];
  return output;
}

function base32Decode(input) {
  const clean = input.replace(/=+$/g, '').replace(/\s+/g, '').toUpperCase();
  let bits = 0;
  let value = 0;
  const bytes = [];
  for (const char of clean) {
    const index = BASE32_ALPHABET.indexOf(char);
    if (index < 0) throw new Error('Invalid base32 secret');
    value = (value << 5) | index;
    bits += 5;
    if (bits >= 8) {
      bytes.push((value >>> (bits - 8)) & 255);
      bits -= 8;
    }
  }
  return Buffer.from(bytes);
}

function generateTotpSecret(bytes = 20) {
  return base32Encode(randomBytes(bytes));
}

function generateTotp(secret, timestamp = Date.now(), digits = 6, period = 30) {
  const counter = Math.floor(timestamp / 1000 / period);
  const buffer = Buffer.alloc(8);
  buffer.writeUInt32BE(Math.floor(counter / 2 ** 32), 0);
  buffer.writeUInt32BE(counter % 2 ** 32, 4);
  const hmac = createHmac('sha1', base32Decode(secret)).update(buffer).digest();
  const offset = hmac[hmac.length - 1] & 0x0f;
  const binary =
    ((hmac[offset] & 0x7f) << 24) |
    ((hmac[offset + 1] & 0xff) << 16) |
    ((hmac[offset + 2] & 0xff) << 8) |
    (hmac[offset + 3] & 0xff);
  return String(binary % 10 ** digits).padStart(digits, '0');
}

function totpUri(secret, email, issuer = 'Weekend Admin') {
  const label = encodeURIComponent(`${issuer}:${email}`);
  const params = new URLSearchParams({
    secret,
    issuer,
    algorithm: 'SHA1',
    digits: '6',
    period: '30',
  });
  return `otpauth://totp/${label}?${params.toString()}`;
}

function main() {
  const email = (process.env.ADMIN_EMAIL || 'owner@weekend.app').toLowerCase();
  const name = process.env.ADMIN_NAME || 'Release Owner';
  const role = process.env.ADMIN_ROLE || 'owner';
  const password = process.env.ADMIN_PASSWORD || '';

  console.log('Weekend Release Control Center — admin account creation\n');
  console.log('Store the generated values in admin/.env.local.');
  console.log('Never commit .env.local. Never share the TOTP secret.\n');

  const sessionSecret =
    process.env.ADMIN_SESSION_SECRET || randomBytes(48).toString('base64url');
  const passwordHash = password ? hashPassword(password) : '';
  const totpSecret = process.env.ADMIN_TOTP_SECRET || generateTotpSecret();
  const code = generateTotp(totpSecret);

  const accountsJson = JSON.stringify(
    [
      {
        email,
        name,
        role,
        passwordHash,
        totpSecret,
      },
    ],
    null,
    2,
  );

  console.log('=== Copy these into admin/.env.local ===');
  console.log(`ADMIN_EMAIL=${email}`);
  console.log(`ADMIN_NAME=${name}`);
  console.log(`ADMIN_ROLE=${role}`);
  console.log(`ADMIN_SESSION_SECRET=${sessionSecret}`);
  console.log(`ADMIN_PASSWORD_HASH=${passwordHash}`);
  console.log(`ADMIN_TOTP_SECRET=${totpSecret}`);
  console.log(`ADMIN_ACCOUNTS_JSON=${accountsJson}`);
  console.log(`GITHUB_TOKEN=your_github_token`);
  console.log(`SUPABASE_URL= # optional, read-only monitoring only`);
  console.log(`SUPABASE_ANON_KEY= # optional, read-only monitoring only`);
  console.log(`ADMIN_ALLOW_GIT_ACTIONS=false`);
  console.log('========================================\n');

  console.log('One-time TOTP code (valid now):', code);
  console.log('TOTP URI for your authenticator app:');
  console.log(totpUri(totpSecret, email, 'Weekend Admin'));
  console.log('\nScan the QR code or enter the secret manually.');
  console.log('Then run: npm run dev');
}

main();
