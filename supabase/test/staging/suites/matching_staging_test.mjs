// Likes, matches and access to another user's match records.
export const name = 'matching';

export async function run(ctx) {
  const {a, b, c} = ctx.users;
  const sessionA = await ctx.signIn(a);
  const sessionB = await ctx.signIn(b);
  const sessionC = await ctx.signIn(c);

  // 046: direct /likes INSERT is revoked; likes go through record_like,
  // which derives the liker from the JWT and enforces block/ban/adult rules.
  const like = await ctx.request(ctx.env.restUrl, '/rpc/record_like', {
    method: 'POST', token: sessionA.access_token, body: {p_target_id: b.id},
  });
  ctx.record(name, 'A likes B', like.status === 200, `HTTP ${like.status}`);

  const duplicate = await ctx.request(ctx.env.restUrl, '/rpc/record_like', {
    method: 'POST', token: sessionA.access_token, body: {p_target_id: b.id},
  });
  ctx.record(name, 'duplicate like is idempotent (upsert)', duplicate.status === 200,
    `HTTP ${duplicate.status}`);

  const forged = await ctx.request(ctx.env.restUrl, '/likes', {
    method: 'POST', token: sessionC.access_token, body: {liker_id: a.id, liked_id: b.id},
  });
  ctx.record(name, 'C cannot forge a like from A via direct insert',
    [401, 403].includes(forged.status), `HTTP ${forged.status}`);

  const reverse = await ctx.request(ctx.env.restUrl, '/rpc/record_like', {
    method: 'POST', token: sessionB.access_token, body: {p_target_id: a.id},
  });
  ctx.record(name, 'B likes A (mutual)', reverse.status === 200, `HTTP ${reverse.status}`);

  const pair = `or=(and(user_a_id.eq.${a.id},user_b_id.eq.${b.id}),and(user_a_id.eq.${b.id},user_b_id.eq.${a.id}))`;
  const matchA = await ctx.request(ctx.env.restUrl, `/matches?${pair}&select=id`, {token: sessionA.access_token});
  ctx.record(name, 'mutual like creates a visible match',
    matchA.status === 200 && matchA.json?.length === 1, `rows=${matchA.json?.length ?? '-'}`);

  const matchC = await ctx.request(ctx.env.restUrl, `/matches?${pair}&select=id`, {token: sessionC.access_token});
  ctx.record(name, 'C cannot read the match', matchC.status === 200 && matchC.json?.length === 0,
    `HTTP ${matchC.status}, rows=${matchC.json?.length ?? '-'}`);

  const conversation = await ctx.request(
    ctx.env.restUrl, `/conversations?select=id,match_id&match_id=eq.${matchA.json?.[0]?.id}`,
    {token: sessionA.access_token});
  const conversationId = conversation.json?.[0]?.id;

  const membersC = await ctx.request(
    ctx.env.restUrl, `/conversation_members?conversation_id=eq.${conversationId}&select=user_id`,
    {token: sessionC.access_token});
  ctx.record(name, 'C cannot read the conversation membership',
    membersC.status === 200 && membersC.json?.length === 0,
    `HTTP ${membersC.status}, rows=${membersC.json?.length ?? '-'}`);

  const messageC = await ctx.request(ctx.env.restUrl, '/messages', {
    method: 'POST', token: sessionC.access_token,
    body: {conversation_id: conversationId, sender_id: c.id, text: 'intrusion'},
  });
  ctx.record(name, 'C cannot post into the conversation', [401, 403].includes(messageC.status),
    `HTTP ${messageC.status}`);

  // Blocking is tested on the B-C pair so the A-B match stays available to the
  // messaging suite. Blocking unwinds matches, so it must not touch A-B.
  const block = await ctx.request(ctx.env.restUrl, '/blocks', {
    method: 'POST', token: sessionB.access_token, body: {blocker_id: b.id, blocked_id: c.id},
  });
  ctx.record(name, 'B blocks C', [201, 204].includes(block.status), `HTTP ${block.status}`);
  const blockedRead = await ctx.request(ctx.env.restUrl, `/profiles?id=eq.${c.id}&select=id`,
    {token: sessionB.access_token});
  ctx.record(name, 'block hides the blocked profile in B reads',
    blockedRead.status === 200 && (blockedRead.json ?? []).every((row) => row.id !== c.id),
    `HTTP ${blockedRead.status}`);
  await ctx.request(ctx.env.restUrl, `/blocks?blocker_id=eq.${b.id}&blocked_id=eq.${c.id}`,
    {method: 'DELETE', service: true});
}
