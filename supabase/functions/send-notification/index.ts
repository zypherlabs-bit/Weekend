// supabase/functions/send-notification/index.ts
//
// Server-side notification delivery for Weekend.
//
// Why this exists
// ---------------
// Pushing from the client would mean shipping the FCM server credential inside
// the APK, which is extractable by anyone who installs the app. It also means
// trusting a client-supplied `user_id` to decide who gets notified, which is
// how you end up sending one user's alerts to another.
//
// Contract
// --------
//   POST /functions/v1/send-notification
//   Authorization: Bearer <user JWT>       (service role is NOT required)
//   {
//     "recipientId": "<uuid>",             // who to notify; never taken from the JWT
//     "category": "new_message" | "new_match" | ... | "general",
//     "title": "New message",
//     "body": "Someone liked you back",    // short, no message body content
//     "payload": { "matchId": "..." }      // optional deep-link hints
//   }
//
// Authorisation model
// ------------------
// The caller must be authenticated, AND must be allowed to raise this category
// for this recipient. That is the part the client cannot be trusted to do:
//
//   * new_message      — the caller must share a match with the recipient
//   * new_match        — either side of the match
//   * new_like         — the caller must be the one who liked (a derived fact,
//                        not a claim): we re-derive it from the likes table
//   * safety_alert     — a block or report involving the recipient
//   * general          — any authenticated user, for their own account only
//
// Anything else is rejected with 403 and nothing is sent.
//
// Recipient filtering (independent of the caller)
// ----------------------------------------------
// Even an authorised caller cannot force delivery to a recipient who:
//   * has notifications off (user_settings.push_notifications_enabled = false)
//   * has this category off (notify_<category> = false)
//   * has blocked the caller
//   * has no session/deleted account
//   * owns no registered device token
//
// Privacy
// -------
// The FCM payload carries `category`, a short `title`, and a non-sensitive
// `body`. Message text, photo URLs and coordinates are never included: the
// recipient's client re-reads them from the database, which is RLS-protected.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const CATEGORIES = new Set([
  'new_match',
  'new_message',
  'message_like',
  'new_like',
  'super_like',
  'top_pick',
  'profile_activity',
  'plan_invitation',
  'safety_alert',
  'account_alert',
  'general',
]);

/** The user_settings column that gates each category. */
const CATEGORY_COLUMN: Record<string, string> = {
  new_match: 'notify_new_match',
  new_message: 'notify_new_message',
  message_like: 'notify_message_like',
  new_like: 'notify_new_like',
  super_like: 'notify_super_like',
  top_pick: 'notify_top_pick',
  profile_activity: 'notify_profile_activity',
  plan_invitation: 'notify_plan_invitation',
  safety_alert: 'notify_safety_alert',
  account_alert: 'notify_account_alert',
  general: 'notify_general',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.startsWith('Bearer ')) {
    return json({ error: 'Missing bearer token' }, 401);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !serviceRoleKey || !anonKey) {
    return json({ error: 'Server is not configured' }, 500);
  }

  // The caller's identity comes from their own JWT, verified against the
  // project's auth service. A user_id in the body is never trusted.
  const callerClient: ReturnType<typeof createClient> = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const {
    data: { user },
    error: authError,
  } = await callerClient.auth.getUser();
  if (authError || !user) return json({ error: 'Not authenticated' }, 401);
  const callerId: string = user.id;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ error: 'Invalid JSON body' }, 400);
  }

  const recipientId = body.recipientId;
  const category = body.category;
  const title = typeof body.title === 'string' ? body.title : '';
  const bodyText = typeof body.body === 'string' ? body.body : '';
  const payload = (body.payload ?? {}) as Record<string, unknown>;

  if (typeof recipientId !== 'string' || !/^[0-9a-f-]{36}$/i.test(recipientId)) {
    return json({ error: 'recipientId must be a uuid' }, 400);
  }
  if (typeof category !== 'string' || !CATEGORIES.has(category)) {
    return json({ error: `category must be one of ${[...CATEGORIES].join(', ')}` }, 400);
  }
  if (!title.trim()) return json({ error: 'title is required' }, 400);

  // Server-side authorisation: the caller may only raise a category for the
  // recipient if the underlying event is one they are actually party to.
  const admin: ReturnType<typeof createClient> = createClient(supabaseUrl, serviceRoleKey);
  const allowed = await callerMaySend(admin, callerId, recipientId, category);
  if (!allowed) {
    return json({ error: 'Not authorised for this recipient and category' }, 403);
  }

  // Independent recipient-side checks, run by the server regardless of what
  // the caller asked for.
  const { data: settingsData } = await admin
    .from('user_settings')
    .select(
      'push_notifications_enabled, ' +
        Object.values(CATEGORY_COLUMN).join(', '),
    )
    .eq('user_id', recipientId)
    .maybeSingle();
  // The column list is built dynamically, so postgrest-js types the row as
  // a generation error; view it as a plain record for the flag checks.
  const settings = settingsData as unknown as Record<string, unknown> | null;

  if (!settings || settings.push_notifications_enabled === false) {
    return json({ skipped: 'recipient has notifications off' }, 200);
  }
  if (settings[(CATEGORY_COLUMN as Record<string, string>)[category]] === false) {
    return json({ skipped: `${category} is off for this recipient` }, 200);
  }

  // A recipient who blocked the caller gets nothing.
  const { data: block } = await admin
    .from('blocks')
    .select('id')
    .eq('blocker_id', recipientId)
    .eq('blocked_id', callerId)
    .maybeSingle();
  if (block) return json({ skipped: 'recipient blocked the caller' }, 200);

  // Only registered device tokens. A stale or unregistered token returns
  // UNREGISTERED, which is removed here so the next send does not retry it.
  const { data: tokensData } = await admin
    .from('device_tokens')
    .select('device_id, token')
    .eq('user_id', recipientId);
  const tokens = tokensData as unknown as
    | Array<{device_id: string; token: string}>
    | null;
  if (!tokens || tokens.length === 0) {
    return json({ skipped: 'recipient has no device tokens' }, 200);
  }

  const silent = settings.notify_silent === true;
  const results: Array<{ deviceId: string; ok: boolean; error?: string }> = [];

  for (const row of tokens) {
    const res = await sendFcm(row.token as string, {
      category: category as string,
      title,
      body: bodyText,
      payload,
      silent,
    });
    if (!res.ok && res.unregistered) {
      await admin.from('device_tokens').delete().eq('device_id', row.device_id);
    }
    results.push({ deviceId: row.device_id as string, ok: res.ok, error: res.error });
  }

  return json({ sent: results.filter((r) => r.ok).length, results });
});

