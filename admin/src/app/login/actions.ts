'use server';

import { headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { findAccount } from '@/lib/auth/accounts';
import { verifyPassword, verifyTotp } from '@/lib/auth/crypto';
import { recordAudit } from '@/lib/data/audit';
import { getRateLimit, recordFailure, resetRateLimit } from '@/lib/auth/rate-limit';
import { clearSessionCookie, createSessionToken, readSession, setSessionCookie } from '@/lib/auth/session';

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
  const ip =
    requestHeaders.get('x-forwarded-for')?.split(',')[0]?.trim() ||
    requestHeaders.get('x-real-ip') ||
    'local';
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
  const passwordOk = account ? verifyPassword(parsed.data.password, account.passwordHash) : false;
  const totpOk = account ? verifyTotp(account.totpSecret, parsed.data.totp) : false;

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
