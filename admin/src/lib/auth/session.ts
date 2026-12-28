import 'server-only';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SignJWT, jwtVerify } from 'jose';
import { getAdminEnv } from '@/lib/env';
import { findAccount } from '@/lib/auth/accounts';
import { ROLE_RANK, type Role, type SessionPayload } from '@/lib/types';

/**
 * Revoked token ids (logout). In-memory per process: a stolen token copied
 * before logout stops working on this instance immediately; other
 * instances converge on restart/expiry (8h max TTL). Entries are kept
 * until their own expiry.
 */
const revokedJti = new Map<string, number>();

export function revokeSessionToken(payload: SessionPayload): void {
  if (payload.jti) revokedJti.set(payload.jti, payload.exp);
}

const SESSION_TTL_SECONDS = 8 * 60 * 60;

export function sessionCookieName() {
  return getAdminEnv().isProduction
    ? '__Host-weekend_admin_session'
    : 'weekend_admin_session';
}

function sessionKey(): Uint8Array {
  const secret = getAdminEnv().sessionSecret;
  if (!secret || secret.length < 32) {
    throw new Error(
      'ADMIN_SESSION_SECRET is missing or shorter than 32 characters. Generate one with: openssl rand -base64 48',
    );
  }
  return new TextEncoder().encode(secret);
}

export async function createSessionToken(account: {
  email: string;
  name: string;
  role: Role;
}): Promise<string> {
  return new SignJWT({
    email: account.email,
    name: account.name,
    role: account.role,
    amr: ['pwd', 'totp'],
  })
    .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
    .setSubject(account.email)
    .setJti(crypto.randomUUID())
    .setIssuedAt()
    .setExpirationTime(`${SESSION_TTL_SECONDS}s`)
    .sign(sessionKey());
}

export async function setSessionCookie(token: string) {
  const store = await cookies();
  store.set(sessionCookieName(), token, {
    httpOnly: true,
    secure: getAdminEnv().isProduction,
    sameSite: 'strict',
    path: '/',
    maxAge: SESSION_TTL_SECONDS,
  });
}

export async function clearSessionCookie() {
  const store = await cookies();
  store.set(sessionCookieName(), '', {
    httpOnly: true,
    secure: getAdminEnv().isProduction,
    sameSite: 'strict',
    path: '/',
    maxAge: 0,
  });
}

export async function readSession(): Promise<SessionPayload | null> {
  try {
    const store = await cookies();
    const token = store.get(sessionCookieName())?.value;
    if (!token) return null;
    const result = await jwtVerify(token, sessionKey(), { algorithms: ['HS256'] });
    const payload = result.payload as unknown as SessionPayload;
    if (!payload?.email || !payload?.role || !payload?.sub) return null;
    if (!payload.amr?.includes('totp')) return null;
    if (payload.jti && revokedJti.has(payload.jti)) return null;
    // Revalidate against the CURRENT account roster: the role baked into
    // the JWT at login is stale by up to 8h if the account is demoted or
    // removed. The account's live role wins; a missing account ends the
    // session immediately.
    const account = findAccount(payload.email);
    if (!account) return null;
    return { ...payload, role: account.role, name: account.name };
  } catch {
    return null;
  }
}

export async function requireSession(nextPath?: string): Promise<SessionPayload> {
  const session = await readSession();
  if (!session) {
    const next = nextPath ? `?next=${encodeURIComponent(nextPath)}` : '';
    redirect(`/login${next}`);
  }
  return session;
}

export function hasRole(session: SessionPayload | null, required: Role): boolean {
  if (!session) return false;
  return ROLE_RANK[session.role] >= ROLE_RANK[required];
}

export class AuthorizationError extends Error {
  code: 'UNAUTHENTICATED' | 'FORBIDDEN';
  required: Role;
  constructor(required: Role, code: 'UNAUTHENTICATED' | 'FORBIDDEN' = 'FORBIDDEN') {
    super(code === 'UNAUTHENTICATED' ? 'Authentication required' : 'Insufficient role');
    this.name = 'AuthorizationError';
    this.code = code;
    this.required = required;
  }
}

export async function requireRole(required: Role): Promise<SessionPayload> {
  const session = await readSession();
  if (!session) throw new AuthorizationError(required, 'UNAUTHENTICATED');
  if (!hasRole(session, required)) throw new AuthorizationError(required, 'FORBIDDEN');
  return session;
}

export function sessionRemainingSeconds(session: SessionPayload): number {
  return Math.max(0, session.exp - Math.floor(Date.now() / 1000));
}
