import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient, type SupabaseClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {sha256Hex} from '../_shared/recovery_crypto.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const RECOVERY_TTL_SECONDS = 10 * 60; // 10 minutes
const START_MAX_HITS = 5;
const START_WINDOW_MINUTES = 15;

function jsonBody(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: {...corsHeaders, 'Content-Type': 'application/json'},
  });
}

function clientIp(req: Request): string {
  return (
    req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() ??
    req.headers.get('x-real-ip')?.trim() ??
    'unknown'
  );
}

/**
 * Atomic fixed-window rate limit (migration 050). The previous
 * read-then-upsert raced under concurrency and failed OPEN on error,
 * silently disabling the limiter; this fails closed with a 503.
 */
async function checkRateLimit(
  supabase: SupabaseClient,
  keyHash: string,
): Promise<{allowed: boolean; unavailable: boolean}> {
  const {data, error} = await supabase.rpc('recovery_rate_limit_hit', {
    p_key_hash: keyHash,
    p_max_hits: START_MAX_HITS,
    p_window_seconds: START_WINDOW_MINUTES * 60,
  });
  if (error || typeof data !== 'boolean') {
    console.error('Rate-limit check failed:', error?.message);
    return {allowed: false, unavailable: true};
  }
  return {allowed: data, unavailable: false};
}

async function audit(
  supabase: SupabaseClient,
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
    console.warn('Recovery audit event was not recorded:', e instanceof Error ? e.message : String(e));
  }
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {headers: corsHeaders});
  }
  if (req.method !== 'POST') {
    return jsonBody({error: 'Method not allowed'}, 405);
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  let identifier = '';
  let method = '';
  let userAgent = req.headers.get('user-agent') ?? null;
  try {
    const body = await req.json();
    identifier = typeof body.identifier === 'string' ? body.identifier.trim() : '';
    method = typeof body.method === 'string' ? body.method : '';
    if (typeof body.user_agent === 'string') userAgent = body.user_agent.slice(0, 200);
  } catch {
    return jsonBody({error: 'Invalid request body'}, 400);
  }

  if (!identifier || !['passkey', 'trusted_device', 'totp'].includes(method)) {
    // Neutral failure shape: never reveals whether the identifier or method is
    // recognised.
    return jsonBody({
      ok: true,
      challengeId: crypto.randomUUID(),
      expiresInSeconds: RECOVERY_TTL_SECONDS,
      method: null,
    });
  }

  const ip = clientIp(req);
  const ipHash = await sha256Hex(ip);
  const identifierHash = await sha256Hex(identifier.toLowerCase());
  const rateKey = await sha256Hex(`${ipHash}|${identifierHash}`);

  const rate = await checkRateLimit(supabase, rateKey);
  if (rate.unavailable) {
    return jsonBody({error: 'Recovery is temporarily unavailable. Please try again later.'}, 503);
  }
  if (!rate.allowed) {
    await audit(supabase, null, 'rate_limited', method, 'recovery_start');
    return jsonBody({
      error: 'Too many recovery requests. Please try again later.',
      reason: 'rate_limited',
    }, 429);
  }

  // Identify the account without revealing whether it exists.
  const {data: foundUserId, error: lookupError} = await supabase.rpc('find_user_by_identifier', {
    p_identifier: identifier,
  });
  if (lookupError) {
    console.error('Identifier lookup failed:', lookupError.message);
    return jsonBody({error: 'Recovery is temporarily unavailable. Please try again later.'}, 503);
  }
  const userId = typeof foundUserId === 'string' && foundUserId.length > 0
    ? foundUserId : null;

  let challengeId: string;
  if (userId) {
    const {data: created, error} = await supabase.rpc(
      'create_password_recovery_challenge',
      {
        p_user_id: userId,
        p_method: method,
        p_ip_hash: ipHash,
        p_user_agent: userAgent,
      },
    );
    if (error || !created) {
      console.warn('Could not create recovery challenge:', error?.message);
      await audit(supabase, userId, 'started', method, 'challenge_creation_failed');
      return jsonBody({
        error: 'Recovery could not be started. Please try again.',
      }, 500);
    }
    challengeId = typeof created === 'string' ? created : crypto.randomUUID();
    await audit(supabase, userId, 'started', method, null);
  } else {
    // No account matches. Issue a dummy challenge id that no verify call will
    // ever match, so the response shape is identical to the found case.
    challengeId = crypto.randomUUID();
    await audit(supabase, null, 'started_unknown_account', method, null);
  }

  return jsonBody({
    ok: true,
    challengeId,
    expiresInSeconds: RECOVERY_TTL_SECONDS,
    method,
    rateLimited: false,
  });
});
