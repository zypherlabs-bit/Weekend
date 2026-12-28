'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { requireRole, AuthorizationError } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { recordAudit } from '@/lib/data/audit';
import { createIssue, updateIssue } from '@/lib/data/issues';
import { setManualVerification, clearManualVerification } from '@/lib/data/manual';
import { startJob } from '@/lib/data/jobs';
import { setReleaseFreeze, signRelease } from '@/lib/data/releases';
import { generateReport, type ReportType } from '@/lib/reports';
import { loadManualVerifications } from '@/lib/data/manual';
import { isAllowedGithubUrl } from '@/lib/request-security';

/** Record a denied authorization attempt: the most security-relevant audit
 * events are the ones that never reached the mutation. Best-effort. */
async function auditDenied(action: string, target: string, error: AuthorizationError) {
  await recordAudit({
    actor: 'unknown',
    role: 'viewer',
    action,
    target,
    outcome: 'denied',
    detail: `${error.code}: requires role ${error.required}.`,
  });
}
import type { CheckStatus, IssuePriority, IssueSeverity, IssueStatus } from '@/lib/types';

export interface ActionResult {
  ok: boolean;
  message: string;
}

const manualSchema = z.object({
  checkId: z.string().min(1).max(80),
  status: z.enum(['PASS', 'FAIL', 'BLOCKED', 'ACCEPTED_RISK']),
  evidence: z.string().min(10).max(2000),
  notes: z.string().min(5).max(2000),
});

export async function recordManualVerificationAction(
  _prev: ActionResult | null,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('admin');
    const parsed = manualSchema.safeParse({
      checkId: formData.get('checkId'),
      status: formData.get('status'),
      evidence: formData.get('evidence'),
      notes: formData.get('notes'),
    });
    if (!parsed.success) {
      return { ok: false, message: 'Provide the verification evidence and notes (minimum lengths apply).' };
    }
    const data = await loadDashboard();
    const check = data.readiness.checks.find((entry) => entry.id === parsed.data.checkId);
    if (!check) return { ok: false, message: 'Unknown readiness check.' };
    if (!check.manualVerification) {
      return {
        ok: false,
        message: 'This check is derived from machine evidence and cannot be manually overridden.',
      };
    }
    await setManualVerification({
      checkId: parsed.data.checkId,
      status: parsed.data.status,
      verifiedAt: new Date().toISOString(),
      verifiedBy: session.email,
      evidence: parsed.data.evidence,
      notes: parsed.data.notes,
    });
    const audited = await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'readiness.manual_verification.recorded',
      target: check.title,
      outcome: 'success',
      detail: `${parsed.data.status}: ${parsed.data.notes}`,
    });
    if (!audited) {
      return { ok: false, message: 'The verification was applied but could NOT be written to the audit log (persistence failure). Escalate immediately; treat this change as unaudited.' };
    }
    revalidatePath('/readiness');
    revalidatePath('/');
    return { ok: true, message: `Recorded ${parsed.data.status} for "${check.title}".` };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('readiness.manual_verification.denied', 'readiness check', error);
      return { ok: false, message: 'Your role cannot record manual verification.' };
    }
    return { ok: false, message: `Verification was not recorded: ${(error as Error).message}` };
  }
}

export async function clearManualVerificationAction(formData: FormData): Promise<void> {
  let session;
  try {
    session = await requireRole('admin');
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('readiness.manual_verification.cleared.denied', 'readiness check', error);
      return;
    }
    throw error;
  }
  const checkId = String(formData.get('checkId') ?? '');
  if (!checkId) return;
  await clearManualVerification(checkId);
  await recordAudit({
    actor: session.email,
    role: session.role,
    action: 'readiness.manual_verification.cleared',
    target: checkId,
    outcome: 'success',
    detail: 'Manual record removed; the machine evidence now applies again.',
  });
  revalidatePath('/readiness');
  revalidatePath('/');
}

const issueCreateSchema = z.object({
  title: z.string().min(4).max(200),
  description: z.string().min(10).max(4000),
  priority: z.enum(['P0', 'P1', 'P2', 'P3']),
  severity: z.enum(['critical', 'high', 'medium', 'low', 'info']),
  component: z.string().min(1).max(120),
  assignedTo: z.string().min(1).max(120),
  reproductionSteps: z.string().max(4000).default(''),
  source: z.string().max(200).default('Manual triage'),
  affectedVersion: z.string().max(60).default(''),
});

