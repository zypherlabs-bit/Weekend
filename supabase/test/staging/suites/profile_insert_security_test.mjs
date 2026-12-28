// Profile INSERT least privilege (V-05) against staging.
export const name = 'profile-insert-security';

export async function run(ctx) {
  // Dedicated disposable user: its trigger-created profile is removed through
  // the service role so the INSERT path can be exercised. Only this test user
  // is affected.
  const user = await ctx.createUser('insert');
  await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${user.id}`, {method: 'DELETE', service: true});
  const session = await ctx.signIn(user);

  const forged = await ctx.request(ctx.env.restUrl, '/profiles', {
    method: 'POST', token: session.access_token,
    body: {id: user.id, display_name: 'Forged', is_active: false},
  });
  ctx.record(name, 'INSERT with is_active is denied', forged.status === 403,
    `HTTP ${forged.status}`);

  const forgedVerification = await ctx.request(ctx.env.restUrl, '/profiles', {
    method: 'POST', token: session.access_token,
    body: {id: user.id, display_name: 'Forged', verification_status: 'verified'},
  });
  ctx.record(name, 'INSERT with verification_status is denied',
    forgedVerification.status === 403, `HTTP ${forgedVerification.status}`);

  const legitimate = await ctx.request(ctx.env.restUrl, '/profiles', {
    method: 'POST', token: session.access_token,
    body: {id: user.id, display_name: 'Legit', city: 'Staging City'},
    headers: {'Prefer': 'return=representation'},
  });
  ctx.record(name, 'orphan-recovery INSERT succeeds', legitimate.status === 201,
    `HTTP ${legitimate.status}`);

  const crossAccount = await ctx.request(ctx.env.restUrl, '/profiles', {
    method: 'POST', token: session.access_token,
    body: {id: ctx.users.b.id, display_name: 'Impersonation'},
  });
  ctx.record(name, 'INSERT for another user is denied', crossAccount.status === 403,
    `HTTP ${crossAccount.status}`);
}
