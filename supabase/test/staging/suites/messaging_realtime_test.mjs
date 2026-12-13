// Messaging authorization over HTTP and Realtime (WebSocket).
export const name = 'messaging-realtime';

function subscribe({env, token, changes, waitMs = 5000}) {
  return new Promise((resolve) => {
    const events = [];
    let socket;
    try {
      socket = new WebSocket(
        `${env.realtimeUrl}/websocket?apikey=${encodeURIComponent(env.anonKey)}&vsn=1.0.0`,
      );
    } catch {
      resolve({events, error: 'WebSocket unavailable'});
      return;
    }
    const timer = setTimeout(() => {
      try { socket.close(); } catch { /* already closed */ }
      resolve({events});
    }, waitMs);
    socket.onopen = () => {
      socket.send(JSON.stringify({
        topic: 'realtime:weekend-staging-test',
        event: 'phx_join',
        payload: {config: {postgres_changes: changes}, access_token: token},
        ref: '1',
      }));
    };
    socket.onmessage = (message) => {
      try {
        const parsed = JSON.parse(message.data);
        if (parsed.event === 'postgres_changes') events.push(parsed);
      } catch { /* ignore malformed frames */ }
    };
    socket.onerror = () => {
      clearTimeout(timer);
      resolve({events, error: 'socket error'});
    };
  });
}

export async function run(ctx) {
  const {a, b, c} = ctx.users;
  const sessionA = await ctx.signIn(a);
  const sessionB = await ctx.signIn(b);
  const sessionC = await ctx.signIn(c);

  const pair = `or=(and(user_a_id.eq.${a.id},user_b_id.eq.${b.id}),and(user_a_id.eq.${b.id},user_b_id.eq.${a.id}))`;
  const matches = await ctx.request(ctx.env.restUrl, `/matches?${pair}&select=id`, {token: sessionA.access_token});
  const matchId = matches.json?.[0]?.id;
  const conversations = await ctx.request(
    ctx.env.restUrl, `/conversations?select=id&match_id=eq.${matchId}`, {token: sessionA.access_token});
  const conversationId = conversations.json?.[0]?.id;

  ctx.record(name, 'matched conversation exists for messaging tests', Boolean(conversationId),
    `match=${matchId ?? 'none'}`);

  const sent = await ctx.request(ctx.env.restUrl, '/messages', {
    method: 'POST', token: sessionA.access_token,
    body: {conversation_id: conversationId, sender_id: a.id, text: `staging ${ctx.runId}`},
  });
  ctx.record(name, 'A sends a message to the match', [201, 204].includes(sent.status),
    `HTTP ${sent.status}`);

  const readB = await ctx.request(
    ctx.env.restUrl, `/messages?conversation_id=eq.${conversationId}&select=id,text`,
    {token: sessionB.access_token});
  ctx.record(name, 'B reads the conversation', readB.status === 200 && (readB.json ?? []).length >= 1,
    `rows=${readB.json?.length ?? '-'}`);

  const readC = await ctx.request(
    ctx.env.restUrl, `/messages?conversation_id=eq.${conversationId}&select=id`,
    {token: sessionC.access_token});
  ctx.record(name, 'C cannot read the conversation',
    readC.status === 200 && (readC.json ?? []).length === 0, `rows=${readC.json?.length ?? '-'}`);

  const forged = await ctx.request(ctx.env.restUrl, '/messages', {
    method: 'POST', token: sessionC.access_token,
    body: {conversation_id: conversationId, sender_id: a.id, text: 'forged'},
  });
  ctx.record(name, 'C cannot forge a message from A', [401, 403].includes(forged.status),
    `HTTP ${forged.status}`);

  const changes = [{event: 'INSERT', schema: 'public', table: 'messages'}];

  const unauthorized = subscribe({env: ctx.env, token: sessionC.access_token, changes});
  await ctx.sleep(1200);
  await ctx.request(ctx.env.restUrl, '/messages', {
    method: 'POST', token: sessionA.access_token,
    body: {conversation_id: conversationId, sender_id: a.id, text: 'realtime probe 1'},
  });
  const unauthorizedResult = await unauthorized;
  ctx.record(name, 'C receives no realtime message events',
    unauthorizedResult.events.length === 0,
    `events=${unauthorizedResult.events.length}${unauthorizedResult.error ? `, ${unauthorizedResult.error}` : ''}`);

  const authorized = subscribe({env: ctx.env, token: sessionB.access_token, changes});
  await ctx.sleep(1200);
  await ctx.request(ctx.env.restUrl, '/messages', {
    method: 'POST', token: sessionA.access_token,
    body: {conversation_id: conversationId, sender_id: a.id, text: 'realtime probe 2'},
  });
  const authorizedResult = await authorized;
  ctx.record(name, 'B receives realtime message events',
    authorizedResult.events.length >= 1,
    `events=${authorizedResult.events.length}${authorizedResult.error ? `, ${authorizedResult.error}` : ''}`);
}
