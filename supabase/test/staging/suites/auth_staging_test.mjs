// Authentication lifecycle against the real staging Supabase Auth service.
export const name = 'auth';

export async function run(ctx) {
  const user = ctx.users.a;
  const session = await ctx.signIn(user);

  ctx.record(name, 'password sign-in returns a session',
    Boolean(session.access_token) && Boolean(session.refresh_token));

  const me = await ctx.request(ctx.env.authUrl, '/user', {token: session.access_token});
  ctx.record(name, 'access token reaches /user', me.status === 200 && me.json?.id === user.id,
    `HTTP ${me.status}`);

  const bad = await ctx.request(ctx.env.authUrl, '/token?grant_type=password', {
    method: 'POST',
    body: {email: user.email, password: 'definitely-wrong-password'},
  });
  ctx.record(name, 'invalid credentials are rejected', bad.status === 400, `HTTP ${bad.status}`);

  const noToken = await ctx.request(ctx.env.restUrl, '/profiles?select=id&limit=1');
  ctx.record(name, 'unauthenticated REST read is rejected', [401, 403].includes(noToken.status),
    `HTTP ${noToken.status}`);

  const refreshed = await ctx.request(ctx.env.authUrl, '/token?grant_type=refresh_token', {
    method: 'POST',
    body: {refresh_token: session.refresh_token},
  });
  ctx.record(name, 'refresh token exchanges for a new session',
    refreshed.status === 200 && Boolean(refreshed.json?.access_token), `HTTP ${refreshed.status}`);

  const second = await ctx.signIn(user);
  ctx.record(name, 'concurrent sessions are both issued',
    Boolean(second.access_token) && second.refresh_token !== session.refresh_token);

  const logout = await ctx.request(ctx.env.authUrl, '/logout', {
    method: 'POST', token: session.access_token,
  });
  ctx.record(name, 'sign-out is accepted', [200, 204].includes(logout.status), `HTTP ${logout.status}`);

  const reuse = await ctx.request(ctx.env.authUrl, '/token?grant_type=refresh_token', {
    method: 'POST',
    body: {refresh_token: session.refresh_token},
  });
  ctx.record(name, 'signed-out refresh token cannot be reused',
    [400, 401].includes(reuse.status), `HTTP ${reuse.status}`);

  const secondStill = await ctx.request(ctx.env.authUrl, '/user', {token: second.access_token});
  ctx.record(name, 'other concurrent session is unaffected', secondStill.status === 200,
    `HTTP ${secondStill.status}`);

  // Suspension / ban handling. The user is unbanned in `finally`.
  const banned = await ctx.request(ctx.env.authUrl, `/admin/users/${user.id}`, {
    method: 'PUT', service: true, body: {ban_duration: '10m'},
  });
  try {
    const bannedLogin = await ctx.request(ctx.env.authUrl, '/token?grant_type=password', {
      method: 'POST', body: {email: user.email, password: ctx.password},
    });
    ctx.record(name, 'banned user cannot sign in',
      banned.status === 200 && [400, 403].includes(bannedLogin.status),
      `ban HTTP ${banned.status}, login HTTP ${bannedLogin.status}`);
  } finally {
    await ctx.request(ctx.env.authUrl, `/admin/users/${user.id}`, {
      method: 'PUT', service: true, body: {ban_duration: 'none'},
    });
  }

  // Expired/revoked access tokens: Supabase access tokens are stateless JWTs
  // and stay valid until expiry even after sign-out. The refresh token is
  // revoked (asserted above); the short access-token residual is documented in
  // the staging README rather than asserted as a pass.
}