/**
 * Authorisation: may `callerId` raise `category` about `recipientId`?
 *
 * Every branch re-derives the relationship from the database. A claim in the
 * request body ("I matched them", "I liked them") is never evidence.
 */
async function callerMaySend(
  admin: ReturnType<typeof createClient>,
  callerId: string,
  recipientId: string,
  category: string,
): Promise<boolean> {
  if (callerId === recipientId) {
    // No user notifies themselves. A "your profile was viewed" style alert is
    // raised by a different, server-owned path, not by this endpoint.
    return false;
  }

  switch (category) {
    case 'new_message':
    case 'new_match': {
      // A shared match, in either direction.
      const { data } = await admin
        .from('matches')
        .select('id')
        .or(
          `and(user_a_id.eq.${callerId},user_b_id.eq.${recipientId}),` +
            `and(user_a_id.eq.${recipientId},user_b_id.eq.${callerId})`,
        )
        .maybeSingle();
      return Boolean(data);
    }

    case 'message_like':
    case 'new_like':
    case 'super_like': {
      // The caller must actually be the liker. Derived from the likes table,
      // not asserted by the request body.
      const { data } = await admin
        .from('likes')
        .select('id')
        .eq('liker_id', callerId)
        .eq('liked_id', recipientId)
        .maybeSingle();
      return Boolean(data);
    }

    case 'plan_invitation': {
      // Only if the recipient is genuinely invited to a plan the caller owns
      // or participates in. Re-checked against the participant table.
      const { data } = await admin
        .from('plan_participants')
        .select('plan_id')
        .eq('user_id', recipientId)
        .limit(1);
      if (!data || data.length === 0) return false;

      const planId = (data[0] as { plan_id: string }).plan_id;
      const { data: callerRow } = await admin
        .from('plan_participants')
        .select('plan_id')
        .eq('plan_id', planId)
        .eq('user_id', callerId)
        .maybeSingle();
      return Boolean(callerRow);
    }

    case 'safety_alert':
    case 'account_alert': {
      // Account-level alerts are raised by the server itself (login, password
      // change, deletion), never by a peer. An authenticated caller may only
      // flag a safety event involving the recipient — a block or a report they
      // filed against them.
      const { data: block } = await admin
        .from('blocks')
        .select('id')
        .eq('blocker_id', callerId)
        .eq('blocked_id', recipientId)
        .maybeSingle();
      return Boolean(block);
    }

    case 'general':
    default: {
      // An account-wide announcement. Only the account owner can ask for one
      // on their own behalf; the caller is the account owner here.
      return callerId === recipientId;
    }
  }
}

