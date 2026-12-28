'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';
import {
  Activity,
  Bug,
  Database,
  FileText,
  FlaskConical,
  Gauge,
  LayoutDashboard,
  Lock,
  Menu,
  Package,
  Rocket,
  Settings,
  ShieldCheck,
  Smartphone,
  X,
} from 'lucide-react';
import { logoutAction } from '@/app/login/actions';
import { ROLE_RANK, type Role } from '@/lib/types';

const NAV = [
  {
    group: 'Release',
    items: [
      { href: '/', label: 'Overview', icon: LayoutDashboard },
      { href: '/readiness', label: 'Release Readiness', icon: ShieldCheck },
      { href: '/releases', label: 'Release Management', icon: Rocket },
    ],
  },
  {
    group: 'Evidence',
    items: [
      { href: '/builds', label: 'Build History', icon: Package },
      { href: '/tests', label: 'Test Results', icon: FlaskConical },
      { href: '/security', label: 'Security Centre', icon: Lock },
      { href: '/backend-health', label: 'Backend Health', icon: Database },
      { href: '/play-compliance', label: 'Google Play Compliance', icon: Smartphone },
      { href: '/performance', label: 'Performance', icon: Gauge },
    ],
  },
  {
    group: 'Operations',
    items: [
      { href: '/issues', label: 'Issues & Remediation', icon: Bug },
      { href: '/reports', label: 'Audit Reports', icon: FileText },
      { href: '/settings', label: 'Administrator Settings', icon: Settings },
    ],
  },
];

const ROLE_LABEL: Record<Role, string> = { viewer: 'Viewer', admin: 'Administrator', owner: 'Owner' };

function NavLinks({ onNavigate }: { onNavigate?: () => void }) {
  const pathname = usePathname();
  return (
    <nav className="space-y-5" aria-label="Control centre sections">
      {NAV.map((group) => (
        <div key={group.group}>
          <div className="eyebrow mb-1.5 px-2.5">{group.group}</div>
          <div className="space-y-0.5">
            {group.items.map((item) => {
              const active =
                item.href === '/' ? pathname === '/' : pathname === item.href || pathname.startsWith(`${item.href}/`);
              const Icon = item.icon;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  className="nav-item"
                  data-active={active}
                  onClick={onNavigate}
                  aria-current={active ? 'page' : undefined}
                >
                  <Icon size={15.5} strokeWidth={1.9} />
                  <span className="truncate">{item.label}</span>
                </Link>
              );
            })}
          </div>
        </div>
      ))}
    </nav>
  );
}

