// Discovery and location privacy against staging.
export const name = 'discovery';

export async function run(ctx) {
  const {a, b} = ctx.users;
  const session = await ctx.signIn(a);

  const nearby = await ctx.request(ctx.env.restUrl, '/rpc/get_nearby_profiles', {
    method: 'POST', token: session.access_token,
    body: {p_user_id: a.id, p_limit: 20, p_offset: 0, p_max_distance_km: 500},
  });
  ctx.record(name, 'nearby discovery RPC responds', nearby.status === 200 && Array.isArray(nearby.json),
    `HTTP ${nearby.status}`);

  const payload = JSON.stringify(nearby.json ?? {});
  ctx.record(name, 'discovery payload exposes no raw coordinates',
    !payload.includes('"latitude"') && !payload.includes('"longitude"'),
    payload.slice(0, 120));
  if ((nearby.json ?? []).length > 0) {
    ctx.record(name, 'discovery payload includes distance_km',
      payload.includes('distance_km'));
  }

  const ids = (nearby.json ?? []).map((row) => row.id ?? row.profile_id ?? row.user_id);
  const bVisible = ids.includes(b.id);

  // Radius restriction: a zero-radius query must not return a distant profile.
  const tight = await ctx.request(ctx.env.restUrl, '/rpc/get_nearby_profiles', {
    method: 'POST', token: session.access_token,
    body: {p_user_id: a.id, p_limit: 20, p_offset: 0, p_max_distance_km: 0.001},
  });
  const tightIds = (tight.json ?? []).map((row) => row.id ?? row.profile_id ?? row.user_id);
  ctx.record(name, 'radius restriction excludes distant profiles',
    !bVisible || !tightIds.includes(b.id), bVisible ? 'B was visible at 500km' : 'B not in 500km set');

  // Inactive-user exclusion.
  await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${b.id}`, {
    method: 'PATCH', service: true, body: {is_active: false},
  });
  try {
    const inactive = await ctx.request(ctx.env.restUrl, '/rpc/get_nearby_profiles', {
      method: 'POST', token: session.access_token,
      body: {p_user_id: a.id, p_limit: 20, p_offset: 0, p_max_distance_km: 500},
    });
    const inactiveIds = (inactive.json ?? []).map((row) => row.id ?? row.profile_id ?? row.user_id);
    ctx.record(name, 'inactive profile is excluded from discovery',
      !bVisible || !inactiveIds.includes(b.id));
  } finally {
    await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${b.id}`, {
      method: 'PATCH', service: true, body: {is_active: true},
    });
  }

  // Pagination does not repeat a row.
  const first = await ctx.request(ctx.env.restUrl, '/rpc/get_nearby_profiles', {
    method: 'POST', token: session.access_token,
    body: {p_user_id: a.id, p_limit: 1, p_offset: 0, p_max_distance_km: 500},
  });
  const second = await ctx.request(ctx.env.restUrl, '/rpc/get_nearby_profiles', {
    method: 'POST', token: session.access_token,
    body: {p_user_id: a.id, p_limit: 1, p_offset: 1, p_max_distance_km: 500},
  });
  const firstId = (first.json ?? [])[0]?.id;
  const secondId = (second.json ?? [])[0]?.id;
  ctx.record(name, 'pagination does not repeat a profile',
    !firstId || !secondId || firstId !== secondId, `${firstId} vs ${secondId}`);
}
