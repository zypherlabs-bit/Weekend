import 'server-only';
import { getAdminEnv } from '@/lib/env';
import { verifyPassword } from './crypto';

export interface AdminAccount {
  email: string;
  name: string;
  role: 'viewer' | 'admin' | 'owner';
  passwordHash: string;
  totpSecret: string;
}

export function listAccounts(): AdminAccount[] {
  return getAdminEnv().accounts;
}

export function findAccount(email: string): AdminAccount | null {
  const normalized = email.trim().toLowerCase();
  return listAccounts().find((account) => account.email === normalized) ?? null;
}

export function authenticateCredentials(email: string, password: string): AdminAccount | null {
  const account = findAccount(email);
  if (!account) return null;
  if (!account.passwordHash) return null;
  return verifyPassword(password, account.passwordHash) ? account : null;
}