export function AppShell({
  user,
  snapshotAt,
  decision,
  children,
}: {
  user: { name: string; email: string; role: Role };
  snapshotAt: string | null;
  decision: 'GO' | 'NO-GO';
  children: React.ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const pathname = usePathname();

  useEffect(() => {
    setOpen(false);
  }, [pathname]);

  useEffect(() => {
    if (!open) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false);
    };
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
    };
  }, [open]);

  const initials = user.name
    .split(/\s+/)
    .map((part) => part[0])
    .slice(0, 2)
    .join('')
    .toUpperCase();

  return (
    <div className="min-h-screen">
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-[258px] flex-col border-r border-[var(--border)] bg-[var(--sidebar)] backdrop-blur-2xl lg:flex no-print">
        <div className="flex items-center gap-3 px-5 pb-5 pt-5">
          <div className="grid size-9 place-items-center rounded-xl bg-gradient-to-br from-[var(--accent)] to-[#ff9a6b] text-sm font-black text-[#1b0509] shadow-[0_8px_20px_rgba(255,92,122,0.3)]">
            W
          </div>
          <div className="min-w-0">
            <div className="font-display truncate text-[0.92rem] font-bold tracking-tight">Weekend</div>
            <div className="text-[0.6rem] font-semibold uppercase tracking-[0.16em] faint">
              Release control
            </div>
          </div>
        </div>
        <div className="hairline mx-4" />
        <div className="flex-1 overflow-y-auto px-3 py-4">
          <NavLinks />
        </div>
        <div className="border-t border-[var(--border)] p-3">
          <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
            <div className="flex items-center gap-2 text-[0.72rem] font-semibold">
              <Activity size={13} className={decision === 'GO' ? 'text-success' : 'text-danger'} />
              Evidence snapshot
            </div>
            <div className="mt-1 font-mono text-[0.64rem] faint">{snapshotAt ?? 'not generated'}</div>
          </div>
          <div className="mt-2 flex items-center gap-2.5 rounded-xl px-2 py-2">
            <div className="grid size-8 shrink-0 place-items-center rounded-full border border-[var(--border-strong)] bg-[var(--surface-strong)] text-[0.68rem] font-bold">
              {initials || 'W'}
            </div>
            <div className="min-w-0 flex-1">
              <div className="truncate text-[0.76rem] font-semibold">{user.name}</div>
              <div className="truncate font-mono text-[0.62rem] faint">{ROLE_LABEL[user.role]}</div>
            </div>
          </div>
        </div>
      </aside>

      {open ? (
        <div className="fixed inset-0 z-40 lg:hidden no-print">
          <button
            type="button"
            aria-label="Close navigation"
            className="absolute inset-0 bg-black/60 backdrop-blur-sm"
            onClick={() => setOpen(false)}
          />
          <div className="absolute inset-y-0 left-0 flex w-[84%] max-w-[320px] flex-col border-r border-[var(--border)] bg-[var(--bg-elevated)] shadow-2xl">
            <div className="flex items-center justify-between px-4 py-4">
              <div className="flex items-center gap-2.5">
                <div className="grid size-8 place-items-center rounded-lg bg-gradient-to-br from-[var(--accent)] to-[#ff9a6b] text-xs font-black text-[#1b0509]">
                  W
                </div>
                <span className="font-display text-sm font-bold">Weekend Control Center</span>
              </div>
              <button type="button" className="btn btn-sm" onClick={() => setOpen(false)} aria-label="Close menu">
                <X size={15} />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto px-3 pb-4">
              <NavLinks onNavigate={() => setOpen(false)} />
            </div>
            <div className="border-t border-[var(--border)] p-4 text-[0.72rem] muted">
              Signed in as <span className="text-[var(--text)]">{user.email}</span>
            </div>
          </div>
        </div>
      ) : null}

      <div className="lg:pl-[258px]">
        <Topbar
          user={user}
          decision={decision}
          onMenu={() => setOpen(true)}
        />
        <main className="mx-auto w-full max-w-[1500px] px-4 pb-16 pt-6 sm:px-6 lg:px-8">{children}</main>
      </div>
    </div>
  );
}

function Topbar({
  user,
  decision,
  onMenu,
}: {
  user: { name: string; email: string; role: Role };
  decision: 'GO' | 'NO-GO';
  onMenu: () => void;
}) {
  const [theme, setTheme] = useState<'dark' | 'light'>('dark');
  const [ready, setReady] = useState(false);

  useEffect(() => {
    const current = (document.documentElement.dataset.theme as 'dark' | 'light') || 'dark';
    setTheme(current);
    setReady(true);
  }, []);

  function toggleTheme() {
    const next = theme === 'dark' ? 'light' : 'dark';
    setTheme(next);
    document.documentElement.dataset.theme = next;
    document.documentElement.style.colorScheme = next;
    try {
      localStorage.setItem('weekend-admin-theme', next);
    } catch {
      // Theme preference is optional.
    }
  }

  return (
    <header className="sticky top-0 z-20 border-b border-[var(--border)] bg-[color-mix(in_srgb,var(--bg)_82%,transparent)] backdrop-blur-xl no-print">
      <div className="mx-auto flex h-[58px] w-full max-w-[1500px] items-center gap-3 px-4 sm:px-6 lg:px-8">
        <button
          type="button"
          className="btn btn-sm lg:hidden"
          onClick={onMenu}
          aria-label="Open navigation"
        >
          <Menu size={16} />
        </button>
        <div className="hidden items-center gap-2 text-[0.7rem] sm:flex">
          <span className="chip">
            <span className="size-1.5 rounded-full bg-[var(--warning)]" />
            Private admin preview
          </span>
          <span className={`status-badge ${decision === 'GO' ? 'status-pass' : 'status-fail'}`}>
            {decision}
          </span>
        </div>
        <div className="flex-1" />
        <div className="hidden font-mono text-[0.66rem] faint md:block">
          {ROLE_RANK[user.role] >= ROLE_RANK.admin ? 'write access' : 'read-only'}
        </div>
        <button
          type="button"
          className="btn btn-sm"
          onClick={toggleTheme}
          aria-label="Toggle colour theme"
          title="Toggle colour theme"
        >
          {ready && theme === 'dark' ? 'Light' : 'Dark'}
        </button>
        <form action={logoutAction}>
          <button type="submit" className="btn btn-sm" aria-label={`Sign out ${user.email}`}>
            Sign out
          </button>
        </form>
      </div>
    </header>
  );
}
