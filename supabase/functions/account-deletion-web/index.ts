// Weekend public account-deletion endpoint.
//
// This function is PUBLICLY callable (verify_jwt = false) because it is the
// backend for the public deletion webpage, which must work for a user who is
// not currently signed in to the mobile app. It never trusts caller-supplied
// identity:
//
//   1. `request`  - the caller supplies email + password. Credentials are sent
//                   straight to Supabase Auth by this SERVER (anon key only),
//                   using a throwaway client. A valid session proves identity.
//                   The session is signed out immediately. Failure is generic
//                   for both "unknown email" and "wrong password", so the
//                   endpoint cannot be used to enumerate accounts.
//   2. `confirm`  - a single-use, expiring, hashed token (minted server-side in
//                   migration 047) is consumed atomically. Only then does any
//                   privileged deletion run, with the service-role key that
//                   lives exclusively in the Edge Function environment.
//   3. `status`   - an opaque status token (also hashed at rest) returns the
//                   safe lifecycle state without exposing private data.
//
// No service-role key is ever returned to a browser or embedded in a bundle.
// All public responses are deliberately generic where account existence could
// otherwise be inferred.

import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.6';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
};

const json = (body: unknown, status = 200): Response =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

const SAFE_REASONS = new Set([
  'user_request',
  'web_request',
  'privacy_request',
  'support_request',
]);
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function normalizeEmail(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  if (email.length < 3 || email.length > 254 || !EMAIL_RE.test(email)) {
    return null;
  }
  return email;
}

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function clientIp(req: Request): string {
  // Hashed before storage; the raw address is never persisted or logged.
  const forwarded = req.headers.get('x-forwarded-for') ?? '';
  const candidate = forwarded.split(',')[0]?.trim();
  return candidate || 'unknown';
}

