// Storage ownership, approved-photo visibility and signed URLs.
export const name = 'storage';

// 1x1 JPEG.
const JPEG = Buffer.from(
  '/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==',
  'base64',
);

export async function run(ctx) {
  const {a, b, c} = ctx.users;
  const sessionA = await ctx.signIn(a);
  const sessionB = await ctx.signIn(b);
  const sessionC = await ctx.signIn(c);
  const path = `${a.id}/staging-${ctx.runId}.jpg`;
  const objectUrl = `${ctx.env.storageUrl}/object/profile-photos/${path}`;

  const upload = await ctx.request(ctx.env.storageUrl, `/object/profile-photos/${path}`, {
    method: 'POST', token: sessionA.access_token, body: new Uint8Array(JPEG),
    headers: {'Content-Type': 'image/jpeg'},
  });
  ctx.record(name, 'A uploads into own folder', [200, 201].includes(upload.status),
    `HTTP ${upload.status}`);

  const wrongFolder = await ctx.request(
    ctx.env.storageUrl, `/object/profile-photos/${b.id}/staging-${ctx.runId}.jpg`, {
      method: 'POST', token: sessionA.access_token, body: new Uint8Array(JPEG),
      headers: {'Content-Type': 'image/jpeg'},
    });
  ctx.record(name, 'A cannot upload into B folder', [400, 401, 403].includes(wrongFolder.status),
    `HTTP ${wrongFolder.status}`);

  const traversal = await ctx.request(
    ctx.env.storageUrl,
    `/object/profile-photos/${a.id}/../${b.id}/staging-${ctx.runId}.jpg`, {
      method: 'POST', token: sessionA.access_token, body: new Uint8Array(JPEG),
      headers: {'Content-Type': 'image/jpeg'},
    });
  ctx.record(name, 'path traversal upload is rejected', [400, 401, 403].includes(traversal.status),
    `HTTP ${traversal.status}`);

  const row = await ctx.request(ctx.env.restUrl, '/profile_photos', {
    method: 'POST', token: sessionA.access_token,
    body: {user_id: a.id, photo_url: path, storage_path: path, is_primary: false,
      file_size_bytes: JPEG.length, mime_type: 'image/jpeg'},
  });
  ctx.record(name, 'A registers the photo row', [201, 204].includes(row.status), `HTTP ${row.status}`);

  const ownSigned = await ctx.request(ctx.env.functionsUrl, '/get-photo-urls', {
    method: 'POST', token: sessionA.access_token, body: {paths: [path]},
  });
  ctx.record(name, 'owner gets a signed URL for a pending photo',
    ownSigned.status === 200 && Boolean(ownSigned.json?.urls?.[path]), `HTTP ${ownSigned.status}`);

  const otherPending = await ctx.request(ctx.env.functionsUrl, '/get-photo-urls', {
    method: 'POST', token: sessionB.access_token, body: {paths: [path]},
  });
  ctx.record(name, 'B gets no signed URL for A pending photo',
    otherPending.status === 200 && !otherPending.json?.urls?.[path], `HTTP ${otherPending.status}`);

  await ctx.request(ctx.env.restUrl, `/profile_photos?storage_path=eq.${encodeURIComponent(path)}`, {
    method: 'PATCH', service: true, body: {moderation_status: 'approved'},
  });
  const approved = await ctx.request(ctx.env.functionsUrl, '/get-photo-urls', {
    method: 'POST', token: sessionB.access_token, body: {paths: [path]},
  });
  ctx.record(name, 'B gets a signed URL for A approved photo',
    approved.status === 200 && Boolean(approved.json?.urls?.[path]), `HTTP ${approved.status}`);

  await ctx.request(ctx.env.restUrl, '/blocks', {
    method: 'POST', service: true, body: {blocker_id: a.id, blocked_id: b.id},
  });
  try {
    const blocked = await ctx.request(ctx.env.functionsUrl, '/get-photo-urls', {
      method: 'POST', token: sessionB.access_token, body: {paths: [path]},
    });
    ctx.record(name, 'block revokes approved-photo signing',
      blocked.status === 200 && !blocked.json?.urls?.[path], `HTTP ${blocked.status}`);
  } finally {
    await ctx.request(ctx.env.restUrl, `/blocks?blocker_id=eq.${a.id}&blocked_id=eq.${b.id}`,
      {method: 'DELETE', service: true});
  }

  // By design (045/046) any authenticated user may read an APPROVED photo
  // of a visible, unblocked owner - via signed URL or direct object read;
  // the audiences are identical. What must stay denied is everything the
  // block/pending checks above already proved.
  const direct = await ctx.request(ctx.env.storageUrl, `/object/profile-photos/${path}`, {
    token: sessionC.access_token,
  });
  ctx.record(name, 'C can download an approved visible photo directly (by design)',
    direct.status === 200, `HTTP ${direct.status}`);

  const garbled = await ctx.request(
    ctx.env.storageUrl, `/object/sign/profile-photos/${path}?token=not-a-real-token`, {});
  ctx.record(name, 'forged signed URL token is rejected', [400, 401, 403].includes(garbled.status),
    `HTTP ${garbled.status}`);

  const remove = await ctx.request(ctx.env.storageUrl, `/object/profile-photos/${path}`, {
    method: 'DELETE', token: sessionA.access_token,
  });
  ctx.record(name, 'A deletes own object', [200, 204].includes(remove.status), `HTTP ${remove.status}`);
  await ctx.request(ctx.env.restUrl, `/profile_photos?storage_path=eq.${encodeURIComponent(path)}`,
    {method: 'DELETE', service: true});
}
