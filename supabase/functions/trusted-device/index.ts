import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient, type SupabaseClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {
  aesGcmEncrypt,
  base64ToBytes,
  importAesGcmKey,
  sha256Hex,
} from '../_shared/recovery_crypto.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
};

const cors = {
  ...corsHeaders,
  'Content-Type': 'application/json',
};

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {status, headers: cors});
}

async function audit(
  supabase: SupabaseClient,
  userId: string | null,
  event: string,
  reason: string | null,
): Promise<void> {
  try {
    await supabase.rpc('password_recovery_audit_event', {
      p_user_id: userId ?? null,
      p_event: event,
      p_method: 'trusted_device',
      p_reason: reason ?? null,
    });
  } catch (e) {
    console.warn('Trusted device audit event was not recorded:', e instanceof Error ? e.message : String(e));
  }
}

async function authenticateUser(
  req: Request,
  supabase: SupabaseClient,
): Promise<string | null> {
  const header = req.headers.get('authorization');
  if (!header?.startsWith('Bearer ')) return null;
  const token = header.replace('Bearer ', '');
  const {data: {user}, error} = await supabase.auth.getUser(token);
  if (error || !user) return null;
  return user.id;
}

async function encryptKey(plain: string): Promise<{ciphertext: string; iv: string}> {
  const keyMaterial = await importAesGcmKey(
    Deno.env.get('TRUSTED_DEVICE_ENCRYPTION_KEY'),
    ['encrypt'],
  );
  return aesGcmEncrypt(keyMaterial, plain);
}

/**
 * Strong-authentication gate for registration: when the account has a
 * verified native MFA factor, only an AAL2 session may register a trusted
 * device (the token's `aal` claim, after getUser has verified the token).
 */
