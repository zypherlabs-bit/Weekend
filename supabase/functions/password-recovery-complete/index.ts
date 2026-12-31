import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient, type SupabaseClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';
import {sha256Hex} from '../_shared/recovery_crypto.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const cors = {...corsHeaders, 'Content-Type': 'application/json'};
const COMPLETE_IP_MAX_HITS = 30;
const COMPLETE_IP_WINDOW_SECONDS = 15 * 60;

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {status, headers: cors});
}

function clientIp(req: Request): string {
  return (
    req.headers.get('x-forwarded-for')?.split(',')[0]?.trim() ??
    req.headers.get('x-real-ip')?.trim() ??
    'unknown'
  );
}

interface NotificationStatus {
  auditRecorded: boolean;
  inAppQueued: boolean;
  emailSent: boolean;
  emailReason: string;
}

/**
 * Best-effort security alert after password reset.
 * Distinguishes honestly between audit recording, in-app notification row,
 * and external email delivery so we never claim an email was sent when no
 * provider is configured.
 */
async function sendPasswordChangedNotification(
  supabase: SupabaseClient,
  userId: string,
): Promise<NotificationStatus> {
  let inAppQueued = false;
  try {
    const {error} = await supabase.from('notifications').insert({
      user_id: userId,
      type: 'safety_alert',
      title: 'Password changed',
      body: 'Your Weekend password was just reset via account recovery. If this was not you, secure your account immediately.',
      data: {event: 'password_reset'},
    });
    if (!error) {
      inAppQueued = true;
    } else {
      console.warn('Could not insert in-app password_reset notification:', error.message);
    }
  } catch (e) {
    console.warn('In-app notification error:', e instanceof Error ? e.message : String(e));
  }

  const fromEmail = Deno.env.get('RECOVERY_ALERT_FROM_EMAIL')?.trim();
  const mailtrapToken = Deno.env.get('MAILTRAP_API_TOKEN')?.trim();
  const resendKey = Deno.env.get('RESEND_API_KEY')?.trim();

  if (!fromEmail || (!mailtrapToken && !resendKey)) {
    return {
      auditRecorded: true,
      inAppQueued,
      emailSent: false,
      emailReason: 'email_provider_not_configured',
    };
  }

  try {
    const {data: userData} = await supabase.auth.admin.getUserById(userId);
    const toEmail = userData?.user?.email;
    if (!toEmail) {
      return {auditRecorded: true, inAppQueued, emailSent: false, emailReason: 'no_email_on_account'};
    }
    const subject = 'Your Weekend password was changed';
    const text =
      'Your Weekend account password was just reset using account recovery. ' +
      'All existing sessions were signed out. If you did not make this change, ' +
      'please contact Weekend support immediately.';

    if (mailtrapToken) {
      const res = await fetch('https://send.api.mailtrap.io/api/send', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${mailtrapToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          from: {email: fromEmail, name: 'Weekend Security'},
          to: [{email: toEmail}],
          subject,
          text,
        }),
      });
      return {
        auditRecorded: true,
        inAppQueued,
        emailSent: res.ok,
        emailReason: res.ok ? 'sent_mailtrap' : `mailtrap_http_${res.status}`,
      };
    }

    const res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${resendKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: `Weekend Security <${fromEmail}>`,
        to: [toEmail],
        subject,
        text,
      }),
    });
    return {
      auditRecorded: true,
      inAppQueued,
      emailSent: res.ok,
      emailReason: res.ok ? 'sent_resend' : `resend_http_${res.status}`,
    };
  } catch (e) {
    console.warn('Password-reset email alert failed:', e instanceof Error ? e.message : String(e));
    return {auditRecorded: true, inAppQueued, emailSent: false, emailReason: 'send_exception'};
  }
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
      p_method: null,
      p_reason: reason ?? null,
    });
  } catch (e) {
    console.warn('Recovery audit event was not recorded:', e instanceof Error ? e.message : String(e));
  }
}

const COMMON_PASSWORDS = new Set([
  'password', '123456', '123456789', '12345678', '12345', '1234567',
  'qwerty', 'abc123', 'password1', 'monkey', 'dragon', 'master',
  'welcome', 'login', 'admin', 'pass', 'letmein', 'football', 'iloveyou',
]);

