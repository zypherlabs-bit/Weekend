/* Weekend public account-deletion page configuration.
 *
 * PUBLIC VALUES ONLY. This file is served to every visitor. It contains no
 * service-role key, no password, no token and no private configuration.
 * The endpoint verifies identity server-side (password re-authentication via
 * Supabase Auth) and performs every privileged deletion step server-side.
 *
 * Owner action: if the deployment domain/project changes, update the single
 * constant below. Keep it on HTTPS.
 */
window.WEEKEND_DELETION_ENDPOINT =
  'https://ocypgybqfushqfzisnvs.supabase.co/functions/v1/account-deletion-web';
