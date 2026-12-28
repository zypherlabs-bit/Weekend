#!/usr/bin/env node
/**
 * Generates a secure admin account for the Weekend Release Control Center.
 *
 * Outputs values to copy into admin/.env.local. Never prints the plaintext
 * password after this run — store it in a password manager and delete it from
 * your terminal history.
 */
import { createHash, randomBytes } from 'node:crypto';
import { readline } from 'node:readline/promises';
import {
  generateTotp,
  generateTotpSecret,
  hashPassword,
  totpUri,
} from './src/lib/auth/crypto.js';

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
});

async function ask(question) {
  const answer = await rl.question(question);
  rl.close();
  return answer.trim();
}

async function main() {
  const email = (process.env.ADMIN_EMAIL || 'owner@weekend.app').toLowerCase();
  const name = process.env.ADMIN_NAME || 'Release Owner';
  const role = (process.env.ADMIN_ROLE || 'owner') || 'owner';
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

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