async function handler(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  if (!supabaseUrl || !anonKey || !serviceKey) {
    console.error('Deletion web endpoint is not configured');
    return json({ error: 'Service temporarily unavailable' }, 503);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let payload: Record<string, unknown>;
  try {
    const parsed = await req.json();
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return json({ error: 'Invalid request.' }, 400);
    }
    payload = parsed as Record<string, unknown>;
  } catch {
    return json({ error: 'Invalid request.' }, 400);
  }

  const action = payload.action;
  if (action !== 'request' && action !== 'confirm' && action !== 'status') {
    return json({ error: 'Invalid request.' }, 400);
  }

  // ---------------------------------------------------------------- rate limit
  // `request` is limited per (IP, email); `confirm`/`status` carry no email,
  // so they are limited per (IP, reference) - the reference is hashed into
  // the key and never stored raw.
  const emailForLimit = normalizeEmail(payload.email) ?? '';
  const referenceForLimit = typeof payload.reference === 'string'
    ? payload.reference
    : '';
  const rateSubject = emailForLimit || referenceForLimit;
  const rateKey = await sha256Hex(
    `${clientIp(req)}|${rateSubject}|${action}`,
  );
  const { data: allowed, error: rateError } = await admin.rpc(
    'check_deletion_rate_limit',
    { p_key_hash: rateKey, p_window_seconds: 3600, p_max_hits: 8 },
  );
  if (rateError || allowed !== true) {
    console.warn('Deletion request rate-limited');
    return json(
      { error: 'Too many requests. Please try again later.' },
      429,
    );
  }

  // ------------------------------------------------------------------ REQUEST
  if (action === 'request') {
    const email = normalizeEmail(payload.email);
    const password = payload.password;
    const reason = typeof payload.reason === 'string' &&
        SAFE_REASONS.has(payload.reason)
      ? payload.reason
      : 'web_request';

    if (!email || typeof password !== 'string' || password.length < 1 ||
        password.length > 200) {
      // Identical response for malformed credentials and unknown accounts.
      return json(
        { error: 'Those credentials could not be verified.' },
        401,
      );
    }

    // Prove identity with a real password sign-in performed server-side.
    const verifier = createClient(supabaseUrl, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: sessionData, error: signInError } =
      await verifier.auth.signInWithPassword({ email, password });
    const verifiedUserId = sessionData?.user?.id ?? null;
    // Always kill the throwaway session, even on failure.
    await verifier.auth.signOut();

    if (signInError || !verifiedUserId) {
      console.warn('Web deletion identity verification failed');
      return json(
        { error: 'Those credentials could not be verified.' },
        401,
      );
    }

    const emailHash = await sha256Hex(email);
    const { data: created, error: createError } = await admin.rpc(
      'create_deletion_request',
      {
        p_user_id: verifiedUserId,
        p_email_hash: emailHash,
        p_verification_method: 'password',
        p_ttl_minutes: 30,
      },
    );
    if (createError || !created) {
      console.error('Could not create deletion request:', createError?.message);
      return json({ error: 'Could not start the request. Try again.' }, 500);
    }

    const result = created as Record<string, unknown>;
    // Plaintext tokens are returned exactly once and are never logged.
    return json({
      reference: result.reference,
      confirm_token: result.confirm_token,
      status_token: result.status_token,
      expires_at: result.expires_at,
      reason,
      message:
        'Identity verified. Review the consequences below, then confirm permanently.',
    });
  }

  // ------------------------------------------------------------------- STATUS
  if (action === 'status') {
    const reference = payload.reference;
    const statusToken = payload.status_token;
    if (typeof reference !== 'string' || !UUID_RE.test(reference) ||
        typeof statusToken !== 'string' || statusToken.length !== 64) {
      return json({ status: 'not_found' });
    }
    const { data: status, error: statusError } = await admin.rpc(
      'get_deletion_status',
      { p_reference: reference, p_status_token: statusToken.toLowerCase() },
    );
    if (statusError) {
      return json({ status: 'not_found' });
    }
    return json(status ?? { status: 'not_found' });
  }

  // ------------------------------------------------------------------ CONFIRM
  const reference = payload.reference;
  const confirmToken = payload.confirm_token;
  const statusToken = payload.status_token;
  if (typeof reference !== 'string' || !UUID_RE.test(reference) ||
      typeof confirmToken !== 'string' || confirmToken.length !== 64 ||
      typeof statusToken !== 'string' || statusToken.length !== 64) {
    return json({ error: 'This request is invalid or has expired.' }, 400);
  }

  // Idempotency: an already-completed request is reported as completed rather
  // than re-executing any deletion step.
  const { data: prior } = await admin.rpc('get_deletion_status', {
    p_reference: reference,
    p_status_token: statusToken.toLowerCase(),
  });
  if (prior && (prior as Record<string, unknown>).status === 'completed') {
    return json({
      status: 'completed',
      reference,
      message: 'Your account has already been deleted.',
    });
  }

  const { data: consumed, error: consumeError } = await admin.rpc(
    'consume_deletion_confirmation',
    { p_reference: reference, p_token: confirmToken.toLowerCase() },
  );
  if (consumeError || !consumed) {
    return json(
      { error: 'This request is invalid, expired, or already used.' },
      400,
    );
  }

  const userId = (consumed as Record<string, unknown>).user_id as string;

  // Step 1: relational cleanup (cascades + explicit deletes) server-side.
  const { error: cleanupError } = await admin.rpc('delete_user_account', {
    p_user_id: userId,
    p_reason: 'web_request',
  });
  if (cleanupError) {
    console.error('Web deletion cleanup failed:', cleanupError.message);
    await admin.rpc('mark_deletion_result', {
      p_reference: reference,
      p_success: false,
      p_failure_reason: 'cleanup_failed',
    });
    return json(
      {
        status: 'failed',
        reference,
        error: 'Deletion could not be completed. Please try again.',
      },
      502,
    );
  }

  // Step 2: remove every storage object under the user's prefix, recursively.
  // A failure here is fatal: the request is not marked complete. A retry walks
  // the same prefix again, which is safe because deletion is idempotent.
  let storageFailed = false;
  try {
    const objects: string[] = [];
    const walk = async (prefix: string, depth: number): Promise<void> => {
      if (depth > 6 || objects.length >= 5000) {
        // Over-deep or over-cap trees are failures, never silent truncation:
        // claiming completion here would orphan private files.
        storageFailed = true;
        return;
      }
      let offset = 0;
      for (;;) {
        const { data: entries, error: listError } = await admin.storage
          .from('profile-photos')
          .list(prefix, { limit: 1000, offset });
        if (listError || !entries) {
          storageFailed = true;
          return;
        }
        for (const entry of entries) {
          const path = `${prefix}${entry.name}`;
          if (entry.metadata == null && entry.id == null) {
            await walk(`${path}/`, depth + 1);
          } else {
            objects.push(path);
          }
          if (objects.length >= 5000) {
            storageFailed = true;
            return;
          }
        }
        if (entries.length < 1000) return;
        offset += 1000;
      }
    };
    await walk(`${userId}/`, 0);
    if (!storageFailed && objects.length > 0) {
      const { error: removeError } = await admin.storage
        .from('profile-photos')
        .remove(objects);
      if (removeError) {
        storageFailed = true;
        console.error('Web deletion storage removal failed:', removeError.message);
      }
    }
  } catch (e) {
    storageFailed = true;
    console.error('Web deletion storage walk failed:', e);
  }
  if (storageFailed) {
    await admin.rpc('mark_deletion_result', {
      p_reference: reference,
      p_success: false,
      p_failure_reason: 'storage_failed',
    });
    return json(
      {
        status: 'failed',
        reference,
        error: 'Deletion could not be completed. Please try again.',
      },
      502,
    );
  }

  // Step 3: delete the Auth identity. If it is already gone (a prior partial
  // attempt), that is success, not an error - this is the idempotency guard.
  try {
    const { error: authError } = await admin.auth.admin.deleteUser(userId);
    if (authError && !/not found/i.test(authError.message)) {
      console.error('Web deletion auth delete failed:', authError.message);
      await admin.rpc('mark_deletion_result', {
        p_reference: reference,
        p_success: false,
        p_failure_reason: 'auth_delete_failed',
      });
      return json(
        {
          status: 'failed',
          reference,
          error: 'Deletion could not be completed. Please try again.',
        },
        502,
      );
    }
  } catch (e) {
    console.error('Web deletion auth delete threw:', e);
    await admin.rpc('mark_deletion_result', {
      p_reference: reference,
      p_success: false,
      p_failure_reason: 'auth_delete_failed',
    });
    return json(
      {
        status: 'failed',
        reference,
        error: 'Deletion could not be completed. Please try again.',
      },
      502,
    );
  }

  // Only after every required operation has succeeded do we declare completion.
  const { error: markError } = await admin.rpc('mark_deletion_result', {
    p_reference: reference,
    p_success: true,
  });
  if (markError) {
    console.error('Could not finalise deletion request:', markError.message);
    return json(
      { status: 'failed', reference, error: 'Could not finalise the request.' },
      502,
    );
  }

  return json({
    status: 'completed',
    reference,
    message: 'Your Weekend account and associated data have been deleted.',
  });
}

serve(handler);
