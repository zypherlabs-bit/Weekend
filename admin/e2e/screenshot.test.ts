import { test, expect, type BrowserContext } from '@playwright/test';
import { SignJWT } from 'jose';

test.setTimeout(120000);

const BASE = 'http://localhost:3000';
const SESSION_SECRET = 'K3jwGlMPIj-znUSCnWPund4KdDpXBalzsE_vQkGe3gp7DBZj4j-C151Xs2FuQpoy';

const DASHBOARD_PAGES = [
  { name: '02-overview', path: '/' },
  { name: '03-readiness', path: '/readiness' },
  { name: '04-builds', path: '/builds' },
  { name: '05-tests', path: '/tests' },
  { name: '06-security', path: '/security' },
  { name: '07-play-compliance', path: '/play-compliance' },
  { name: '08-performance', path: '/performance' },
  { name: '09-issues', path: '/issues' },
  { name: '10-reports', path: '/reports' },
  { name: '11-settings', path: '/settings' },
];

async function setSessionCookie(context: BrowserContext) {
  const token = await new SignJWT({
    email: 'owner@weekend.app',
    name: 'Release Owner',
    role: 'owner',
    amr: ['pwd', 'totp'],
  })
    .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
    .setSubject('owner@weekend.app')
    .setJti('screenshot-session')
    .setIssuedAt()
    .setExpirationTime('8h')
    .sign(new TextEncoder().encode(SESSION_SECRET));

  await context.addCookies([{
    name: 'weekend_admin_session',
    value: token,
    domain: 'localhost',
    path: '/',
    httpOnly: true,
    secure: false,
    sameSite: 'Lax',
  }]);
}

test('screenshot login page', async ({ browser }) => {
  const context = await browser.newContext();
  const page = await context.newPage();
  const fs = require('fs');
  fs.mkdirSync('docs/screenshots/admin', { recursive: true });
  await page.goto(BASE + '/login');
  await page.waitForLoadState('domcontentloaded');
  await page.screenshot({ path: 'docs/screenshots/admin/01-login.png', fullPage: true });
  await context.close();
});

test('screenshot dashboard pages', async ({ browser }) => {
  const context = await browser.newContext();
  await setSessionCookie(context);
  const page = await context.newPage();
  const fs = require('fs');
  fs.mkdirSync('docs/screenshots/admin', { recursive: true });
  for (const p of DASHBOARD_PAGES) {
    await page.goto(BASE + p.path, { waitUntil: 'domcontentloaded' });
    await page.waitForTimeout(1500);
    await page.screenshot({ path: `docs/screenshots/admin/${p.name}.png`, fullPage: true });
    console.log(`Screenshot: ${p.name}`);
  }
  await context.close();
});
