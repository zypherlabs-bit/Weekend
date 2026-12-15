/**
 * Pure request-security helpers (no Next.js imports, unit-testable).
 */

/**
 * Only canonical GitHub web URLs may be stored/linked as an issue's PR link.
 * Zod's `.url()` accepts any scheme, so `javascript:alert(1)` or a `data:`
 * URL passed validation and rendered verbatim as an href in the admin
 * origin - a stored-XSS primitive against any admin who clicked it.
 */
const GITHUB_URL_PATTERN =
  /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+(?:\/(?:pull|issues|commit)\/[A-Za-z0-9_.-]+\/?)?$/;

export function isAllowedGithubUrl(value: string): boolean {
  return GITHUB_URL_PATTERN.test(value);
}

/**
 * Client IP for rate-limiting and auditing.
 *
 * `x-forwarded-for` is trusted ONLY when the deployment explicitly says a
 * trusted proxy strips/overwrites it (ADMIN_TRUST_PROXY_HEADERS=true).
 * Otherwise a directly reachable deployment would let any client rotate
 * spoofed XFF values and bypass the login lockout entirely (the previous
 * behaviour), as well as poison audit-log IPs.
 */
export function trustedClientIp(
  headersLike: { get(name: string): string | null },
  env: Record<string, string | undefined> = process.env,
): string {
  if (env.ADMIN_TRUST_PROXY_HEADERS === 'true') {
    const forwarded = headersLike.get('x-forwarded-for')?.split(',')[0]?.trim();
    if (forwarded) return forwarded;
  }
  return headersLike.get('x-real-ip')?.trim() || 'local';
}
