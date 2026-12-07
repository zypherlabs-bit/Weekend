'use client';

import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import type { BackendProbe, CheckStatus, PerformancePoint, TestRunFacts } from '@/lib/types';

const STATUS_COLORS: Record<CheckStatus, string> = {
  PASS: 'var(--success)',
  FAIL: 'var(--danger)',
  BLOCKED: 'var(--blocked)',
  NOT_TESTED: 'var(--muted)',
  ACCEPTED_RISK: 'var(--warning)',
};

const tooltipStyle = {
  background: 'var(--surface-solid)',
  border: '1px solid var(--border-strong)',
  borderRadius: 12,
  fontSize: 12,
  color: 'var(--text)',
  boxShadow: 'var(--shadow-soft)',
} as const;

export function ReadinessDonut({ counts }: { counts: Record<CheckStatus, number> }) {
  const data = (Object.keys(counts) as CheckStatus[])
    .filter((status) => counts[status] > 0)
    .map((status) => ({ name: status.replace('_', ' '), value: counts[status], status }));
  return (
    <div className="relative h-[210px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie
            data={data}
            dataKey="value"
            nameKey="name"
            innerRadius={62}
            outerRadius={88}
            paddingAngle={2}
            stroke="none"
            startAngle={90}
            endAngle={-270}
          >
            {data.map((entry) => (
              <Cell key={entry.status} fill={STATUS_COLORS[entry.status]} />
            ))}
          </Pie>
          <Tooltip contentStyle={tooltipStyle} itemStyle={{ color: 'var(--text)' }} />
        </PieChart>
      </ResponsiveContainer>
      <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center">
        <div className="font-display text-2xl font-bold">{counts.PASS}</div>
        <div className="text-[0.62rem] uppercase tracking-[0.13em] muted">of 26 passed</div>
      </div>
    </div>
  );
}

export function CategoryBars({
  data,
}: {
  data: { category: string; passed: number; total: number; percent: number }[];
}) {
  return (
    <div style={{ height: Math.max(220, data.length * 38) }} className="w-full">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} layout="vertical" margin={{ left: 4, right: 24, top: 4, bottom: 4 }}>
          <CartesianGrid horizontal={false} stroke="var(--chart-grid)" />
          <XAxis
            type="number"
            domain={[0, 100]}
            tick={{ fill: 'var(--muted)', fontSize: 10 }}
            tickLine={false}
            axisLine={false}
            unit="%"
          />
          <YAxis
            type="category"
            dataKey="category"
            width={104}
            tick={{ fill: 'var(--muted)', fontSize: 10 }}
            tickLine={false}
            axisLine={false}
          />
          <Tooltip
            contentStyle={tooltipStyle}
            itemStyle={{ color: 'var(--text)' }}
            formatter={(value) => [`${value}%`, 'Coverage']}
          />
          <Bar dataKey="percent" radius={[0, 6, 6, 0]} barSize={13} background={{ fill: 'var(--surface-strong)' }}>
            {data.map((entry) => (
              <Cell
                key={entry.category}
                fill={entry.percent === 100 ? 'var(--success)' : entry.percent >= 50 ? 'var(--warning)' : 'var(--danger)'}
              />
            ))}
          </Bar>
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

export function ReleaseSizeChart({ releases }: { releases: PerformancePoint[] }) {
  const data = releases.map((release) => ({
    tag: release.tag,
    APK: release.apkBytes ? Math.round((release.apkBytes / 1_000_000) * 10) / 10 : null,
    AAB: release.aabBytes ? Math.round((release.aabBytes / 1_000_000) * 10) / 10 : null,
  }));
  return (
    <div className="h-[250px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart data={data} margin={{ left: -18, right: 8, top: 8, bottom: 0 }}>
          <defs>
            <linearGradient id="apkFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="var(--accent)" stopOpacity={0.35} />
              <stop offset="100%" stopColor="var(--accent)" stopOpacity={0.02} />
            </linearGradient>
            <linearGradient id="aabFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="var(--violet)" stopOpacity={0.3} />
              <stop offset="100%" stopColor="var(--violet)" stopOpacity={0.02} />
            </linearGradient>
          </defs>
          <CartesianGrid stroke="var(--chart-grid)" vertical={false} />
          <XAxis dataKey="tag" tick={{ fill: 'var(--muted)', fontSize: 10 }} tickLine={false} axisLine={false} />
          <YAxis
            tick={{ fill: 'var(--muted)', fontSize: 10 }}
            tickLine={false}
            axisLine={false}
            unit=" MB"
            width={62}
          />
          <Tooltip
            contentStyle={tooltipStyle}
            itemStyle={{ color: 'var(--text)' }}
            formatter={(value) => [`${value} MB`, '']}
          />
          <Area type="monotone" dataKey="APK" stroke="var(--accent)" fill="url(#apkFill)" strokeWidth={2} />
          <Area type="monotone" dataKey="AAB" stroke="var(--violet)" fill="url(#aabFill)" strokeWidth={2} />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

export function TestBars({ runs }: { runs: TestRunFacts[] }) {
  const data = runs.map((run) => ({
    name: run.runner === 'flutter' ? 'Flutter' : run.runner === 'python' ? 'Python' : run.label,
    Passed: run.passed,
    Failed: run.failed,
    Skipped: run.skipped,
  }));
  return (
    <div className="h-[230px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ left: -20, right: 8, top: 8, bottom: 0 }}>
          <CartesianGrid stroke="var(--chart-grid)" vertical={false} />
          <XAxis dataKey="name" tick={{ fill: 'var(--muted)', fontSize: 10 }} tickLine={false} axisLine={false} />
          <YAxis tick={{ fill: 'var(--muted)', fontSize: 10 }} tickLine={false} axisLine={false} width={48} />
          <Tooltip contentStyle={tooltipStyle} itemStyle={{ color: 'var(--text)' }} />
          <Bar dataKey="Passed" stackId="a" fill="var(--success)" radius={[0, 0, 0, 0]} barSize={34} />
          <Bar dataKey="Failed" stackId="a" fill="var(--danger)" barSize={34} />
          <Bar dataKey="Skipped" stackId="a" fill="var(--muted)" radius={[4, 4, 0, 0]} barSize={34} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

export function LatencyChart({ probes }: { probes: BackendProbe[] }) {
  const data = probes.map((probe) => ({
    name: probe.name,
    latency: probe.latencyMs ?? 0,
    status: probe.status,
  }));
  return (
    <div className="h-[200px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} layout="vertical" margin={{ left: 4, right: 24, top: 4, bottom: 4 }}>
          <CartesianGrid horizontal={false} stroke="var(--chart-grid)" />
          <XAxis
            type="number"
            tick={{ fill: 'var(--muted)', fontSize: 10 }}
            tickLine={false}
            axisLine={false}
            unit=" ms"
          />
          <YAxis
            type="category"
            dataKey="name"
            width={150}
            tick={{ fill: 'var(--muted)', fontSize: 10 }}
            tickLine={false}
            axisLine={false}
          />
          <Tooltip
            contentStyle={tooltipStyle}
            itemStyle={{ color: 'var(--text)' }}
            formatter={(value) => [`${value} ms`, 'Latency']}
          />
          <Bar dataKey="latency" radius={[0, 6, 6, 0]} barSize={16}>
            {data.map((entry) => (
              <Cell key={entry.name} fill={entry.status === 'PASS' ? 'var(--success)' : 'var(--blocked)'} />
            ))}
          </Bar>
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}
