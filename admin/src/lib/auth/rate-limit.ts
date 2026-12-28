import 'server-only';

interface Bucket {
  failures: number;
  firstAt: number;
  lockedUntil: number;
}

const buckets = new Map<string, Bucket>();
const WINDOW_MS = 15 * 60 * 1000;
const MAX_FAILURES = 5;
const LOCK_MS = 15 * 60 * 1000;

function keyFor(identifier: string) {
  return identifier.trim().toLowerCase();
}

export function getRateLimit(identifier: string): { allowed: boolean; retryAfterSeconds: number } {
  const key = keyFor(identifier);
  const bucket = buckets.get(key);
  if (!bucket) return { allowed: true, retryAfterSeconds: 0 };
  const now = Date.now();
  if (bucket.lockedUntil > now) {
    return { allowed: false, retryAfterSeconds: Math.ceil((bucket.lockedUntil - now) / 1000) };
  }
  if (now - bucket.firstAt > WINDOW_MS) {
    buckets.delete(key);
    return { allowed: true, retryAfterSeconds: 0 };
  }
  return { allowed: bucket.failures < MAX_FAILURES, retryAfterSeconds: 0 };
}

export function recordFailure(identifier: string) {
  const key = keyFor(identifier);
  const now = Date.now();
  const bucket = buckets.get(key) ?? { failures: 0, firstAt: now, lockedUntil: 0 };
  if (now - bucket.firstAt > WINDOW_MS) {
    bucket.failures = 0;
    bucket.firstAt = now;
    bucket.lockedUntil = 0;
  }
  bucket.failures += 1;
  if (bucket.failures >= MAX_FAILURES) bucket.lockedUntil = now + LOCK_MS;
  buckets.set(key, bucket);
}

export function resetRateLimit(identifier: string) {
  buckets.delete(keyFor(identifier));
}

export function rateLimitDescription() {
  return `${MAX_FAILURES} failed attempts per 15 minutes, then a 15-minute lockout.`;
}

/**
 * Consumed-TOTP-step registry (replay protection). A code is accepted only
 * the first time its step is presented for that account; presenting the
 * same code again inside the ±1 window is rejected. In-memory per process:
 * a restart forgets consumed steps (bounded by the 90-second acceptance
 * window), which is documented in docs/SECURITY_RISK_REGISTER.md (A5-R).
 */
const consumedTotpSteps = new Map<string, number>();

export function consumeTotpStep(email: string, step: number): boolean {
  const key = email.trim().toLowerCase();
  const last = consumedTotpSteps.get(key);
  if (last !== undefined && step <= last) return false;
  consumedTotpSteps.set(key, step);
  return true;
}
