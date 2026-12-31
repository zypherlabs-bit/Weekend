import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient, type SupabaseClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {
  aesGcmDecrypt,
  aesGcmEncrypt,
  constantTimeEqual,
  importAesGcmKey,
  randomBase32Secret,
  sha256Hex,
  totpCandidates,
} from '../_shared/recovery_crypto.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const cors = {...corsHeaders, 'Content-Type': 'application/json'};

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {status, headers: cors});
}

type Supabase = SupabaseClient;

async function audit(
  supabase: Supabase,
  userId: string | null,
  event: string,
  reason: string | null,
): Promise<void> {
  try {
    await supabase.rpc('password_recovery_audit_event', {
      p_user_id: userId ?? null,
      p_event: event,
      p_method: 'totp',
      p_reason: reason ?? null,
    });
  } catch (e) {
    console.warn('Authenticator audit event was not recorded:', e instanceof Error ? e.message : String(e));
  }
}

async function authenticateUser(
  req: Request,
  supabase: Supabase,
): Promise<{id: string; email: string | null} | null> {
  const header = req.headers.get('authorization');
  if (!header?.startsWith('Bearer ')) return null;
  const token = header.replace('Bearer ', '');
  const {data: {user}, error} = await supabase.auth.getUser(token);
  if (error || !user) return null;
  return {id: user.id, email: user.email ?? null};
}

/** Atomic rate limit (migration 050); fails closed. */
async function rateLimited(supabase: Supabase, userId: string, action: string): Promise<boolean> {
  const keyHash = await sha256Hex(`${userId}|authenticator_${action}`);
  const {data, error} = await supabase.rpc('recovery_rate_limit_hit', {
    p_key_hash: keyHash,
    p_max_hits: 5,
    p_window_seconds: 15 * 60,
  });
  if (error || typeof data !== 'boolean') {
    console.error('Authenticator rate-limit check failed:', error?.message);
    return true; // fail closed for code-verification actions
  }
  return !data;
}

function provisioningUri(secret: string, email: string | null, issuer = 'Weekend'): string {
  const address = email ? encodeURIComponent(email) : encodeURIComponent('user');
  return `otpauth://totp/${issuer}:${address}?secret=${encodeURIComponent(secret)}&issuer=${encodeURIComponent(issuer)}&digits=6&period=30`;
}

interface FactorRow {
  id: string;
  secret_ciphertext: string;
  secret_iv: string;
  is_active: boolean;
  last_used_totp_step: number | null;
}