export async function createIssueAction(
  _prev: ActionResult | null,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('admin');
    const parsed = issueCreateSchema.safeParse({
      title: formData.get('title'),
      description: formData.get('description'),
      priority: formData.get('priority'),
      severity: formData.get('severity'),
      component: formData.get('component'),
      assignedTo: formData.get('assignedTo'),
      reproductionSteps: formData.get('reproductionSteps') ?? '',
      source: formData.get('source') ?? 'Manual triage',
      affectedVersion: formData.get('affectedVersion') ?? '',
    });
    if (!parsed.success) {
      return { ok: false, message: 'Complete the title, description and ownership fields.' };
    }
    const issue = await createIssue({
      ...parsed.data,
      status: 'OPEN',
      fixDescription: '',
      verificationEvidence: '',
      createdBy: session.email,
    });
    await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'issue.created',
      target: issue.id,
      outcome: 'success',
      detail: issue.title,
    });
    revalidatePath('/issues');
    return { ok: true, message: `Created ${issue.id}.` };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('issue.create.denied', 'issues', error);
      return { ok: false, message: 'Your role cannot create issues.' };
    }
    return { ok: false, message: `Issue was not created: ${(error as Error).message}` };
  }
}

const issueUpdateSchema = z.object({
  id: z.string().min(1),
  status: z.enum([
    'OPEN',
    'INVESTIGATING',
    'FIX_IN_PROGRESS',
    'FIXED',
    'AWAITING_VERIFICATION',
    'VERIFIED',
    'ACCEPTED_RISK',
  ]),
  assignedTo: z.string().max(120).optional(),
  fixDescription: z.string().max(4000).optional(),
  verificationEvidence: z.string().max(4000).optional(),
  // Zod .url() accepts javascript:/data: schemes; only canonical
  // https://github.com/... URLs may be stored (stored-XSS fix, A1).
  githubUrl: z
    .string()
    .max(300)
    .refine((v) => v === '' || isAllowedGithubUrl(v), 'Only https://github.com/ URLs are allowed.')
    .optional()
    .or(z.literal('')),
});

export async function updateIssueAction(
  _prev: ActionResult | null,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('admin');
    const parsed = issueUpdateSchema.safeParse({
      id: formData.get('id'),
      status: formData.get('status'),
      assignedTo: formData.get('assignedTo') ?? undefined,
      fixDescription: formData.get('fixDescription') ?? undefined,
      verificationEvidence: formData.get('verificationEvidence') ?? undefined,
      githubUrl: formData.get('githubUrl') ?? undefined,
    });
    if (!parsed.success) {
      return { ok: false, message: 'Check the status, evidence and GitHub URL fields.' };
    }
    const updated = await updateIssue(parsed.data.id, {
      status: parsed.data.status as IssueStatus,
      assignedTo: parsed.data.assignedTo,
      fixDescription: parsed.data.fixDescription,
      verificationEvidence: parsed.data.verificationEvidence,
      githubUrl: parsed.data.githubUrl || undefined,
    });
    if (!updated) return { ok: false, message: 'Issue not found.' };
    await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'issue.updated',
      target: updated.id,
      outcome: 'success',
      detail: `Status ${updated.status}; ${updated.verificationEvidence || 'no verification evidence supplied'}.`,
    });
    revalidatePath('/issues');
    return { ok: true, message: `Updated ${updated.id}.` };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('issue.update.denied', 'issues', error);
      return { ok: false, message: 'Your role cannot update issues.' };
    }
    return { ok: false, message: `Issue was not updated: ${(error as Error).message}` };
  }
}

export async function startJobAction(formData: FormData): Promise<void> {
  let session;
  try {
    session = await requireRole('admin');
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('job.start.denied', String(formData.get('kind') ?? ''), error);
    }
    return;
  }
  const kind = String(formData.get('kind') ?? '');
  if (!['audit', 'flutter-tests', 'python-tests'].includes(kind)) return;
  try {
    const job = await startJob(kind as 'audit' | 'flutter-tests' | 'python-tests', session.email);
    await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'job.started',
      target: job.id,
      outcome: 'success',
      detail: `${kind}: ${job.command}`,
    });
  } catch (error) {
    await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'job.start_failed',
      target: kind,
      outcome: 'failure',
      detail: (error as Error).message,
    });
  }
  revalidatePath('/settings');
  revalidatePath('/');
}

const freezeSchema = z.object({
  reason: z.string().min(5).max(500),
  confirm: z.literal('FREEZE'),
});

export async function freezeReleaseAction(
  _prev: ActionResult | null | undefined,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('owner');
    const parsed = freezeSchema.safeParse({
      reason: formData.get('reason'),
      confirm: formData.get('confirm'),
    });
    if (!parsed.success) {
      return { ok: false, message: 'Type FREEZE and provide a reason to freeze the release.' };
    }
    const state = await setReleaseFreeze({
      frozen: true,
      reason: parsed.data.reason,
      actor: session.email,
    });
    const audited = await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'release.frozen',
      target: 'release gate',
      outcome: 'success',
      detail: parsed.data.reason,
    });
    if (!audited) {
      return { ok: false, message: 'The release was frozen but the action could NOT be written to the audit log (persistence failure). Escalate immediately.' };
    }
    revalidatePath('/releases');
    return { ok: true, message: `Release frozen by ${state.frozenBy}.` };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('release.frozen.denied', 'release gate', error);
      return { ok: false, message: 'Only an owner can freeze a release.' };
    }
    return { ok: false, message: `Release was not frozen: ${(error as Error).message}` };
  }
}

