// PostGIS reference table: clients must not read or write it.
// A 200 here means the project is vendor-owned (supabase_admin): open a
// Supabase support case and track it with held migration 029.
export const name = 'spatial-ref-sys';

export async function run(ctx) {
  const session = await ctx.signIn(ctx.users.a);

  const anon = await ctx.request(ctx.env.restUrl, '/spatial_ref_sys?select=srid&limit=1');
  ctx.record(name, 'anon cannot read spatial_ref_sys', [401, 403].includes(anon.status),
    `HTTP ${anon.status}`);

  const authenticated = await ctx.request(ctx.env.restUrl, '/spatial_ref_sys?select=srid&limit=1',
    {token: session.access_token});
  ctx.record(name, 'authenticated cannot read spatial_ref_sys',
    [401, 403].includes(authenticated.status),
    `HTTP ${authenticated.status}${authenticated.status === 200 ? ' (vendor-owned table)' : ''}`);

  const write = await ctx.request(ctx.env.restUrl, '/spatial_ref_sys?srid=eq.4326', {
    method: 'PATCH', token: session.access_token, body: {auth_name: 'tampered'},
  });
  ctx.record(name, 'authenticated cannot write spatial_ref_sys', [401, 403].includes(write.status),
    `HTTP ${write.status}`);
}
