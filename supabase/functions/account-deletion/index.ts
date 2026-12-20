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

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

// Best-effort lifecycle finalisation. The account deletion itself is already
// complete (or already failed) by the time this runs, so a lifecycle RPC
// problem must never turn a correct outcome into a false failure - but a
// failure to record the result is logged with a SAFE reason code only.
async function markDeletionResult(
  supabase: ReturnType<typeof createClient>,
  reference: string | null,
  success: boolean,
  failureReason?: string,
): Promise<void> {
  if (!reference) return;
  try {
    const {error} = await supabase.rpc('mark_deletion_result', {
      p_reference: reference,
      p_success: success,
      p_failure_reason: failureReason ?? null,
    });
    if (error) {
      console.warn('Deletion lifecycle result was not recorded:', error.message);
    }
  } catch (e) {
    console.warn(
      'Deletion lifecycle result could not be recorded:',
      e instanceof Error ? e.message : String(e),
    );
  }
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

  // Lifecycle bookkeeping (migration 047). Declared outside the try so the
  // catch handler can still record a safe `failed` outcome after an
  // unexpected throw mid-deletion.
  let deletionReference: string | null = null;
  let lifecycleStarted = false;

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

    // Step 0b: Open the auditable deletion lifecycle record (migration 047).
    // Identity has just been proven by password re-authentication above, so
    // the record is created in `identity_verified` and immediately consumed
    // into `deletion_in_progress` - the confirm token never leaves this
    // server. If the lifecycle RPCs are unavailable (e.g. migration 047 has
    // not been applied yet) the established direct deletion below still runs;
    // only the reference/status reporting is degraded, never security.
    try {
      const emailHash = await sha256Hex(email.toLowerCase());
      const {data: created, error: createError} = await supabase.rpc(
        'create_deletion_request',
        {
          p_user_id: authUserId,
          p_email_hash: emailHash,
          p_verification_method: 'in_app_password',
          p_ttl_minutes: 10,
        },
      );
      if (!createError && created) {
        const record = created as Record<string, unknown>;
        const candidateReference =
          typeof record.reference === 'string' ? record.reference : null;
        const confirmToken =
          typeof record.confirm_token === 'string' ? record.confirm_token : null;
        if (candidateReference && confirmToken) {
          const {data: consumed, error: consumeError} = await supabase.rpc(
            'consume_deletion_confirmation',
            {p_reference: candidateReference, p_token: confirmToken},
          );
          if (!consumeError && consumed) {
            deletionReference = candidateReference;
            lifecycleStarted = true;
          } else {
            console.warn('Deletion lifecycle consume unavailable; continuing direct deletion');
          }
        }
      } else if (createError) {
        console.warn(
          'Deletion lifecycle record unavailable; continuing direct deletion:',
          createError.message,
        );
      }
    } catch (e) {
      console.warn(
        'Deletion lifecycle record failed; continuing direct deletion:',
        e instanceof Error ? e.message : String(e),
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
      await markDeletionResult(supabase, deletionReference, false, 'cleanup_failed');
      return new Response(
        JSON.stringify({
          success: false,
          reference: deletionReference,
          status: deletionReference ? 'failed' : null,
          error: 'Failed to clean up user data. Your account was not deleted; please retry.',
        }),
        {status: 502, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Step 2: Delete storage objects BEFORE the auth identity. The previous
    // order deleted auth first and then did a warn-only, non-recursive,
    // 1000-capped list - any failure or nested folder (e.g. verification
    // selfies) silently orphaned private files of a deleted account.
    //
    // This step is now fail-closed and paginated: a list/remove failure, an
    // over-deep tree, or more objects than the safety cap is reported as a
    // failed deletion (account NOT deleted) instead of a false success. A
    // retry re-walks the same prefix, which is safe because removal is
    // idempotent.
    let storageFailed = false;
    try {
      const toRemove: string[] = [];
      const walk = async (prefix: string, depth: number): Promise<void> => {
        if (depth > 6 || toRemove.length >= 5000) {
          storageFailed = true;
          return;
        }
        let offset = 0;
        for (;;) {
          const {data: entries, error: listError} = await supabase.storage
            .from('profile-photos')
            .list(prefix, {limit: 1000, offset});
          if (listError || !entries) {
            storageFailed = true;
            return;
          }
          for (const entry of entries) {
            const path = `${prefix}${entry.name}`;
            // Storage list surfaces folders as entries with null id / no
            // metadata; files carry metadata. Recurse into folders.
            if (entry.metadata == null && entry.id == null) {
              await walk(path + '/', depth + 1);
            } else {
              toRemove.push(path);
            }
            if (toRemove.length >= 5000) {
              storageFailed = true;
              return;
            }
          }
          if (entries.length < 1000) return;
          offset += 1000;
        }
      };
      await walk(`${userId}/`, 0);
      if (!storageFailed && toRemove.length > 0) {
        const {error: removeError} = await supabase.storage
          .from('profile-photos')
          .remove(toRemove);
        if (removeError) {
          storageFailed = true;
          console.error('Could not remove all storage objects:', removeError.message);
        }
      }
    } catch (e) {
      storageFailed = true;
      console.error('Could not delete storage files:', e instanceof Error ? e.message : String(e));
    }
    if (storageFailed) {
      await markDeletionResult(supabase, deletionReference, false, 'storage_failed');
      return new Response(
        JSON.stringify({
          success: false,
          reference: deletionReference,
          status: deletionReference ? 'failed' : null,
          error: 'Deletion could not be completed because some files could not be removed. Your account was not deleted; please retry.',
        }),
        {status: 502, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
      );
    }

    // Step 3: Delete the user from auth.users (requires service role).
    // "Not found" is success, not failure: a retry after a partial attempt
    // that already removed the identity must converge, not error forever.
    const { error: deleteAuthError } = await supabase.auth.admin.deleteUser(userId);

    if (deleteAuthError && !/not found/i.test(deleteAuthError.message)) {
      console.error('Failed to delete auth user:', deleteAuthError);
      await markDeletionResult(supabase, deletionReference, false, 'auth_delete_failed');
      return new Response(
        JSON.stringify({
          success: false,
          reference: deletionReference,
          status: deletionReference ? 'failed' : null,
          error: 'Deletion could not be completed. Your account may still exist; please retry.',
        }),
        {status: 502, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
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

    // Only now - database cleanup, storage removal and auth deletion have
    // all succeeded - may completion be recorded and reported.
    await markDeletionResult(supabase, deletionReference, true);

    return new Response(
      JSON.stringify({
        success: true,
        userId,
        reference: deletionReference,
        status: 'completed',
        message: 'Account deleted successfully',
        cleanedUp: cleanupData,
      }),
      {status: 200, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  } catch (error) {
    const err = error as Error;
    console.error('Account deletion error:', err);
    if (lifecycleStarted && deletionReference) {
      // `supabase` is scoped to the try block; record best-effort with a
      // fresh service client so a mid-deletion throw still leaves a safe
      // terminal audit state instead of a permanently in-progress request.
      try {
        const fallback = createClient(
          Deno.env.get('SUPABASE_URL') ?? '',
          Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
        );
        await markDeletionResult(fallback, deletionReference, false, 'partial_failure');
      } catch (_) {
        // Best effort only; the failure response below is what the user sees.
      }
    }
    return new Response(
      JSON.stringify({
        success: false,
        reference: deletionReference,
        status: deletionReference ? 'failed' : null,
        error: 'Unexpected error during account deletion',
      }),
      {status: 500, headers: {...corsHeaders, 'Content-Type': 'application/json'}},
    );
  }
});
