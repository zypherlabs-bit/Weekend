import { describe, expect, it } from 'vitest';
import { isAllowedGithubUrl, trustedClientIp } from './request-security';

describe('isAllowedGithubUrl', () => {
  it('accepts canonical github.com repo/pull/issue/commit URLs', () => {
    expect(isAllowedGithubUrl('https://github.com/zypherlabs-bit/Weekend')).toBe(true);
    expect(isAllowedGithubUrl('https://github.com/zypherlabs-bit/Weekend/pull/7')).toBe(true);
    expect(isAllowedGithubUrl('https://github.com/zypherlabs-bit/Weekend/issues/12')).toBe(true);
    expect(isAllowedGithubUrl('https://github.com/a/b/commit/abc123')).toBe(true);
  });

  it('REGRESSION: rejects javascript:/data: and non-github schemes', () => {
    expect(isAllowedGithubUrl('javascript:alert(1)')).toBe(false);
    expect(isAllowedGithubUrl('data:text/html,<script>1</script>')).toBe(false);
    expect(isAllowedGithubUrl('http://github.com/a/b/pull/1')).toBe(false);
    expect(isAllowedGithubUrl('https://evil.example/a/b/pull/1')).toBe(false);
    expect(isAllowedGithubUrl('https://github.com@evil.example/a/b')).toBe(false);
    expect(isAllowedGithubUrl('//github.com/a/b')).toBe(false);
  });
});

describe('trustedClientIp', () => {
  const headers = (map: Record<string, string>) => ({
    get: (name: string) => map[name.toLowerCase()] ?? null,
  });

  it('ignores spoofable x-forwarded-for unless explicitly trusted', () => {
    const h = headers({ 'x-forwarded-for': '1.2.3.4, 5.6.7.8' });
    expect(trustedClientIp(h, {})).toBe('local');
    expect(trustedClientIp(h, { ADMIN_TRUST_PROXY_HEADERS: 'true' })).toBe('1.2.3.4');
  });

  it('falls back to x-real-ip when present', () => {
    const h = headers({ 'x-real-ip': '9.9.9.9' });
    expect(trustedClientIp(h, {})).toBe('9.9.9.9');
  });
});
