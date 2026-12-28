import 'server-only';
import path from 'node:path';

export interface AdminAccountEnv {
  email: string;
  name: string;
  role: 'viewer' | 'admin' | 'owner';
  passwordHash: string;
  totpSecret: string;
}

export interface AdminEnv {
  sessionSecret: string | null;
  accounts: AdminAccountEnv[];
  dataDir: string;
  githubToken: string | null;
  githubRepo: string;
  supabaseUrl: string | null;
  supabaseAnonKey: string | null;
  allowGitActions: boolean;
  isProduction: boolean;
  siteUrl: string | null;
}

const ROLES = new Set(['viewer', 'admin', 'owner']);

function role(value: string | undefined, fallback: 'viewer' | 'admin' | 'owner' = 'viewer') {
  if (value && ROLES.has(value)) return value as 'viewer' | 'admin' | 'owner';
  return fallback;
}

function parseExtraAccounts(raw: string | undefined): AdminAccountEnv[] {
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw) as unknown;
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter((entry): entry is Record<string, unknown> => !!entry && typeof entry === 'object')
      .map((entry) => ({
        email: String(entry.email ?? '').trim().toLowerCase(),
        name: String(entry.name ?? '').trim(),
        role: role(typeof entry.role === 'string' ? entry.role : undefined),
        passwordHash: String(entry.passwordHash ?? ''),
        totpSecret: String(entry.totpSecret ?? ''),
      }))
      .filter((entry) => entry.email && entry.passwordHash && entry.totpSecret);
  } catch {
    return [];
  }
}

export function getAdminEnv(): AdminEnv {
  const primaryEmail = process.env.ADMIN_EMAIL?.trim().toLowerCase() ?? '';
  const primary: AdminAccountEnv[] = primaryEmail
    ? [
        {
          email: primaryEmail,
          name: process.env.ADMIN_NAME?.trim() || 'Release Owner',
          role: role(process.env.ADMIN_ROLE, 'owner'),
          passwordHash: process.env.ADMIN_PASSWORD_HASH?.trim() ?? '',
          totpSecret: process.env.ADMIN_TOTP_SECRET?.trim() ?? '',
        },
      ]
    : [];

  const accounts = [...primary, ...parseExtraAccounts(process.env.ADMIN_ACCOUNTS_JSON)].filter(
    (account, index, all) => all.findIndex((candidate) => candidate.email === account.email) === index,
  );

  return {
    sessionSecret: process.env.ADMIN_SESSION_SECRET?.trim() || null,
    accounts,
    // ADMIN_DATA_DIR is a runtime deployment setting, so this path cannot be
    // statically traced at build time. The opt-out below keeps Turbopack from
    // tracing the whole project; the path is still resolved at runtime.
    dataDir: path.resolve(
      /* turbopackIgnore: true */ process.env.ADMIN_DATA_DIR ||
        path.join(process.cwd(), '.data'),
    ),
    githubToken: process.env.GITHUB_TOKEN?.trim() || null,
    githubRepo: process.env.GITHUB_REPO?.trim() || 'zypherlabs-bit/Weekend',
    supabaseUrl: process.env.SUPABASE_URL?.trim().replace(/\/$/, '') || null,
    supabaseAnonKey: process.env.SUPABASE_ANON_KEY?.trim() || null,
    allowGitActions: process.env.ADMIN_ALLOW_GIT_ACTIONS === 'true',
    isProduction: process.env.NODE_ENV === 'production',
    siteUrl: process.env.ADMIN_SITE_URL?.trim().replace(/\/$/, '') || null,
  };
}

export function getAuthConfigurationStatus() {
  const env = getAdminEnv();
  const accountsWithMfa = env.accounts.filter((account) => !!account.totpSecret);
  return {
    sessionSecretConfigured: !!env.sessionSecret && env.sessionSecret.length >= 32,
    accountsConfigured: env.accounts.length > 0,
    allAccountsHaveMfa: env.accounts.length > 0 && accountsWithMfa.length === env.accounts.length,
    accountCount: env.accounts.length,
    roles: env.accounts.map((account) => ({ email: account.email, name: account.name, role: account.role })),
  };
}
