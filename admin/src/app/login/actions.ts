'use server';

import { headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { findAccount } from '@/lib/auth/accounts';
import { matchTotpStep, verifyPassword, verifyTotp } from '@/lib/auth/crypto';
import { recordAudit } from '@/lib/data/audit';
import { consumeTotpStep, getRateLimit, recordFailure, resetRateLimit } from '@/lib/auth/rate-limit';
import { trustedClientIp } from '@/lib/request-security';
import { clearSessionCookie, createSessionToken, readSession, revokeSessionToken, setSessionCookie } from '@/lib/auth/session';

// Dummy credentials burned for unknown accounts so response timing does
// not reveal whether an email is registered (A5).
const DUMMY_PASSWORD_HASH =
  'scrypt$16384$8$1$c2FsdHNhbHRzYWx0c2FsdA$AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const DUMMY_TOTP_SECRET = 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP';

export interface LoginState {
  error: string | null;
  lockedSeconds: number;
}

const loginSchema = z.object({
  email: z.string().email().max(200),
  password: z.string().min(1).max(500),
  totp: z.string().min(6).max(8),
  next: z.string().optional(),
});

function safeNext(value: string | undefined): string {
  if (!value || !value.startsWith('/') || value.startsWith('//')) return '/';
  return value;
}

export async function loginAction(_prev: LoginState, formData: FormData): Promise<LoginState> {
  const parsed = loginSchema.safeParse({
    email: formData.get('email'),
    password: formData.get('password'),
    totp: formData.get('totp'),
    next: formData.get('next') ?? undefined,
  });
  if (!parsed.success) {
    return { error: 'Enter a valid email, password and 6-digit authenticator code.', lockedSeconds: 0 };
  }
  const requestHeaders = await headers();
  const ip = trustedClientIp(requestHeaders);
  const limitKey = `${parsed.data.email.toLowerCase()}|${ip}`;
  const limit = getRateLimit(limitKey);
  if (!limit.allowed) {
    await recordAudit({
      actor: parsed.data.email,
      role: 'viewer',
      action: 'auth.login.rate_limited',
      target: 'admin session',
      outcome: 'denied',
      detail: `Locked for another ${limit.retryAfterSeconds}s.`,
    });
    return {
      error: `Too many failed attempts. Try again in ${Math.ceil(limit.retryAfterSeconds / 60)} minute(s).`,
      lockedSeconds: limit.retryAfterSeconds,
    };
  }

  const account = findAccount(parsed.data.email);
  let passwordOk: boolean;
  let totpOk: boolean;
  if (account) {
    passwordOk = verifyPassword(parsed.data.password, account.passwordHash);
    // Replay protection: a matched code's step is consumed on use, so the
    // same code cannot mint a second session inside its validity window.
    const step = matchTotpStep(account.totpSecret, parsed.data.totp);
    totpOk = step !== null && consumeTotpStep(account.email, step);
  } else {
    // Timing equalization for unknown accounts.
    verifyPassword(parsed.data.password, DUMMY_PASSWORD_HASH);
    verifyTotp(DUMMY_TOTP_SECRET, parsed.data.totp);
    passwordOk = false;
    totpOk = false;
  }

  if (!account || !passwordOk || !totpOk) {
    recordFailure(limitKey);
    await recordAudit({
      actor: parsed.data.email,
      role: 'viewer',
      action: 'auth.login.failed',
      target: 'admin session',
      outcome: 'failure',
      detail: !account
        ? 'Unknown account.'
        : !passwordOk
          ? 'Password verification failed.'
          : 'TOTP verification failed.',
    });
    return { error: 'Invalid email, password, or authenticator code.', lockedSeconds: 0 };
  }

  resetRateLimit(limitKey);
  const token = await createSessionToken(account);
  await setSessionCookie(token);
  await recordAudit({
    actor: account.email,
    role: account.role,
    action: 'auth.login.succeeded',
    target: 'admin session',
    outcome: 'success',
    detail: 'Password + TOTP verified; HttpOnly session issued for 8 hours.',
  });
  redirect(safeNext(parsed.data.next));
}

export async function logoutAction(): Promise<void> {
  const session = await readSession();
  if (session) revokeSessionToken(session);
  await clearSessionCookie();
  if (session) {
    await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'auth.logout',
      target: 'admin session',
      outcome: 'success',
      detail: 'Session cookie cleared.',
    });
  }
  redirect('/login');
}