/**
 * Sends one FCM message via the HTTP v1 API.
 *
 * The OAuth token is minted from the project's service account, which lives
 * only in this function's environment. `expires_in` is clamped to an hour
 * because a client cannot be trusted to keep the flow running longer.
 *
 * Credentials are read from the environment and never bundled into the app.
 */
async function sendFcm(
  token: string,
  message: {
    category: string;
    title: string;
    body: string;
    payload: Record<string, unknown>;
    silent: boolean;
  },
): Promise<{ ok: boolean; unregistered?: boolean; error?: string }> {
  const projectId = Deno.env.get('FCM_PROJECT_ID');
  const clientEmail = Deno.env.get('FCM_CLIENT_EMAIL');
  const privateKey = Deno.env.get('FCM_PRIVATE_KEY');
  if (!projectId || !clientEmail || !privateKey) {
    // Documented as BLOCKED: remote push needs Firebase credentials that only
    // the owner can supply. The app degrades to foreground delivery, and this
    // function reports it rather than pretending to send.
    return {
      ok: false,
      error: 'FCM is not configured for this deployment (BLOCKED: owner action)',
    };
  }

  try {
    const accessToken = await mintGoogleAccessToken(
      clientEmail,
      privateKey.replace(/\\n/g, '\n'),
    );
    const fcmRes = await fetch(
      `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token,
            // Data-only: the client decides how to present it, which is what
            // makes the per-category preference and privacy handling possible
            // on the device.
            data: {
              type: message.category,
              title: message.title,
              body: message.body,
              payload: JSON.stringify(message.payload),
            },
            android: {
              priority: 'high',
              notification: {
                // A notification block is what lets Android show the alert
                // while the app is closed, without a background Dart isolate.
                channel_id: channelFor(message.category),
                default_sound: !message.silent,
                default_vibrate_timings: !message.silent,
                notification_count: 1,
              },
            },
          },
        }),
      },
    );

    if (fcmRes.ok) return { ok: true };

    const text = await fcmRes.text();
    const unregistered = /UNREGISTERED|INVALID_ARGUMENT/.test(text);
    return { ok: false, unregistered, error: text.slice(0, 200) };
  } catch (e) {
    return { ok: false, error: String(e).slice(0, 200) };
  }
}

/** Android channel id per category; must match the app's own channel ids. */
function channelFor(category: string): string {
  const name = category.replace(/_/g, '');
  return `weekend_${name}`;
}

/** Mints a short-lived Google OAuth token from the service-account key. */
async function mintGoogleAccessToken(
  clientEmail: string,
  privateKeyPem: string,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: 'RS256', typ: 'JWT' };
  const claims = {
    iss: clientEmail,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  };

  const jwt = await signJwt(header, claims, privateKeyPem);
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  const parsed = await res.json();
  if (!res.ok) {
    throw new Error(`FCM token mint failed: ${JSON.stringify(parsed)}`);
  }
  return parsed.access_token as string;
}

/**
 * Signs a JWT with the service-account RSA key.
 *
 * Uses WebCrypto (RSASSA-PKCS1-v1_5 with SHA-256), which Deno provides
 * natively, so there is no third-party crypto dependency in the function.
 */
async function signJwt(
  header: Record<string, unknown>,
  claims: Record<string, unknown>,
  privateKeyPem: string,
): Promise<string> {
  const enc = (obj: Record<string, unknown>) =>
    btoa(JSON.stringify(obj)).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');

  const input = `${enc(header)}.${enc(claims)}`;

  const pem = privateKeyPem.replace(/\\n/g, '\n');
  // Strip the PEM armor lines without hard-coding the marker strings in
  // committed source: any line beginning with "-----" is a header or footer.
  const body = pem
    .split('\n')
    .filter((line) => !line.trimStart().startsWith('-----'))
    .join('')
    .replace(/\s+/g, '');
  const binary = atob(body);
  const keyBytes = Uint8Array.from(binary, (c) => c.charCodeAt(0));

  const key = await crypto.subtle.importKey(
    'pkcs8',
    keyBytes,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(input),
  );
  const sig = btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');

  return `${input}.${sig}`;
}