async function hasStrongAuth(req: Request, supabase: SupabaseClient): Promise<boolean> {
  const header = req.headers.get('authorization') ?? '';
  const token = header.replace('Bearer ', '');
  try {
    const payload = token.split('.')[1];
    const normalized = payload.replace(/-/g, '+').replace(/_/g, '/');
    const padded = normalized.padEnd(
      normalized.length + ((4 - (normalized.length % 4)) % 4),
      '=',
    );
    const claims = JSON.parse(new TextDecoder().decode(base64ToBytes(padded))) as {aal?: string};
    if (claims.aal === 'aal2') return true;
  } catch {
    return false;
  }
  // AAL1: acceptable only when the account has no verified MFA factor to
  // step up with.
  const userClient = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    {global: {headers: {Authorization: `Bearer ${token}`}}},
  );
  const {data, error} = await userClient.auth.mfa.listFactors();
  if (error || !data) {
    // Fail closed: never allow AAL1 registration when MFA status is unknown.
    return false;
  }
  const verified = data.totp?.filter((f) => f.status === 'verified') ?? [];
  void supabase;
  return verified.length === 0;
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', {headers: corsHeaders});

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  const userId = await authenticateUser(req, supabase);
  if (!userId) {
    return json({error: 'Sign in is required to manage trusted devices.'}, 401);
  }

  // ------------------------------------------------------------------
  // GET: list the caller's trusted devices (no key material).
  // ------------------------------------------------------------------
  if (req.method === 'GET') {
    const {data: devices, error} = await supabase
      .from('trusted_devices')
      .select('id, device_name, device_fingerprint, registered_at, last_approved_at, expires_at, revoked_at, is_active')
      .eq('user_id', userId)
      .order('registered_at', {ascending: false});
    if (error) {
      return json({error: 'Could not load trusted devices.'}, 502);
    }
    return json({devices: devices ?? []});
  }

  let action = '';
  let deviceName = '';
  let deviceFingerprint = '';
  let deviceKey = '';
  let deviceId = '';
  try {
    const body = await req.json();
    action = typeof body.action === 'string' ? body.action : '';
    deviceName = typeof body.device_name === 'string' ? body.device_name.trim() : '';
    deviceFingerprint = typeof body.device_fingerprint === 'string' ? body.device_fingerprint.trim() : '';
    deviceKey = typeof body.key === 'string' ? body.key : '';
    deviceId = typeof body.device_id === 'string' ? body.device_id : '';
  } catch {
    return json({error: 'Invalid request body.'}, 400);
  }

  // ------------------------------------------------------------------
  // POST: register or revoke a trusted device. Requires a strong
  // authenticated session. (flutter's functions.invoke always POSTs, so both
  // verbs are dispatched here via the `action` field.)
  // ------------------------------------------------------------------
  if (req.method === 'POST') {
    if (action === 'revoke') {
      if (!deviceId) {
        return json({error: 'Device id is required.'}, 400);
      }
      const {data: revoked, error} = await supabase
        .from('trusted_devices')
        .update({revoked_at: new Date().toISOString(), is_active: false})
        .eq('id', deviceId)
        .eq('user_id', userId)
        .is('revoked_at', null)
        .select('id');
      if (error) {
        return json({error: 'Could not revoke this trusted device.'}, 502);
      }
      if (!revoked || revoked.length === 0) {
        return json({error: 'Trusted device not found or already revoked.'}, 404);
      }
      await audit(supabase, userId, 'trusted_device_revoked', null);
      return json({ok: true, message: 'Trusted device revoked.'});
    }

    if (!deviceName || !deviceFingerprint || !deviceKey) {
      return json({error: 'Device name, fingerprint and key are required.'}, 400);
    }
    if (deviceKey.length < 32) {
      return json({error: 'Device key is too short.'}, 400);
    }

    if (!(await hasStrongAuth(req, supabase))) {
      return json({error: 'Complete two-factor verification before registering a trusted device.'}, 403);
    }

    // Cap concurrent trusted devices per account.
    const {count} = await supabase
      .from('trusted_devices')
      .select('id', {count: 'exact', head: true})
      .eq('user_id', userId)
      .eq('is_active', true)
      .is('revoked_at', null);
    if ((count ?? 0) >= 10) {
      return json({error: 'Trusted device limit reached. Revoke an old device first.'}, 400);
    }

    const keyHash = await sha256Hex(deviceKey);
    let encrypted;
    try {
      encrypted = await encryptKey(deviceKey);
    } catch (e) {
      return json({error: 'Trusted device registration is temporarily unavailable.'}, 503);
    }

    const {data: created, error} = await supabase
      .from('trusted_devices')
      .insert({
        user_id: userId,
        device_name: deviceName.slice(0, 100),
        device_fingerprint: deviceFingerprint.slice(0, 200),
        key_hash: keyHash,
        key_ciphertext: encrypted.ciphertext,
        key_iv: encrypted.iv,
        is_active: true,
      })
      .select('id')
      .single();
    if (error || !created) {
      console.warn('Trusted device registration failed:', error?.message);
      await audit(supabase, userId, 'trusted_device_registered', 'insert_failed');
      return json({error: 'Could not register this trusted device.'}, 502);
    }
    await audit(supabase, userId, 'trusted_device_registered', null);
    return json({
      ok: true,
      deviceId: (created as {id: string}).id,
      message: 'Trusted device registered. Keep this device; it can approve account recovery.',
    });
  }

  // ------------------------------------------------------------------
  // DELETE: revoke a trusted device.
  // ------------------------------------------------------------------
  if (req.method === 'DELETE') {
    if (!deviceId) {
      return json({error: 'Device id is required.'}, 400);
    }
    const {data: revoked, error} = await supabase
      .from('trusted_devices')
      .update({revoked_at: new Date().toISOString(), is_active: false})
      .eq('id', deviceId)
      .eq('user_id', userId)
      .is('revoked_at', null)
      .select('id');
    if (error) {
      return json({error: 'Could not revoke this trusted device.'}, 502);
    }
    if (!revoked || revoked.length === 0) {
      return json({error: 'Trusted device not found or already revoked.'}, 404);
    }
    await audit(supabase, userId, 'trusted_device_revoked', null);
    return json({ok: true, message: 'Trusted device revoked.'});
  }

  return json({error: 'Method not allowed'}, 405);
});
