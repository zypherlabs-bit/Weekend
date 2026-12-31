import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient, type SupabaseClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {
  aesGcmDecrypt,
  base64ToBytes,
  constantTimeEqual,
  importAesGcmKey,
  sha256Hex,
  totpCandidates,
} from '../_shared/recovery_crypto.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const RESET_TTL_SECONDS = 10 * 60;
const CHALLENGE_TTL_MS = 10 * 60 * 1000;
const VERIFY_IP_MAX_HITS = 30;
const VERIFY_IP_WINDOW_SECONDS = 15 * 60;

function generateResetToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

function clientIp(req: Request): string {
  return (
    req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() ??
    req.headers.get('x-real-ip')?.trim() ??
    'unknown'
  );
}

const cors = {...corsHeaders, 'Content-Type': 'application/json'};

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {status, headers: cors});
}

type Supabase = SupabaseClient;

async function audit(
  supabase: Supabase,
  userId: string | null,
  event: string,
  method: string | null,
  reason: string | null,
): Promise<void> {
  try {
    await supabase.rpc('password_recovery_audit_event', {
      p_user_id: userId ?? null,
      p_event: event,
      p_method: method ?? null,
      p_reason: reason ?? null,
    });
  } catch (e) {
    console.warn(
      'Recovery audit event was not recorded:',
      e instanceof Error ? e.message : String(e),
    );
  }
}

/**
 * Record one failed verification attempt atomically (migration 050) and
 * return the generic failure response. Every post-challenge failure path
 * goes through here so the max-attempts lockout actually engages; the
 * previous implementation incremented the counter in each branch but only
 * locked in a fall-through that early returns made unreachable.
 */
async function fail(
  supabase: Supabase,
  challengeId: string,
  userId: string | null,
  method: string,
  maxAttempts: number,
  reason: string,
  userMessage: string,
): Promise<Response> {
  let attempts = -1;
  try {
    const {data} = await supabase.rpc('record_password_recovery_failure', {
      p_challenge_id: challengeId,
    });
    attempts = typeof data === 'number' ? data : -1;
  } catch {
    // Fall through with attempts=-1; the generic message is still returned.
  }
  await audit(supabase, userId, 'verification_failed', method, reason);
  if (attempts >= maxAttempts) {
    await audit(supabase, userId, 'challenge_locked', method, 'max_attempts');
    return json(
      {error: 'Too many failed attempts. This recovery request is locked; please start again.'},
      403,
    );
  }
  return json({error: userMessage}, 400);
}