/** Match a code to a candidate step strictly newer than lastStep (-1 = any). */
async function matchStep(
  secretB32: string,
  code: string,
  lastStep: number,
): Promise<number | null> {
  const candidates = await totpCandidates(secretB32, Date.now(), 1);
  const matched = candidates.find((c) => constantTimeEqual(c.code, code));
  if (!matched || matched.step <= lastStep) return null;
  return matched.step;
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', {headers: corsHeaders});
  if (req.method !== 'POST') return json({error: 'Method not allowed'}, 405);

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  const user = await authenticateUser(req, supabase);
  if (!user) {
    return json({error: 'Sign in is required to manage your authenticator app.'}, 401);
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({error: 'Invalid request body.'}, 400);
  }
  const action = typeof body.action === 'string' ? body.action : '';

  // ------------------------------------------------------------------
  // LIST: metadata only (no ciphertext ever leaves the server).
  // ------------------------------------------------------------------
  if (action === 'list') {
    const {data: factors, error} = await supabase
      .from('authenticator_factors')
      .select('id, name, is_active, replaced_by, created_at, last_verified_at')
      .eq('user_id', user.id)
      .order('created_at', {ascending: false});
    if (error) {
      return json({error: 'Could not load authenticator factors.'}, 502);
    }
    return json({ok: true, factors: factors ?? []});
  }

  // ------------------------------------------------------------------
  // ENROLL: generate a TOTP secret, store it encrypted and inactive,
  // return the provisioning URI + secret once. The factor is enabled only
  // after a valid initial OTP (verify-enroll).
  // ------------------------------------------------------------------
  if (action === 'enroll') {
    if (await rateLimited(supabase, user.id, 'enroll')) {
      return json({error: 'Too many enrolment requests. Please try again later.'}, 429);
    }
    const name = typeof body.name === 'string' ? body.name.trim() : 'Authenticator app';
    const secret = randomBase32Secret();
    let encrypted;
    let encKey: CryptoKey;
    try {
      encKey = await importAesGcmKey(Deno.env.get('TOTP_ENCRYPTION_KEY'), ['encrypt']);
      encrypted = await aesGcmEncrypt(encKey, secret);
    } catch {
      return json({error: 'Authenticator enrolment is temporarily unavailable.'}, 503);
    }
    const {data: created, error} = await supabase
      .from('authenticator_factors')
      .insert({
        user_id: user.id,
        name: name.slice(0, 100),
        secret_ciphertext: encrypted.ciphertext,
        secret_iv: encrypted.iv,
        is_active: false,
      })
      .select('id')
      .single();
    if (error || !created) {
      console.warn('Authenticator enrolment failed:', error?.message);
      await audit(supabase, user.id, 'authenticator_enrolled', 'insert_failed');
      return json({error: 'Could not enrol the authenticator app.'}, 502);
    }
    const uri = provisioningUri(secret, user.email);
    await audit(supabase, user.id, 'authenticator_enrolled', null);
    return json({
      ok: true,
      factorId: (created as {id: string}).id,
      totpUri: uri,
      // The plaintext secret is returned exactly once. It is never logged
      // and never returned again.
      secret,
      qrCode: uri,
      message: 'Scan this QR code with Google Authenticator (or any TOTP app), then enter the 6-digit code to enable it.',
    });
  }

  // ------------------------------------------------------------------
  // VERIFY-ENROLL: accept the initial 6-digit code and activate the
  // factor, replacing any previously active factor. Rate-limited and
  // replay-protected (the accepted step is consumed).
  // ------------------------------------------------------------------
  if (action === 'verify-enroll') {
    const factorId = typeof body.factor_id === 'string' ? body.factor_id : '';
    const code = typeof body.code === 'string' ? body.code.trim() : '';
    if (!factorId || !/^\d{6}$/.test(code)) {
      return json({error: 'Factor and 6-digit code are required.'}, 400);
    }
    if (await rateLimited(supabase, user.id, 'verify-enroll')) {
      return json({error: 'Too many attempts. Please try again later.'}, 429);
    }
    const {data: factor} = await supabase
      .from('authenticator_factors')
      .select('id, secret_ciphertext, secret_iv, is_active, last_used_totp_step')
      .eq('id', factorId)
      .eq('user_id', user.id)
      .single();
    const f = factor as FactorRow | null;
    if (!f?.secret_ciphertext) {
      return json({error: 'Authenticator factor not found.'}, 404);
    }
    if (f.is_active) {
      return json({error: 'This authenticator app is already enabled.'}, 400);
    }
    let secretB32: string;
    try {
      const encKey = await importAesGcmKey(Deno.env.get('TOTP_ENCRYPTION_KEY'), ['decrypt']);
      secretB32 = await aesGcmDecrypt(encKey, f.secret_ciphertext, f.secret_iv);
    } catch {
      await audit(supabase, user.id, 'authenticator_enrolled', 'secret_unreadable');
      return json({error: 'Invalid code.'}, 400);
    }
    const step = await matchStep(secretB32, code, f.last_used_totp_step ?? -1);
    if (step === null) {
      await audit(supabase, user.id, 'authenticator_enrolled', 'bad_code');
      return json({error: 'Invalid or expired code. Enter the current code from your app.'}, 400);
    }
    const {data: activated, error} = await supabase
      .from('authenticator_factors')
      .update({
        is_active: true,
        last_verified_at: new Date().toISOString(),
        last_used_totp_step: step,
      })
      .eq('id', factorId)
      .eq('user_id', user.id)
      .eq('is_active', false)
      .or(`last_used_totp_step.is.null,last_used_totp_step.lt.${step}`)
      .select('id');
    if (error) {
      return json({error: 'Could not enable the authenticator app.'}, 502);
    }
    if (!activated || activated.length === 0) {
      await audit(supabase, user.id, 'authenticator_enrolled', 'replayed_code');
      return json({error: 'Invalid or expired code. Enter the current code from your app.'}, 400);
    }
    // Replace semantics: any previously active factor is superseded by the
    // newly verified one, so exactly one factor can satisfy recovery.
    const {error: replaceError} = await supabase
      .from('authenticator_factors')
      .update({is_active: false, replaced_by: factorId})
      .eq('user_id', user.id)
      .eq('is_active', true)
      .neq('id', factorId);
    if (replaceError) {
      console.warn('Could not supersede previous authenticator factor:', replaceError.message);
    }
    await audit(supabase, user.id, 'authenticator_enrolled', null);
    return json({ok: true, message: 'Authenticator app enabled. You can use it for account recovery.'});
  }

  // ------------------------------------------------------------------
  // DISABLE: replace/disable the authenticator app after a valid current
  // code (strong verification, rate-limited, replay-protected).
  // ------------------------------------------------------------------
  if (action === 'disable') {
    const factorId = typeof body.factor_id === 'string' ? body.factor_id : '';
    const code = typeof body.code === 'string' ? body.code.trim() : '';
    if (!factorId || !/^\d{6}$/.test(code)) {
      return json({error: 'Factor and 6-digit code are required.'}, 400);
    }
    if (await rateLimited(supabase, user.id, 'disable')) {
      return json({error: 'Too many attempts. Please try again later.'}, 429);
    }
    const {data: factor} = await supabase
      .from('authenticator_factors')
      .select('id, secret_ciphertext, secret_iv, is_active, last_used_totp_step')
      .eq('id', factorId)
      .eq('user_id', user.id)
      .single();
    const f = factor as FactorRow | null;
    if (!f?.secret_ciphertext || !f.is_active) {
      return json({error: 'Authenticator factor not found.'}, 404);
    }
    let secretB32: string;
    try {
      const encKey = await importAesGcmKey(Deno.env.get('TOTP_ENCRYPTION_KEY'), ['decrypt']);
      secretB32 = await aesGcmDecrypt(encKey, f.secret_ciphertext, f.secret_iv);
    } catch {
      await audit(supabase, user.id, 'authenticator_disabled', 'secret_unreadable');
      return json({error: 'Invalid code.'}, 400);
    }
    const step = await matchStep(secretB32, code, f.last_used_totp_step ?? -1);
    if (step === null) {
      await audit(supabase, user.id, 'authenticator_disabled', 'bad_code');
      return json({error: 'Invalid code. Recovery with this authenticator remains on.'}, 400);
    }
    const {data: disabled, error} = await supabase
      .from('authenticator_factors')
      .update({is_active: false, replaced_by: null, last_used_totp_step: step})
      .eq('id', factorId)
      .eq('user_id', user.id)
      .eq('is_active', true)
      .or(`last_used_totp_step.is.null,last_used_totp_step.lt.${step}`)
      .select('id');
    if (error) {
      return json({error: 'Could not disable the authenticator app.'}, 502);
    }
    if (!disabled || disabled.length === 0) {
      await audit(supabase, user.id, 'authenticator_disabled', 'replayed_code');
      return json({error: 'Invalid or expired code. Recovery with this authenticator remains on.'}, 400);
    }
    await audit(supabase, user.id, 'authenticator_disabled', null);
    return json({ok: true, message: 'Authenticator app disabled.'});
  }

  return json({error: 'Unknown action.'}, 400);
});