export async function unfreezeReleaseAction(
  _prev: ActionResult | null | undefined,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('owner');
    const reason = String(formData.get('reason') ?? '').trim();
    const confirm = String(formData.get('confirm') ?? '').trim();
    if (reason.length < 5) return { ok: false, message: 'Provide a reason for lifting the freeze.' };
    if (confirm !== 'UNFREEZE') {
      return { ok: false, message: 'Type UNFREEZE to confirm lifting the freeze. The freeze was not lifted.' };
    }
    await setReleaseFreeze({ frozen: false, reason, actor: session.email });
    const audited = await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'release.unfrozen',
      target: 'release gate',
      outcome: 'success',
      detail: reason,
    });
    if (!audited) {
      return { ok: false, message: 'The freeze was lifted but the action could NOT be written to the audit log (persistence failure). Escalate immediately.' };
    }
    revalidatePath('/releases');
    return { ok: true, message: 'Release freeze lifted.' };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('release.unfrozen.denied', 'release gate', error);
      return { ok: false, message: 'Only an owner can lift a release freeze.' };
    }
    return { ok: false, message: `Freeze was not lifted: ${(error as Error).message}` };
  }
}

const signSchema = z.object({
  version: z.string().min(1).max(60),
  decision: z.enum(['GO', 'NO-GO']),
  note: z.string().min(10).max(1000),
  confirm: z.string().min(1).max(60),
});

export async function signReleaseAction(
  _prev: ActionResult | null | undefined,
  formData: FormData,
): Promise<ActionResult> {
  try {
    const session = await requireRole('owner');
    const parsed = signSchema.safeParse({
      version: formData.get('version'),
      decision: formData.get('decision'),
      note: formData.get('note'),
      confirm: formData.get('confirm'),
    });
    if (!parsed.success) {
      return { ok: false, message: 'Complete the decision note and type the version to confirm.' };
    }
    if (parsed.data.confirm.trim() !== parsed.data.version.trim()) {
      return { ok: false, message: 'Confirmation does not match the version. The decision was not recorded.' };
    }
    const data = await loadDashboard();
    if (data.releaseState.frozen) {
      return { ok: false, message: 'The release is frozen. Lift the freeze before recording a release decision.' };
    }
    const signature = await signRelease({
      version: parsed.data.version,
      decision: parsed.data.decision,
      note: parsed.data.note,
      signedBy: session.email,
      role: session.role === 'owner' ? 'owner' : 'admin',
      evidenceGeneratedAt: data.snapshot?.generatedAt ?? null,
      counts: data.readiness.counts,
    });
    const audited = await recordAudit({
      actor: session.email,
      role: session.role,
      action: 'release.decision.recorded',
      target: `${parsed.data.version} / ${parsed.data.decision}`,
      outcome: 'success',
      detail: `${signature.id}: ${parsed.data.note}`,
    });
    if (!audited) {
      return { ok: false, message: 'The decision was recorded but could NOT be written to the audit log (persistence failure). Escalate immediately; treat it as unaudited.' };
    }
    revalidatePath('/releases');
    return {
      ok: true,
      message: `Recorded ${parsed.data.decision} for ${parsed.data.version}. No Play upload or signing operation was performed.`,
    };
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('release.decision.denied', 'release decision', error);
      return { ok: false, message: 'Only an owner can record a release decision.' };
    }
    return { ok: false, message: `Decision was not recorded: ${(error as Error).message}` };
  }
}

export async function generateReportAction(formData: FormData): Promise<void> {
  let session;
  try {
    session = await requireRole('admin');
  } catch (error) {
    if (error instanceof AuthorizationError) {
      await auditDenied('report.generate.denied', String(formData.get('type') ?? ''), error);
      return;
    }
    throw error;
  }
  const type = String(formData.get('type') ?? 'release-readiness') as ReportType;
  const data = await loadDashboard();
  const report = await generateReport({
    type,
    snapshot: data.snapshot,
    readiness: data.readiness,
    issues: data.issues,
    audit: data.audit,
    actor: { email: session.email, name: session.name, role: session.role },
  });
  await recordAudit({
    actor: session.email,
    role: session.role,
    action: 'report.generated',
    target: report.id,
    outcome: 'success',
    detail: `${type}: ${report.decision}`,
  });
  revalidatePath('/reports');
  redirect(`/reports/${report.id}`);
}