/** Decode a JWT payload. Only call after the token was verified (getUser). */
function decodeJwtClaims(token: string): Record<string, unknown> | null {
  try {
    const payload = token.split('.')[1];
    if (!payload) return null;
    const normalized = payload.replace(/-/g, '+').replace(/_/g, '/');
    const padded = normalized.padEnd(
      normalized.length + ((4 - (normalized.length % 4)) % 4),
      '=',
    );
    return JSON.parse(new TextDecoder().decode(base64ToBytes(padded))) as Record<
      string,
      unknown
    >;
  } catch {
    return null;
  }
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', {headers: corsHeaders});
  if (req.method !== 'POST') return json({error: 'Method not allowed'}, 405);

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  let challengeId = '';
  let method = '';
  let evidence: Record<string, unknown> | null = null;
  try {
    const body = await req.json();
    challengeId = typeof body.challenge_id === 'string' ? body.challenge_id : '';
    method = typeof body.method === 'string' ? body.method : '';
    evidence = body.evidence && typeof body.evidence === 'object' ? body.evidence : null;
  } catch {
    return json({error: 'Invalid request body'}, 400);
  }

  if (!challengeId || !['passkey', 'trusted_device', 'totp'].includes(method) || !evidence) {
    return json({error: 'Invalid verification request'}, 400);
  }

  // Atomic IP-level rate limit (fails closed) to throttle probing/flooding.
  const ipHash = await sha256Hex(clientIp(req));
  const rateKey = await sha256Hex(`verify|${ipHash}`);
  const {data: rateAllowed, error: rateError} = await supabase.rpc('recovery_rate_limit_hit', {
    p_key_hash: rateKey,
    p_max_hits: VERIFY_IP_MAX_HITS,
    p_window_seconds: VERIFY_IP_WINDOW_SECONDS,
  });
  if (rateError || typeof rateAllowed !== 'boolean') {
    console.error('Verify rate-limit check failed:', rateError?.message);
    return json({error: 'Recovery is temporarily unavailable. Please try again later.'}, 503);
  }
  if (!rateAllowed) {
    await audit(supabase, null, 'rate_limited', method, 'recovery_verify');
    return json({error: 'Too many attempts. Please try again later.', reason: 'rate_limited'}, 429);
  }

  const {data: challenge, error: challengeError} = await supabase
    .from('password_recovery_challenges')
    .select('id, user_id, method, status, attempt_count, max_attempts, locked_until, expires_at, created_at')
    .eq('id', challengeId)
    .maybeSingle();

  if (challengeError || !challenge) {
    await audit(supabase, null, 'verification_failed', method, 'no_challenge');
    return json({error: 'Invalid or expired recovery challenge.'}, 400);
  }

  const ch = challenge as Record<string, unknown>;
  const userId = ch.user_id as string;
  const maxAttempts = (ch.max_attempts as number) || 5;

  if ((ch.status as string) !== 'pending') {
    await audit(supabase, userId, 'verification_failed', method, `challenge_${ch.status}`);
    return json({error: 'Invalid or expired recovery challenge.'}, 400);
  }

  const lockedUntil = ch.locked_until ? new Date(ch.locked_until as string) : null;
  if (lockedUntil && new Date() < lockedUntil) {
    await audit(supabase, userId, 'challenge_locked', method, 'rate_limited');
    return json({error: 'Recovery attempts are locked for this challenge. Please start again.'}, 403);
  }

  if (new Date(ch.expires_at as string) < new Date()) {
    await supabase.from('password_recovery_challenges')
      .update({status: 'expired'})
      .eq('id', challengeId)
      .eq('status', 'pending');
    await audit(supabase, userId, 'challenge_expired', method, null);
    return json({error: 'Recovery challenge has expired. Please start again.'}, 400);
  }

  // The verification method must be the one the challenge was issued for;
  // otherwise a challenge minted for one factor could be satisfied with
  // evidence for another.
  if (ch.method !== method) {
    return fail(supabase, challengeId, userId, method, maxAttempts, 'method_mismatch', 'Invalid or expired recovery challenge.');
  }

  const createdAtMs = new Date(ch.created_at as string).getTime();
  let verified = false;
  let evidenceUsedHash: string | null = null;

  if (method === 'passkey') {
    const accessToken = typeof evidence.access_token === 'string' ? evidence.access_token : '';
    if (!accessToken) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'no_session', 'Passkey verification failed. Please try again.');
    }
    // getUser cryptographically verifies the token and resolves the user.
    const userClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      {global: {headers: {Authorization: `Bearer ${accessToken}`}}},
    );
    const {data: {user}, error: userError} = await userClient.auth.getUser();
    if (userError || !user || user.id !== userId || user.is_anonymous === true) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'session_mismatch', 'Passkey verification failed. Please try again.');
    }
    // The session must have been minted by a passkey ceremony AFTER this
    // challenge was created. Inspecting the (already verified) token claims:
    //   iat - issued-at; a token from an earlier sign-in must not be
    //         replayable against a later recovery challenge.
    //   amr - GoTrue records {method: "passkey"} for passkey sessions.
    // A plain password session therefore cannot satisfy passkey recovery,
    // even for the right account.
    const claims = decodeJwtClaims(accessToken);
    const iat = typeof claims?.iat === 'number' ? claims.iat : null;
    const amr = Array.isArray(claims?.amr) ? claims.amr : [];
    const passkeyAmr = amr.some((entry) => {
      const m = (entry as {method?: unknown})?.method;
      return m === 'passkey' || m === 'webauthn';
    });
    const nowSec = Math.floor(Date.now() / 1000);
    const freshAfterChallenge = iat !== null &&
      iat >= Math.floor(createdAtMs / 1000) - 60 &&
      iat <= nowSec + 60;
    if (!passkeyAmr || !freshAfterChallenge) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'insufficient_aal', 'Passkey could not be verified. Please try again.');
    }
    // Bind this passkey session/token to a single challenge (cross-challenge
    // replay prevention inside the 60s freshness window).
    const sessionClaim = typeof claims?.session_id === 'string' && claims.session_id.length > 0
      ? claims.session_id
      : accessToken;
    evidenceUsedHash = await sha256Hex(`passkey:${userId}:${sessionClaim}`);
    const {data: priorUse} = await supabase
      .from('password_recovery_challenges')
      .select('id')
      .eq('evidence_used_hash', evidenceUsedHash)
      .limit(1)
      .maybeSingle();
    if (priorUse) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'replayed_token', 'Passkey verification failed. Please try again.');
    }
    verified = true;
  } else if (method === 'totp') {
    const code = typeof evidence.code === 'string' ? evidence.code.trim() : '';
    if (!/^\d{6}$/.test(code)) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'bad_code_format', 'Invalid code.');
    }
    const {data: factors} = await supabase
      .from('authenticator_factors')
      .select('id, secret_ciphertext, secret_iv, last_used_totp_step')
      .eq('user_id', userId)
      .eq('is_active', true)
      .is('replaced_by', null)
      .order('created_at', {ascending: false})
      .limit(1)
      .maybeSingle();
    const factor = factors as {
      id?: string;
      secret_ciphertext?: string;
      secret_iv?: string;
      last_used_totp_step?: number | null;
    } | null;
    if (!factor?.secret_ciphertext || !factor.secret_iv || !factor.id) {
      // Neutral user-facing message prevents enumerating whether an account
      // exists or has an authenticator factor enrolled.
      return fail(supabase, challengeId, userId, method, maxAttempts, 'no_factor', 'Invalid or expired code.');
    }
    let encKey: CryptoKey;
    try {
      encKey = await importAesGcmKey(Deno.env.get('TOTP_ENCRYPTION_KEY'), ['decrypt']);
    } catch (e) {
      console.error('TOTP_ENCRYPTION_KEY invalid:', e instanceof Error ? e.message : e);
      return json({error: 'Recovery is temporarily unavailable.'}, 503);
    }
    let secretB32: string;
    try {
      secretB32 = await aesGcmDecrypt(encKey, factor.secret_ciphertext, factor.secret_iv);
    } catch {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'secret_unreadable', 'Invalid code.');
    }
    const candidates = await totpCandidates(secretB32, Date.now(), 1);
    const matched = candidates.find((c) => constantTimeEqual(c.code, code));
    if (!matched) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'bad_code', 'Invalid or expired code.');
    }
    // Replay protection: only a strictly newer step than any previously
    // consumed step is accepted, so the same code cannot be replayed in a
    // second challenge inside its ±1-step validity window. The conditional
    // UPDATE makes the consumption atomic under concurrency.
    const lastStep = factor.last_used_totp_step ?? -1;
    if (matched.step <= lastStep) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'replayed_code', 'Invalid or expired code.');
    }
    const {data: consumed, error: consumeError} = await supabase
      .from('authenticator_factors')
      .update({last_used_totp_step: matched.step, last_verified_at: new Date().toISOString()})
      .eq('id', factor.id)
      .or(`last_used_totp_step.is.null,last_used_totp_step.lt.${matched.step}`)
      .select('id');
    if (consumeError || !consumed || consumed.length === 0) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'replayed_code', 'Invalid or expired code.');
    }
    verified = true;
  } else if (method === 'trusted_device') {
    const deviceId = typeof evidence.device_id === 'string' ? evidence.device_id : '';
    const signature = typeof evidence.signature === 'string' ? evidence.signature : '';
    const timestamp = typeof evidence.timestamp === 'string' ? evidence.timestamp : '';
    if (!deviceId || !signature || !timestamp) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'missing_fields', 'Device approval could not be verified.');
    }
    // Approval must have happened after this challenge was issued (small
    // clock tolerance) and within the challenge lifetime. A future-dated
    // approval is rejected rather than treated as "not stale".
    const reqTime = Date.parse(timestamp);
    const nowMs = Date.now();
    if (
      isNaN(reqTime) ||
      reqTime < createdAtMs - 60_000 ||
      reqTime > nowMs + 60_000 ||
      nowMs - reqTime > CHALLENGE_TTL_MS
    ) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'stale_request', 'Approval request has expired. Please start again.');
    }
    const {data: device} = await supabase
      .from('trusted_devices')
      .select('id, key_ciphertext, key_iv, is_active, revoked_at, expires_at')
      .eq('id', deviceId)
      .eq('user_id', userId)
      .eq('is_active', true)
      .is('revoked_at', null)
      .maybeSingle();
    const dev = device as {key_ciphertext?: string; key_iv?: string; expires_at?: string} | null;
    if (!dev?.key_ciphertext || !dev.key_iv) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'unknown_device', 'Device approval could not be verified.');
    }
    if (new Date(dev.expires_at ?? '') < new Date()) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'device_expired', 'This trusted device has expired. Please re-register it.');
    }
    let encKey: CryptoKey;
    try {
      encKey = await importAesGcmKey(Deno.env.get('TRUSTED_DEVICE_ENCRYPTION_KEY'), ['decrypt']);
    } catch (e) {
      console.error('TRUSTED_DEVICE_ENCRYPTION_KEY invalid:', e instanceof Error ? e.message : e);
      return json({error: 'Recovery is temporarily unavailable.'}, 503);
    }
    let ok = false;
    try {
      const deviceKeyB64 = await aesGcmDecrypt(encKey, dev.key_ciphertext, dev.key_iv);
      const cryptoKey = await crypto.subtle.importKey(
        'raw',
        new TextEncoder().encode(deviceKeyB64),
        {name: 'HMAC', hash: 'SHA-256'},
        false,
        ['verify'],
      );
      const sigBytes = base64ToBytes(signature);
      ok = await crypto.subtle.verify(
        'HMAC',
        cryptoKey,
        sigBytes,
        new TextEncoder().encode(`${challengeId}:${timestamp}`),
      );
    } catch {
      ok = false;
    }
    if (!ok) {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'bad_signature', 'Device approval could not be verified.');
    }
    const {error: touchError} = await supabase.from('trusted_devices')
      .update({last_approved_at: new Date().toISOString()})
      .eq('id', deviceId);
    if (touchError) {
      console.warn('Could not update trusted_devices.last_approved_at:', touchError.message);
    }
    verified = true;
  }

  if (!verified) {
    return fail(supabase, challengeId, userId, method, maxAttempts, 'failed', 'Verification failed. Please try again.');
  }

  // Atomically move pending -> verified and issue the single-use reset
  // token (256-bit CSPRNG). The conditional UPDATE guarantees exactly one
  // concurrent verification wins; losers observe no row and fail generically.
  const resetToken = generateResetToken();
  const resetTokenHash = await sha256Hex(resetToken);
  const resetExpires = new Date(Date.now() + RESET_TTL_SECONDS * 1000).toISOString();

  const {data: claimed, error: updateError} = await supabase
    .from('password_recovery_challenges')
    .update({
      status: 'verified',
      verified_at: new Date().toISOString(),
      reset_token_hash: resetTokenHash,
      reset_token_expires_at: resetExpires,
      ...(evidenceUsedHash ? {evidence_used_hash: evidenceUsedHash} : {}),
    })
    .eq('id', challengeId)
    .eq('status', 'pending')
    .select('id');

  if (updateError) {
    if ((updateError as {code?: string}).code === '23505') {
      return fail(supabase, challengeId, userId, method, maxAttempts, 'replayed_token', 'Verification failed. Please try again.');
    }
    console.error('Could not mark recovery challenge verified:', updateError);
    await audit(supabase, userId, 'verification_failed', method, 'token_issue_failed');
    return json({error: 'Verification succeeded but the reset token could not be issued.'}, 500);
  }
  if (!claimed || claimed.length === 0) {
    await audit(supabase, userId, 'verification_failed', method, 'race_lost');
    return json({error: 'Invalid or expired recovery challenge.'}, 400);
  }

  await audit(supabase, userId, 'verified', method, null);
  return json({
    ok: true,
    resetToken,
    resetTokenExpiresInSeconds: RESET_TTL_SECONDS,
    message: 'Recovery factor verified. You may now set a new password.',
  });
});
