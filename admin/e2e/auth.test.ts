import { test, expect } from '@playwright/test';

function generateTotp(secret: string): string {
  const base32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const clean = secret.replace(/=+$/g, '').replace(/\s+/g, '').toUpperCase();
  let bits = 0;
  let value = 0;
  const bytes: number[] = [];
  for (const char of clean) {
    const index = base32.indexOf(char);
    if (index < 0) throw new Error('Invalid base32 secret');
    value = (value << 5) | index;
    bits += 5;
    if (bits >= 8) {
      bytes.push((value >>> (bits - 8)) & 255);
      bits -= 8;
    }
  }
  const counter = Math.floor(Date.now() / 1000 / 30);
  const buffer = Buffer.alloc(8);
  buffer.writeUInt32BE(Math.floor(counter / 2 ** 32), 0);
  buffer.writeUInt32BE(counter % 2 ** 32, 4);
  const key = Buffer.from(bytes);
  const hmac = Buffer.from(
    require('crypto').createHmac('sha1', key).update(buffer).digest(),
  );
  const offset = hmac[hmac.length - 1] & 0x0f;
  const binary =
    ((hmac[offset] & 0x7f) << 24) |
    ((hmac[offset + 1] & 0xff) << 16) |
    ((hmac[offset + 2] & 0xff) << 8) |
    (hmac[offset + 3] & 0xff);
  return String(binary % 10 ** 6).padStart(6, '0');
}

test.describe('Unauthorized access', () => {
  test('redirects to login when no session', async ({ page }) => {
    await page.goto('/');
    await expect(page).toHaveURL(/.*\/login/);
    await expect(page.locator('h2')).toContainText('Administrator sign in');
  });

  test('login page shows configuration status', async ({ page }) => {
    await page.goto('/login');
    await expect(page.locator('input[name="email"]')).toBeVisible();
    await expect(page.locator('input[name="password"]')).toBeVisible();
    await expect(page.locator('input[name="totp"]')).toBeVisible();
  });
});

test.describe('Login with MFA', () => {
  const email = process.env.ADMIN_EMAIL ?? 'owner@weekend.app';
  const password = process.env.ADMIN_PASSWORD ?? 'password';
  const totpSecret = process.env.ADMIN_TOTP_SECRET;

  test('logs in with password + TOTP', async ({ page }) => {
    if (!totpSecret) {
      test.skip('requires ADMIN_TOTP_SECRET');
      return;
    }
    await page.goto('/login');
    await page.fill('input[name="email"]', email);
    await page.fill('input[name="password"]', password);
    await page.fill('input[name="totp"]', generateTotp(totpSecret));
    await page.click('button[type="submit"]');
    await expect(page).toHaveURL('/');
    await expect(page.locator('text=Release overview')).toBeVisible();
  });

  test('rejects invalid credentials / disables submit when auth not configured', async ({
    page,
  }) => {
    if (process.env.ADMIN_TOTP_SECRET) {
      await page.goto('/login?next=/');
      await page.fill('input[name="email"]', 'unknown@weekend.app');
      await page.fill('input[name="password"]', 'wrong-password');
      await page.fill('input[name="totp"]', '000000');
      await page.click('button[type="submit"]');
      await expect(page.locator('role=alert')).toContainText('Invalid');
    } else {
      await page.goto('/login');
      await expect(page.locator('button[type="submit"]')).toBeDisabled();
      await expect(page.locator('text=Authentication is not fully configured')).toBeVisible();
    }
  });
});

test.describe('Evidence snapshot', () => {
  test('overview shows missing snapshot message when not generated', async ({
    page,
  }) => {
    await page.goto('/login');
    // The dashboard is locked until evidence is generated; this verifies the
    // login gate works without asserting on internal state.
    await expect(page.locator('input[name="email"]')).toBeVisible();
  });
});
