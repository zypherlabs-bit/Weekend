import Link from 'next/link';
import { ArrowUpRight, Info, ShieldAlert } from 'lucide-react';
import { STATUS_LABELS, type CheckStatus } from '@/lib/types';
import { formatPercent } from '@/lib/format';

export function StatusBadge({
  status,
  className = '',
}: {
  status: CheckStatus;
  className?: string;
}) {
  const key = status === 'NOT_TESTED' ? 'not_tested' : status === 'ACCEPTED_RISK' ? 'accepted_risk' : status.toLowerCase();
  return (
    <span className={`status-badge status-${key} ${className}`}>
      <span aria-hidden className="inline-block size-1.5 rounded-full bg-current" />
      {STATUS_LABELS[status]}
    </span>
  );
}

export function PageHeader({
  eyebrow,
  title,
  description,
  actions,
}: {
  eyebrow: string;
  title: string;
  description: string;
  actions?: React.ReactNode;
}) {
  return (
    <header className="mb-7 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
      <div className="max-w-3xl">
        <div className="eyebrow mb-2">{eyebrow}</div>
        <h1 className="font-display text-[1.7rem] font-bold leading-tight sm:text-[2.05rem]">
          {title}
        </h1>
        <p className="mt-2 max-w-2xl text-[0.9rem] leading-relaxed muted">{description}</p>
      </div>
      {actions ? <div className="flex shrink-0 flex-wrap items-center gap-2">{actions}</div> : null}
    </header>
  );
}

export function StatCard({
  label,
  value,
  sub,
  icon,
  tone = 'default',
  href,
}: {
  label: string;
  value: React.ReactNode;
  sub?: React.ReactNode;
  icon?: React.ReactNode;
  tone?: 'default' | 'success' | 'danger' | 'warning' | 'blocked' | 'accent';
  href?: string;
}) {
  const tones: Record<string, string> = {
    default: 'text-[var(--text)]',
    success: 'text-success',
    danger: 'text-danger',
    warning: 'text-warning',
    blocked: 'text-blocked',
    accent: 'text-accent',
  };
  const body = (
    <div className="card card-hover flex h-full flex-col justify-between gap-4 p-4 sm:p-5">
      <div className="flex items-start justify-between gap-3">
        <span className="eyebrow">{label}</span>
        {icon ? <span className="faint">{icon}</span> : null}
      </div>
      <div>
        <div className={`metric-value ${tones[tone]}`}>{value}</div>
        {sub ? <div className="mt-1.5 text-[0.74rem] leading-relaxed muted">{sub}</div> : null}
      </div>
    </div>
  );
  return href ? (
    <Link href={href} className="block h-full">
      {body}
    </Link>
  ) : (
    body
  );
}

export function SectionCard({
  title,
  description,
  action,
  children,
  className = '',
  padded = true,
}: {
  title?: string;
  description?: string;
  action?: React.ReactNode;
  children: React.ReactNode;
  className?: string;
  padded?: boolean;
}) {
  return (
    <section className={`card ${className}`}>
      {title || action ? (
        <div className="flex flex-wrap items-start justify-between gap-3 border-b border-[var(--border)] px-4 py-3.5 sm:px-5">
          <div>
            {title ? <h2 className="font-display text-[0.98rem] font-semibold">{title}</h2> : null}
            {description ? <p className="mt-1 text-[0.76rem] muted">{description}</p> : null}
          </div>
          {action}
        </div>
      ) : null}
      <div className={padded ? 'p-4 sm:p-5' : ''}>{children}</div>
    </section>
  );
}

export function Callout({
  tone = 'info',
  title,
  children,
}: {
  tone?: 'info' | 'danger' | 'warning' | 'success';
  title: string;
  children: React.ReactNode;
}) {
  const map = {
    info: { color: 'var(--info)', bg: 'var(--info-soft)', Icon: Info },
    danger: { color: 'var(--danger)', bg: 'var(--danger-soft)', Icon: ShieldAlert },
    warning: { color: 'var(--warning)', bg: 'var(--warning-soft)', Icon: ShieldAlert },
    success: { color: 'var(--success)', bg: 'var(--success-soft)', Icon: Info },
  }[tone];
  const Icon = map.Icon;
  return (
    <div
      className="rounded-2xl border p-4"
      style={{
        borderColor: `color-mix(in srgb, ${map.color} 35%, transparent)`,
        background: map.bg,
      }}
    >
      <div
        className="mb-1 flex items-center gap-2 text-[0.8rem] font-semibold"
        style={{ color: map.color }}
      >
        <Icon size={15} />
        {title}
      </div>
      <div className="text-[0.82rem] leading-relaxed text-[var(--text-secondary)]">{children}</div>
    </div>
  );
}

