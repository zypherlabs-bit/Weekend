// Every deployed Edge Function: authentication required, authorized call
// reaches the function, invalid input is handled without a 5xx crash.
export const name = 'edge-functions';

export const FUNCTION_NAMES = [
  'account-deletion',
  'date-ideas',
  'get-photo-urls',
  'icebreaker',
  'passkey-authenticate',
  'passkey-register',
  'photo-verification',
  'send-notification',
  'serve-ad',
  'translate-message',
];

export async function run(ctx) {
  const session = await ctx.signIn(ctx.users.a);

  // Retired passkey endpoints answer 410 by design; photo-verification
  // validates required fields (400) before its auth check. Every other
  // function must reject unauthenticated calls with 401.
  const UNAUTHENTICATED_OK = {
    'passkey-authenticate': [401, 410],
    'passkey-register': [401, 410],
    'photo-verification': [400, 401],
  };

  for (const functionName of FUNCTION_NAMES) {
    const unauthorized = await ctx.request(ctx.env.functionsUrl, `/${functionName}`, {
      method: 'POST', body: {},
    });
    const expectedStatuses = UNAUTHENTICATED_OK[functionName] ?? [401];
    ctx.record(name, `${functionName}: unauthenticated call is rejected`,
      expectedStatuses.includes(unauthorized.status), `HTTP ${unauthorized.status}`);

    const authenticated = await ctx.request(ctx.env.functionsUrl, `/${functionName}`, {
      method: 'POST', token: session.access_token, body: {},
    });
    ctx.record(name, `${functionName}: authenticated invalid input is handled`,
      authenticated.status !== 401 && authenticated.status < 500,
      `HTTP ${authenticated.status}`);
  }
}
