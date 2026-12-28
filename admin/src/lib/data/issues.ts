import 'server-only';
import { randomUUID } from 'node:crypto';
import { dataPath, readJsonFile, writeJsonFile } from './store';
import type { Issue, IssuePriority, IssueSeverity, IssueStatus } from '@/lib/types';

const FILE = () => dataPath('issues.json');

export async function loadIssues(): Promise<Issue[]> {
  const issues = await readJsonFile<Issue[]>(FILE(), []);
  return issues.sort((a, b) => b.updatedAt.localeCompare(a.updatedAt));
}

export async function createIssue(
  input: Omit<Issue, 'id' | 'createdAt' | 'updatedAt'>,
): Promise<Issue> {
  const now = new Date().toISOString();
  const issue: Issue = {
    ...input,
    id: `ISS-${randomUUID().slice(0, 8).toUpperCase()}`,
    createdAt: now,
    updatedAt: now,
  };
  const issues = await readJsonFile<Issue[]>(FILE(), []);
  issues.push(issue);
  await writeJsonFile(FILE(), issues);
  return issue;
}

export async function updateIssue(
  id: string,
  patch: Partial<
    Pick<
      Issue,
      | 'title'
      | 'description'
      | 'priority'
      | 'severity'
      | 'assignedTo'
      | 'status'
      | 'reproductionSteps'
      | 'fixDescription'
      | 'verificationEvidence'
      | 'component'
      | 'githubUrl'
    >
  >,
): Promise<Issue | null> {
  const issues = await readJsonFile<Issue[]>(FILE(), []);
  const index = issues.findIndex((issue) => issue.id === id);
  if (index < 0) return null;
  const updated: Issue = {
    ...issues[index],
    ...patch,
    updatedAt: new Date().toISOString(),
  };
  issues[index] = updated;
  await writeJsonFile(FILE(), issues);
  return updated;
}
