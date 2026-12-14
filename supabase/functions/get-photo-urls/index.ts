// get-photo-urls - signs short-lived URLs for profile photos.
//
// The profile-photos bucket is PRIVATE. Signed URLs are only produced for:
//   * photos with moderation_status = 'approved' whose owner is visible
//     (active profile, not deleted, not currently banned, no block between
//     the caller and the owner), or
//   * the caller's own photos in any state.
// Everything else is silently skipped. The caller's JWT is verified against
// Supabase Auth before any work happens.
import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const MAX_PATHS = 50;
const MAX_PATH_LENGTH = 512;
const SIGNED_URL_TTL_SECONDS = 3600;

// A storage object path is a relative key: no empty/`.`/`..` segments and no
// absolute prefix. The bucket is private, so a malformed path is never signed.
function isSafeObjectPath(path: unknown): path is string {
  if (typeof path !== 'string' || path.length === 0 || path.length > MAX_PATH_LENGTH) {
    return false;
  }
  if (path.startsWith('/') || path.includes('\\')) return false;
  return path.split('/').every((segment) => segment !== '' && segment !== '.' && segment !== '..');
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {headers: corsHeaders});
  }
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({error: 'POST required'}), {
      status: 405,
      headers: {...corsHeaders, 'Content-Type': 'application/json'},
    });
  }

  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    );

    // Verify the caller's JWT.
    const authHeader = req.headers.get('Authorization') ?? '';
    if (!authHeader.startsWith('Bearer ')) {
      return new Response(JSON.stringify({error: 'Unauthorized'}), {
        status: 401,
        headers: {...corsHeaders, 'Content-Type': 'application/json'},
      });
    }
    const token = authHeader.replace('Bearer ', '');
    const {data: {user}, error: userError} = await supabase.auth.getUser(token);
    if (userError || !user) {
      return new Response(JSON.stringify({error: 'Unauthorized'}), {
        status: 401,
        headers: {...corsHeaders, 'Content-Type': 'application/json'},
      });
    }

    const {paths} = await req.json();
    if (!Array.isArray(paths) || paths.length === 0) {
      return new Response(JSON.stringify({urls: {}}), {
        headers: {...corsHeaders, 'Content-Type': 'application/json'},
      });
    }
    if (paths.length > MAX_PATHS) {
      return new Response(JSON.stringify({error: `At most ${MAX_PATHS} paths per request`}), {
        status: 400,
        headers: {...corsHeaders, 'Content-Type': 'application/json'},
      });
    }
    const safePaths: string[] = paths.filter(isSafeObjectPath);

    // Load the photo rows for the requested paths.
    const {data: rows, error: dbError} = safePaths.length === 0
      ? {data: [], error: null}
      : await supabase
          .from('profile_photos')
          .select('storage_path, user_id, moderation_status')
          .in('storage_path', safePaths);
    if (dbError) {
      return new Response(JSON.stringify({error: 'Internal error'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'},
      });
    }

    const ownerIds = [...new Set((rows ?? []).map((row) => row.user_id as string))];

    // Owner account state: active, not deleted, not currently banned.
    const visibleOwners = new Set<string>();
    if (ownerIds.length > 0) {
      const {data: profiles} = await supabase
        .from('profiles')
        .select('id, is_active, deleted_at')
        .in('id', ownerIds);
      const {data: states} = await supabase
        .from('auth_user_state')
        .select('user_id')
        .in('user_id', ownerIds);
      const blocked = new Set((states ?? []).map((state) => state.user_id as string));
      for (const profile of profiles ?? []) {
        if (profile.is_active === true && profile.deleted_at === null && !blocked.has(profile.id)) {
          visibleOwners.add(profile.id as string);
        }
      }
    }

    // Block relationships in either direction between the caller and an owner.
    const blockedWithCaller = new Set<string>();
    const {data: blockRows} = await supabase
      .from('blocks')
      .select('blocker_id, blocked_id')
      .or(`blocker_id.eq.${user.id},blocked_id.eq.${user.id}`);
    for (const block of blockRows ?? []) {
      if (block.blocker_id === user.id) blockedWithCaller.add(block.blocked_id as string);
      if (block.blocked_id === user.id) blockedWithCaller.add(block.blocker_id as string);
    }

    const allowed = new Map<string, boolean>();
    for (const row of rows ?? []) {
      if (!row.storage_path) continue;
      // F1: a forged row naming another user's object path must never make
      // that path signable. The path has to live under the ROW OWNER's
      // folder (migration 046 enforces this in the database too; checked
      // here as well so legacy rows cannot slip through).
      const pathOwnedByRowOwner =
        (row.storage_path as string).startsWith(`${row.user_id as string}/`);
      if (!pathOwnedByRowOwner) continue;
      const isOwn = row.user_id === user.id;
      const isVisibleApproved =
        row.moderation_status === 'approved' &&
        visibleOwners.has(row.user_id as string) &&
        !blockedWithCaller.has(row.user_id as string);
      allowed.set(row.storage_path, isOwn || isVisibleApproved);
    }

    const urls: Record<string, string> = {};
    for (const p of safePaths) {
      if (!allowed.get(p)) continue;
      const {data, error} = await supabase.storage
        .from('profile-photos')
        .createSignedUrl(p, SIGNED_URL_TTL_SECONDS);
      if (!error && data?.signedUrl) {
        urls[p] = data.signedUrl;
      }
    }

    return new Response(JSON.stringify({urls}), {
      headers: {...corsHeaders, 'Content-Type': 'application/json'},
    });
  } catch (e) {
    return new Response(JSON.stringify({error: 'Internal error'}), {
      status: 500,
      headers: {...corsHeaders, 'Content-Type': 'application/json'},
    });
  }
});