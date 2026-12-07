import 'server-only';
import { dataPath, readJsonFile, writeJsonFile } from './store';

export interface ReleaseSignature {
  id: string;
  version: string;
  decision: 'GO' | 'NO-GO';
  note: string;
  signedBy: string;
  role: 'admin' | 'owner';
  createdAt: string;
  evidenceGeneratedAt: string | null;
  counts: Record<string, number>;
}

export interface ReleaseState {
  frozen: boolean;
  frozenReason: string | null;
  frozenBy: string | null;
  frozenAt: string | null;
  signatures: ReleaseSignature[];
}

const FILE = () => dataPath('release-state.json');
const DEFAULT: ReleaseState = {
  frozen: false,
  frozenReason: null,
  frozenBy: null,
  frozenAt: null,
  signatures: [],
};

export async function getReleaseState(): Promise<ReleaseState> {
  const state = await readJsonFile<ReleaseState>(FILE(), DEFAULT);
  return {
    ...DEFAULT,
    ...state,
    signatures: (state.signatures ?? []).sort((a, b) => b.createdAt.localeCompare(a.createdAt)),
  };
}

export async function signRelease(input: {
  version: string;
  decision: 'GO' | 'NO-GO';
  note: string;
  signedBy: string;
  role: 'admin' | 'owner';
  evidenceGeneratedAt: string | null;
  counts: Record<string, number>;
}): Promise<ReleaseSignature> {
  const state = await getReleaseState();
  const signature: ReleaseSignature = {
    id: `SIG-${Date.now().toString(36).toUpperCase()}`,
    version: input.version,
    decision: input.decision,
    note: input.note,
    signedBy: input.signedBy,
    role: input.role,
    createdAt: new Date().toISOString(),
    evidenceGeneratedAt: input.evidenceGeneratedAt,
    counts: input.counts,
  };
  state.signatures.unshift(signature);
  state.signatures = state.signatures.slice(0, 100);
  await writeJsonFile(FILE(), state);
  return signature;
}

export async function setReleaseFreeze(input: {
  frozen: boolean;
  reason: string;
  actor: string;
}): Promise<ReleaseState> {
  const state = await getReleaseState();
  state.frozen = input.frozen;
  state.frozenReason = input.frozen ? input.reason : null;
  state.frozenBy = input.frozen ? input.actor : null;
  state.frozenAt = input.frozen ? new Date().toISOString() : null;
  await writeJsonFile(FILE(), state);
  return state;
}