export function ProgressBar({
  value,
  tone = 'accent',
  label,
}: {
  value: number;
  tone?: 'accent' | 'success' | 'danger' | 'warning' | 'blocked';
  label?: string;
}) {
  const colors = {
    accent: 'var(--accent)',
    success: 'var(--success)',
    danger: 'var(--danger)',
    warning: 'var(--warning)',
    blocked: 'var(--blocked)',
  } as const;
  return (
    <div>
      {label ? (
        <div className="mb-1.5 flex items-center justify-between text-[0.72rem] muted">
          <span>{label}</span>
          <span className="font-mono">{formatPercent(value)}</span>
        </div>
      ) : null}
      <div className="h-1.5 overflow-hidden rounded-full bg-[var(--surface-strong)]">
        <div
          className="h-full rounded-full transition-[width] duration-500"
          style={{ width: `${Math.max(0, Math.min(100, value))}%`, background: colors[tone] }}
        />
      </div>
    </div>
  );
}

export function EvidenceList({
  evidence,
  limit = 20,
}: {
  evidence: { label: string; source: string; href?: string; excerpt?: string }[];
  limit?: number;
}) {
  if (!evidence.length) {
    return <p className="text-[0.8rem] muted">No evidence references were recorded.</p>;
  }
  return (
    <ul className="space-y-2.5">
      {evidence.slice(0, limit).map((item, index) => (
        <li key={`${item.label}-${index}`} className="rounded-xl border border-[var(--border)] bg-[var(--surface)] p-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-[0.8rem] font-semibold">{item.label}</span>
            {item.href ? (
              <a
                href={item.href}
                target="_blank"
                rel="noreferrer noopener"
                className="inline-flex items-center gap-1 text-[0.7rem] text-accent hover:underline"
              >
                open <ArrowUpRight size={12} />
              </a>
            ) : null}
          </div>
          <div className="mt-1 break-all font-mono text-[0.68rem] faint">{item.source}</div>
          {item.excerpt ? (
            <p className="mt-1.5 whitespace-pre-wrap break-words text-[0.76rem] leading-relaxed muted">
              {item.excerpt}
            </p>
          ) : null}
        </li>
      ))}
    </ul>
  );
}

export function EmptyState({
  title,
  description,
  action,
}: {
  title: string;
  description: string;
  action?: React.ReactNode;
}) {
  return (
    <div className="flex flex-col items-center justify-center gap-2 rounded-2xl border border-dashed border-[var(--border-strong)] bg-[var(--surface)] px-6 py-12 text-center">
      <h3 className="font-display text-[1rem] font-semibold">{title}</h3>
      <p className="max-w-md text-[0.82rem] muted">{description}</p>
      {action ? <div className="mt-2">{action}</div> : null}
    </div>
  );
}

export function KeyValue({ label, value }: { label: string; value: React.ReactNode }) {
  return (
    <div className="flex items-baseline justify-between gap-3 border-b border-[var(--border)] py-2 last:border-0">
      <dt className="text-[0.76rem] muted">{label}</dt>
      <dd className="text-right text-[0.8rem] font-medium">{value}</dd>
    </div>
  );
}

export function DecisionBanner({
  decision,
  label,
  reason,
  coverage,
}: {
  decision: 'GO' | 'NO-GO';
  label: string;
  reason: string;
  coverage: { percent: number; passed: number; total: number };
}) {
  const isGo = decision === 'GO';
  return (
    <div
      className={`relative overflow-hidden rounded-[1.25rem] border p-5 sm:p-6 ${
        isGo
          ? 'border-[color-mix(in_srgb,var(--success)_35%,transparent)] bg-[var(--success-soft)]'
          : 'border-[color-mix(in_srgb,var(--danger)_32%,transparent)] bg-[var(--danger-soft)]'
      }`}
    >
      <div className="hero-glow" />
      <div className="relative flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="max-w-2xl">
          <div className={`eyebrow ${isGo ? 'text-success' : 'text-danger'}`}>Release decision</div>
          <div className={`font-display mt-1 text-2xl font-bold ${isGo ? 'text-success' : 'text-danger'}`}>
            {isGo ? 'GO' : 'NO-GO'}
          </div>
          <p className="mt-1.5 text-[0.84rem] leading-relaxed text-[var(--text-secondary)]">{label}</p>
        </div>
        <div className="shrink-0 rounded-2xl border border-[var(--border)] bg-[color-mix(in_srgb,var(--bg-elevated)_60%,transparent)] px-5 py-4 text-center">
          <div className="metric-value">{formatPercent(coverage.percent)}</div>
          <div className="mt-1 text-[0.68rem] uppercase tracking-[0.1em] muted">Evidence coverage</div>
          <div className="mt-1 font-mono text-[0.65rem] faint">
            {coverage.passed}/{coverage.total} mandatory passed
          </div>
        </div>
      </div>
      <p className="relative mt-4 border-t border-[var(--border)] pt-3 text-[0.76rem] leading-relaxed muted">
        {reason}
      </p>
    </div>
  );
}
