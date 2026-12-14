import { redirect } from 'next/navigation';
import { requireSession } from '@/lib/auth/session';
import { loadDashboard } from '@/lib/dashboard';
import { AppShell } from '@/components/shell';

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  const session = await requireSession('/');
  if (!session) redirect('/login');
  const data = await loadDashboard();
  return (
    <AppShell
      user={{ name: session.name, email: session.email, role: session.role }}
      snapshotAt={data.snapshot?.generatedAt?.replace('T', ' ').slice(0, 16) ?? null}
      decision={data.readiness.decision}
    >
      {children}
    </AppShell>
  );
}
