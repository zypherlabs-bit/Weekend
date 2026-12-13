// Cross-account profile authorization: reads, writes and backend-owned fields.
export const name = 'profile-authorization';

export async function run(ctx) {
  const {a, b} = ctx.users;
  const sessionA = await ctx.signIn(a);
  const sessionB = await ctx.signIn(b);

  const own = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${a.id}&select=id,display_name,city`,
    {token: sessionA.access_token});
  ctx.record(name, 'A reads own profile', own.status === 200 && own.json?.[0]?.id === a.id,
    `HTTP ${own.status}`);

  const patchOwn = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${a.id}`, {
    method: 'PATCH', token: sessionA.access_token, body: {city: 'Staging City'},
  });
  ctx.record(name, 'A writes own editable column', patchOwn.status === 204, `HTTP ${patchOwn.status}`);

  const bBefore = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${b.id}&select=city`,
    {token: sessionB.access_token});
  const patchOther = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${b.id}`, {
    method: 'PATCH', token: sessionA.access_token, body: {city: 'Hijacked'},
  });
  const bAfter = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${b.id}&select=city`,
    {token: sessionB.access_token});
  ctx.record(name, 'A cannot edit B profile',
    bBefore.json?.[0]?.city === bAfter.json?.[0]?.city,
    `PATCH HTTP ${patchOther.status}, B city ${bBefore.json?.[0]?.city} -> ${bAfter.json?.[0]?.city}`);

  const protectedWrite = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${a.id}`, {
    method: 'PATCH', token: sessionA.access_token, body: {is_active: false},
  });
  ctx.record(name, 'A cannot write backend-owned is_active', protectedWrite.status === 403,
    `HTTP ${protectedWrite.status}`);

  const verificationWrite = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${a.id}`, {
    method: 'PATCH', token: sessionA.access_token, body: {verification_status: 'verified'},
  });
  ctx.record(name, 'A cannot write verification_status', verificationWrite.status === 403,
    `HTTP ${verificationWrite.status}`);

  const coordinates = await ctx.request(
    ctx.env.restUrl, `/profiles?id=eq.${b.id}&select=latitude,longitude`,
    {token: sessionA.access_token});
  ctx.record(name, 'A cannot read B raw coordinates', coordinates.status === 403,
    `HTTP ${coordinates.status}`);

  const publicColumns = await ctx.request(
    ctx.env.restUrl, `/profiles?id=eq.${b.id}&select=id,display_name,city`,
    {token: sessionA.access_token});
  ctx.record(name, 'A reads B public columns', publicColumns.status === 200,
    `HTTP ${publicColumns.status}`);

  const anon = await ctx.request(ctx.env.restUrl, '/profiles?select=id&limit=1');
  ctx.record(name, 'anon cannot read profiles', [401, 403].includes(anon.status),
    `HTTP ${anon.status}`);
}