function validatePassword(password: string): {ok: boolean; reason?: string} {
  if (typeof password !== 'string' || password.length < 10) {
    return {ok: false, reason: 'Password must be at least 10 characters.'};
  }
  if (password.length > 128) {
    return {ok: false, reason: 'Password is too long.'};
  }
  const lower = /[a-z]/.test(password);
  const upper = /[A-Z]/.test(password);
  const digit = /[0-9]/.test(password);
  const symbol = /[^a-zA-Z0-9]/.test(password);
  const classCount = [lower, upper, digit, symbol].filter(Boolean).length;
  if (classCount < 3) {
    return {ok: false, reason: 'Password must contain at least three of: lowercase, uppercase, digit, symbol.'};
  }
  if (COMMON_PASSWORDS.has(password.toLowerCase())) {
    return {ok: false, reason: 'This password is too easy to guess. Please choose a harder one.'};
  }
  return {ok: true};
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', {headers: corsHeaders});
  if (req.method !== 'POST') return json({error: 'Method not allowed'}, 405);

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  let resetToken = '';
  let newPassword = '';
  try {
    const body = await req.json();
    resetToken = typeof body.reset_token === 'string' ? body.reset_token : '';
    newPassword = typeof body.new_password === 'string' ? body.new_password : '';
  } catch {
    return json({error: 'Invalid request body'}, 400);
  }

  if (!resetToken || !newPassword) {
    return json({error: 'Reset token and new password are required.'}, 400);
  }

  // Atomic IP-level rate limit (fails closed).
  const ipHash = await sha256Hex(clientIp(req));
  const rateKey = await sha256Hex(`complete|${ipHash}`);
  const {data: rateAllowed, error: rateError} = await supabase.rpc('recovery_rate_limit_hit', {
    p_key_hash: rateKey,
    p_max_hits: COMPLETE_IP_MAX_HITS,
    p_window_seconds: COMPLETE_IP_WINDOW_SECONDS,
  });
  if (rateError || typeof rateAllowed !== 'boolean') {
    console.error('Complete rate-limit check failed:', rateError?.message);
    return json({error: 'Recovery is temporarily unavailable. Please try again later.'}, 503);
  }
  if (!rateAllowed) {
    await audit(supabase, null, 'rate_limited', 'recovery_complete');
    return json({error: 'Too many attempts. Please try again later.', reason: 'rate_limited'}, 429);
  }

  // Policy first, before claiming: a policy rejection must not burn the
  // single-use token.
  const policy = validatePassword(newPassword);
  if (!policy.ok) {
    return json({error: policy.reason}, 400);
  }

  const resetTokenHash = await sha256Hex(resetToken);

  // Atomically claim the token (migration 050): exactly one concurrent
  // caller wins the conditional UPDATE. The previous order (change the
  // password, then mark consumed) allowed two racing completions to both
  // apply, and left the token reusable if the process died in between.
  const {data: claimedUserId, error: claimError} = await supabase.rpc(
    'claim_password_recovery_reset',
    {p_token_hash: resetTokenHash},
  );
  if (claimError || typeof claimedUserId !== 'string' || !claimedUserId) {
    await audit(supabase, null, 'password_reset_failed', 'no_challenge');
    // Neutral: never reveal whether a token exists, expired, or was used.
    return json({error: 'Invalid or expired password-reset token.'}, 400);
  }
  const userId = claimedUserId;

  // Update the password through the privileged Admin API.
  const {error: updateError} = await supabase.auth.admin.updateUserById(userId, {
    password: newPassword,
  });
  if (updateError) {
    console.error('Password update failed:', updateError.message);
    // Release the claim so the user can retry with the same token.
    await supabase.rpc('release_password_recovery_claim', {
      p_token_hash: resetTokenHash,
    });
    await audit(supabase, userId, 'password_reset_failed', 'update_failed');
    return json({error: 'Password could not be updated. Please try again.'}, 500);
  }

  // Finalize: mark the challenge completed and scrub reset_token_hash.
  // The claim already makes the token single-use even if this update fails,
  // so a failure here is logged but must not turn a successful reset into an
  // apparent failure (the client would retry and be rejected as consumed).
  const {error: completeError} = await supabase
    .from('password_recovery_challenges')
    .update({status: 'completed', reset_token_hash: null})
    .eq('reset_token_hash', resetTokenHash)
    .eq('status', 'verified');
  if (completeError) {
    console.warn('Could not mark recovery challenge completed:', completeError.message);
  }

  // Deterministic session revocation via migration 051 RPC (service_role only).
  // `admin.signOutAllSessions` does not exist in @supabase/supabase-js@2.45.6,
  // so the previous feature-detect was a silent no-op.
  let sessionsRevoked = false;
  try {
    const {data: revoked, error: revokeError} = await supabase.rpc(
      'revoke_user_sessions',
      {p_user_id: userId},
    );
    if (revokeError) {
      console.warn('Failed to revoke sessions via RPC:', revokeError.message);
    } else {
      sessionsRevoked = revoked === true;
    }
  } catch (revokeErr) {
    console.warn('Failed to revoke sessions after password reset:', revokeErr);
  }

  await audit(supabase, userId, 'password_reset', null);
  const notification = await sendPasswordChangedNotification(supabase, userId);

  return json({
    ok: true,
    sessionsRevoked,
    notification,
    message: sessionsRevoked
      ? 'Password updated successfully. All other sessions have been signed out.'
      : 'Password updated successfully. Please sign out of any other devices.',
  });
});
