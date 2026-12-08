import type { Metadata } from 'next';
import { redirect } from 'next/navigation';
import Link from 'next/link';
import { AlertTriangle, CheckCircle2, ShieldCheck } from 'lucide-react';
import { readSession } from '@/lib/auth/session';
import { getAuthConfigurationStatus } from '@/lib/env';
import { loadSnapshot } from '@/lib/evidence';
import { LoginForm } from './login-form';

export const metadata: Metadata = {
  title: 'Sign in',
};

export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ next?: string }>;
}) {
  const session = await readSession();
  if (session) redirect('/');
  const params = await searchParams;
  const auth = getAuthConfigurationStatus();
  const { snapshot, generatedAt } = await loadSnapshot();
  const configured = auth.sessionSecretConfigured && auth.accountsConfigured && auth.allAccountsHaveMfa;

  return (
    <main className="relative grid min-h-screen lg:grid-cols-[1.05fr_0.95fr]">
      <section className="relative hidden flex-col justify-between overflow-hidden border-r border-[var(--border)] p-10 lg:flex">
        <div className="pointer-events-none absolute inset-0 bg-grid opacity-60" />
        <div className="pointer-events-none absolute -left-24 top-1/3 size-[420px] rounded-full bg-[radial-gradient(circle,var(--accent-soft),transparent_68%)] blur-2xl" />
        <div className="relative">
          <div className="flex items-center gap-3">
            <div className="grid size-10 place-items-center rounded-xl bg-gradient-to-br from-[var(--accent)] to-[#ff9a6b] text-base font-black text-[#1b0509] shadow-[0_10px_28px_rgba(255,92,122,0.32)]">
              W
            </div>
            <div>
              <div className="font-display text-[1.05rem] font-bold">Weekend</div>
              <div className="text-[0.6rem] font-semibold uppercase tracking-[0.18em] faint">
                Release control center
              </div>
            </div>
          </div>
        </div>
        <div className="relative max-w-lg">
          <div className="eyebrow mb-3">Private administration</div>
          <h1 className="font-display text-[2.45rem] font-bold leading-[1.08] tracking-[-0.04em]">
            Ship only what the evidence supports.
          </h1>
          <p className="mt-4 text-[0.92rem] leading-relaxed muted">
            Release readiness, build provenance, test results, security, backend health and Google Play
            compliance for the Weekend app — in one evidence-driven control centre.
          </p>
          <div className="mt-8 grid gap-3 sm:grid-cols-2">
            {[
              '26 mandatory readiness checks',
              'Published artifact verification',
              'Live privacy and policy probing',
              'Role-based, audited administration',
            ].map((feature) => (
              <div key={feature} className="flex items-start gap-2.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
                <CheckCircle2 size={15} className="mt-0.5 shrink-0 text-success" />
                <span className="text-[0.78rem] leading-snug text-[var(--text-secondary)]">{feature}</span>
              </div>
            ))}
          </div>
        </div>
        <div className="relative flex flex-wrap items-center gap-x-5 gap-y-2 font-mono text-[0.66rem] faint">
          <span>{snapshot ? `evidence ${generatedAt?.slice(0, 16).replace('T', ' ')} UTC` : 'evidence not generated'}</span>
          <span>v{snapshot?.repo.version.name ?? '—'}+{snapshot?.repo.version.code ?? '—'}</span>
          <span>{snapshot?.repo.head.shortSha ?? 'no commit'}</span>
        </div>
      </section>

      <section className="flex items-center justify-center px-4 py-12 sm:px-8">
        <div className="w-full max-w-[420px]">
          <div className="mb-6 flex items-center gap-3 lg:hidden">
            <div className="grid size-9 place-items-center rounded-xl bg-gradient-to-br from-[var(--accent)] to-[#ff9a6b] text-sm font-black text-[#1b0509]">
              W
            </div>
            <div>
              <div className="font-display text-sm font-bold">Weekend Control Center</div>
              <div className="text-[0.6rem] uppercase tracking-[0.15em] faint">Private administration</div>
            </div>
          </div>
          <div className="card p-6 sm:p-7">
            <div className="mb-5">
              <div className="eyebrow mb-1.5">Authorised personnel only</div>
              <h2 className="font-display text-xl font-bold">Administrator sign in</h2>
              <p className="mt-1.5 text-[0.8rem] leading-relaxed muted">
                Use your administrator account. A valid TOTP code is required for every session.
              </p>
            </div>

            {!configured ? (
              <div className="mb-5 rounded-xl border border-[var(--warning)] bg-[var(--warning-soft)] p-3.5 text-[0.78rem] leading-relaxed">
                <div className="mb-1 flex items-center gap-2 font-semibold text-warning">
                  <AlertTriangle size={14} /> Authentication is not fully configured
                </div>
                Set <code className="font-mono">ADMIN_SESSION_SECRET</code>, an account and a TOTP secret in{' '}
                <code className="font-mono">admin/.env.local</code>. Run{' '}
                <code className="font-mono">npm run admin:create</code> to generate the values. The dashboard
                stays locked until then.
              </div>
            ) : null}

            <LoginForm next={params.next} disabled={!configured} />

            <div className="mt-5 flex items-start gap-2 border-t border-[var(--border)] pt-4 text-[0.68rem] leading-relaxed faint">
              <ShieldCheck size={13} className="mt-0.5 shrink-0" />
              <span>
                Sessions are signed, HttpOnly, SameSite=Strict and expire after 8 hours. No service-role key,
                signing key or GitHub token is exposed to the browser.
              </span>
            </div>
          </div>
          <div className="mt-4 flex items-center justify-between text-[0.68rem] faint">
            <span>Weekend Release Control Center</span>
            <Link href="/login" className="link">
              Security
            </Link>
          </div>
        </div>
      </section>
    </main>
  );
}
