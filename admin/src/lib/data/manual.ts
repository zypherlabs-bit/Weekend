import 'server-only';
import { dataPath, readJsonFile, writeJsonFile } from './store';
import { policy } from '@/lib/config';
import type { ManualVerificationRecord } from '@/lib/types';

type ManualStore = Record<string, ManualVerificationRecord>;

const FILE = () => dataPath('manual-verifications.json');

export async function loadManualVerifications(): Promise<ManualStore> {
  const store = await readJsonFile<ManualStore>(FILE(), {});
  const now = Date.now();
  return Object.fromEntries(
    Object.entries(store).filter(([, record]) => {
      if (!record?.verifiedAt) return false;
      if (record.expiresAt && new Date(record.expiresAt).getTime() < now) return false;
      return true;
    }),
  );
}

export async function setManualVerification(record: ManualVerificationRecord): Promise<void> {
  const store = await readJsonFile<ManualStore>(FILE(), {});
  const expiresAt =
    record.expiresAt ??
    new Date(
      Date.now() + policy.manualVerificationMaxAgeDays * 24 * 60 * 60 * 1000,
    ).toISOString();
  store[record.checkId] = { ...record, expiresAt };
  await writeJsonFile(FILE(), store);
}

export async function clearManualVerification(checkId: string): Promise<void> {
  const store = await readJsonFile<ManualStore>(FILE(), {});
  delete store[checkId];
  await writeJsonFile(FILE(), store);
}
