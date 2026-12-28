// Account deletion with a disposable staging account only.
export const name = 'account-deletion';

export async function run(ctx) {
  const user = await ctx.createUser('delete');
  const session = await ctx.signIn(user);

  // A storage object and photo row owned by the disposable user, so cleanup of
  // related data is exercised.
  const path = `${user.id}/delete-me.jpg`;
  await ctx.request(ctx.env.storageUrl, `/object/profile-photos/${path}`, {
    method: 'POST', token: session.access_token, body: new Uint8Array([0xff, 0xd8, 0xff, 0xd9]),
    headers: {'Content-Type': 'image/jpeg'},
  });
  await ctx.request(ctx.env.restUrl, '/profile_photos', {
    method: 'POST', token: session.access_token,
    body: {user_id: user.id, photo_url: path, storage_path: path, mime_type: 'image/jpeg'},
  });

  const wrongPassword = await ctx.request(ctx.env.functionsUrl, '/account-deletion', {
    method: 'POST', token: session.access_token,
    body: {userId: user.id, password: 'wrong-password', reason: 'staging_test'},
  });
  ctx.record(name, 'deletion requires the correct password',
    [400, 401, 403].includes(wrongPassword.status), `HTTP ${wrongPassword.status}`);

  const deletion = await ctx.request(ctx.env.functionsUrl, '/account-deletion', {
    method: 'POST', token: session.access_token,
    body: {userId: user.id, password: ctx.password, reason: 'staging_test'},
  });
  ctx.record(name, 'disposable account deletion succeeds', deletion.status === 200,
    `HTTP ${deletion.status}`);

  const authUser = await ctx.request(ctx.env.authUrl, `/admin/users/${user.id}`, {service: true});
  ctx.record(name, 'auth user is deleted', [404].includes(authUser.status) || authUser.json?.id === undefined,
    `HTTP ${authUser.status}`);

  const profile = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${user.id}&select=id`,
    {service: true});
  ctx.record(name, 'profile row is gone',
    profile.status === 200 && (profile.json ?? []).length === 0,
    `rows=${profile.json?.length ?? '-'}`);

  const repeat = await ctx.request(ctx.env.functionsUrl, '/account-deletion', {
    method: 'POST', token: session.access_token,
    body: {userId: user.id, password: ctx.password, reason: 'staging_test'},
  });
  ctx.record(name, 'repeated deletion with a dead session is rejected',
    [401, 403, 404].includes(repeat.status), `HTTP ${repeat.status}`);

  for (const other of [ctx.users.b, ctx.users.c]) {
    const stillThere = await ctx.request(ctx.env.authUrl, `/admin/users/${other.id}`, {service: true});
    ctx.record(name, `unrelated account ${other.label} survives`, stillThere.status === 200,
      `HTTP ${stillThere.status}`);
  }
}
