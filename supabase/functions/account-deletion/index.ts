import {serve} from 'https://deno.land/std@0.224.0/http/server.ts';
import {createClient} from 'https://esm.sh/@supabase/supabase-js@2.45.6';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

async function authenticate(req: Request, supabase: ReturnType<typeof createClient>): Promise<string | null> {
  const authHeader = req.headers.get('Authorization');
  if (!authHeader?.startsWith('Bearer ')) return null;
  const token = authHeader.replace('Bearer ', '');
  const {data: {user}, error} = await supabase.auth.getUser(token);
  if (error || !user) return null;
  return user.id;
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {headers: corsHeaders});
  }

  // Irreversible action: POST only. (Was: any method, including GET with a
  // JSON body some proxies/browsers would happily issue cross-origin.)
  if (req.method !== 'POST') {
    return new Response(
      JSON.stringify({error: 'Method not allowed'}),
      {status: 405, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  }

  try {
    const supabase: ReturnType<typeof createClient> = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    );

    const {userId, password, reason: rawReason} = await req.json();
    const reason = typeof rawReason === 'string' && rawReason.length > 0
      ? rawReason.slice(0, 200)
      : 'user_request';

    if (!userId) {
      return new Response(
        JSON.stringify({error: 'userId is required'}),
        {status: 400, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // SECURITY: Verify the authenticated user is deleting their own account
    const authUserId = await authenticate(req, supabase);
    if (!authUserId || authUserId !== userId) {
      return new Response(
        JSON.stringify({error: 'Unauthorized: cannot delete another user\'s account'}),
        {status: 403, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // ------------------------------------------------------------------
    // Step 0: RE-AUTHENTICATE.
    //
    // `password` was read from the request body but never checked, so a single
    // live session token was enough to irreversibly destroy an account - its
    // profile, photos, matches, conversations and full message history. An
    // access token is routinely long-lived and frequently left in a shared
    // device's app cache, so it is not proof that the person at the keyboard
    // is the account owner. Deletion is the one irreversible action in the
    // app and needs a fresh factor of proof for exactly that reason.
    //
    // The check is a real password verification, not a presence check: a
    // throwaway ANON-keyed client signs in with the supplied credentials and
    // we confirm the session belongs to `authUserId`. Comparing the returned
    // id is what prevents this from being satisfied by any other account.
    // ------------------------------------------------------------------
    const {data: account} = await supabase.auth.admin.getUserById(authUserId);
    const email = account?.user?.email;

    if (!email) {
      // Phone-only or OAuth-only identities have no password to re-confirm.
      // They cannot satisfy this gate, and account deletion for them has to go
      // through support rather than silently bypass a check we cannot perform.
      return new Response(
        JSON.stringify({
          error: 'This account cannot be deleted here.',
          reason: 'no_password_credential',
          support: 'Contact support to request account deletion.',
        }),
        {status: 409, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    if (!password || typeof password !== 'string') {
      return new Response(
        JSON.stringify({
          error: 'Password confirmation required.',
          reason: 'password_required',
        }),
        {status: 401, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    const verifier = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      {auth: {persistSession: false, autoRefreshToken: false}},
    );

    const {data: verified, error: verifyError} = await verifier.auth.signInWithPassword({
      email,
      password,
    });

    // Sign the throwaway session out unconditionally: it is a real, working
    // session for this account and must not outlive this request.
    await verifier.auth.signOut();

    if (verifyError || verified?.user?.id !== authUserId) {
      // Deliberately vague: confirming which half of the pair was wrong helps
      // someone enumerate registered addresses.
      console.warn(
        `Account deletion re-auth failed for ${authUserId}: ${verifyError?.message ?? 'id mismatch'}`,
      );
      return new Response(
        JSON.stringify({
          error: 'Those credentials did not match this account.',
          reason: 'reauth_failed',
        }),
        {status: 401, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Step 1: Call the secure database function to clean up all user data
    // (profiles, photos, matches, messages, blocks, reports, referrals, etc.)
    const {data: cleanupData, error: cleanupError } = await supabase.rpc(
      'delete_user_account',
      {p_user_id: userId, p_reason: reason},
    );

    if (cleanupError) {
      console.error('Failed to clean up user data:', cleanupError);
      return new Response(
        JSON.stringify({
          success: false,
          error: 'Failed to clean up user data',
        }),
        {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Step 2: Delete storage objects BEFORE the auth identity. The previous
    // order deleted auth first and then did a warn-only, non-recursive,
    // 1000-capped list - any failure or nested folder (e.g. verification
    // selfies) silently orphaned private files of a deleted account.
    try {
      const toRemove: string[] = [];
      const walk = async (prefix: string, depth: number): Promise<void> => {
        if (depth > 6 || toRemove.length >= 5000) return;
        const {data: entries, error: listError} = await supabase.storage
          .from('profile-photos')
          .list(prefix, {limit: 1000});
        if (listError || !entries) return;
        for (const entry of entries) {
          const path = `${prefix}${entry.name}`;
          // Storage list surfaces folders as entries with null id / no
          // metadata; files carry metadata. Recurse into folders.
          if (entry.metadata == null && entry.id == null) {
            await walk(path + '/', depth + 1);
          } else {
            toRemove.push(path);
          }
        }
      };
      await walk(`${userId}/`, 0);
      if (toRemove.length > 0) {
        const {error: removeError} = await supabase.storage
          .from('profile-photos')
          .remove(toRemove);
        if (removeError) {
          console.error('Could not remove all storage objects:', removeError.message);
        }
      }
    } catch (e) {
      console.warn('Could not delete storage files:', e);
    }

    // Step 3: Delete the user from auth.users (requires service role)
    const { error: deleteAuthError } = await supabase.auth.admin.deleteUser(userId);

    if (deleteAuthError) {
      console.error('Failed to delete auth user:', deleteAuthError);
      return new Response(
        JSON.stringify({
          success: false,
          error: 'Failed to delete authentication account',
        }),
        {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Step 4: Invalidate sessions (best effort). signOutAllSessions was
    // removed from newer auth-js typings; calling it unguarded threw a
    // TypeError AFTER the account was already deleted, turning a
    // successful deletion into a 500. Feature-detect instead.
    try {
      const admin = supabase.auth.admin as unknown as {
        signOutAllSessions?: (uid: string) => Promise<{error: unknown}>;
      };
      if (typeof admin.signOutAllSessions === 'function') {
        const {error: revokeError} = await admin.signOutAllSessions(userId);
        if (revokeError) {
          console.warn('Failed to revoke sessions:', revokeError);
        }
      }
    } catch (revokeErr) {
      console.warn('Failed to revoke sessions:', revokeErr);
    }

    return new Response(
      JSON.stringify({
        success: true,
        userId,
        message: 'Account deleted successfully',
        cleanedUp: cleanupData,
      }),
      {status: 200, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  } catch (error) {
    const err = error as Error;
    console.error('Account deletion error:', err);
    return new Response(
      JSON.stringify({
        success: false,
        error: 'Unexpected error during account deletion',
      }),
      {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  }
});
