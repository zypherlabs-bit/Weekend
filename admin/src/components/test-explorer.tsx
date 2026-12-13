'use client';

import { useMemo, useState } from 'react';
import { Search } from 'lucide-react';
import { formatDuration } from '@/lib/format';
import type { TestCaseResult } from '@/lib/types';

const RESULTS = ['all', 'failed', 'passed', 'skipped'] as const;
type ResultFilter = (typeof RESULTS)[number];

export function TestExplorer({ tests }: { tests: TestCaseResult[] }) {
  const [result, setResult] = useState<ResultFilter>('all');
  const [runner, setRunner] = useState('all');
  const [query, setQuery] = useState('');

  const runners = useMemo(() => [...new Set(tests.map((test) => test.suite.split('/')[0] || 'unknown'))], [tests]);

  const visible = useMemo(() => {
    const needle = query.trim().toLowerCase();
    return tests.filter((test) => {
      if (result !== 'all' && test.result !== result) return false;
      if (runner !== 'all' && !test.suite.startsWith(runner)) return false;
      if (!needle) return true;
      return (
        test.name.toLowerCase().includes(needle) ||
        test.suite.toLowerCase().includes(needle) ||
        test.group.toLowerCase().includes(needle)
      );
    });
  }, [tests, result, runner, query]);

  return (
    <div>
      <div className="mb-4 flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
        <div className="flex flex-wrap gap-1.5">
          {RESULTS.map((value) => (
            <button
              key={value}
              type="button"
              className={`btn btn-sm ${result === value ? 'btn-primary' : 'btn-ghost'}`}
              onClick={() => setResult(value)}
              aria-pressed={result === value}
            >
              {value === 'all' ? 'All results' : value}
              <span className="font-mono text-[0.62rem] opacity-70">
                {value === 'all' ? tests.length : tests.filter((test) => test.result === value).length}
              </span>
            </button>
          ))}
        </div>
        <div className="flex gap-2">
          <select
            className="select w-auto min-w-[150px]"
            value={runner}
            onChange={(event) => setRunner(event.target.value)}
            aria-label="Filter by runner"
          >
            <option value="all">All runners</option>
            {runners.map((value) => (
              <option key={value} value={value}>
                {value}
              </option>
            ))}
          </select>
          <div className="relative w-full lg:w-64">
            <Search size={14} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 faint" />
            <input
              type="search"
              className="input pl-9"
              placeholder="Search test or suite…"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              aria-label="Search tests"
            />
          </div>
        </div>
      </div>

      <div className="table-wrap max-h-[620px] overflow-y-auto">
        <table className="table">
          <thead>
            <tr>
              <th>Result</th>
              <th>Test</th>
              <th>Suite</th>
              <th>Group</th>
              <th>Duration</th>
            </tr>
          </thead>
          <tbody>
            {visible.map((test) => (
              <tr key={test.id} className="align-top">
                <td>
                  <span
                    className={`status-badge ${
                      test.result === 'passed'
                        ? 'status-pass'
                        : test.result === 'failed'
                          ? 'status-fail'
                          : test.result === 'skipped'
                            ? 'status-neutral'
                            : 'status-not_tested'
                    }`}
                  >
                    {test.result}
                  </span>
                </td>
                <td className="min-w-[240px]">
                  <div className="strong break-words">{test.name}</div>
                  {test.error ? (
                    <details className="mt-1.5">
                      <summary className="cursor-pointer text-[0.7rem] text-danger">failure detail</summary>
                      <pre className="mt-1 max-h-56 overflow-auto whitespace-pre-wrap rounded-lg border border-[var(--danger)] bg-[var(--danger-soft)] p-2 font-mono text-[0.66rem] leading-relaxed text-[var(--text-secondary)]">
                        {test.error}
                      </pre>
                    </details>
                  ) : null}
                </td>
                <td className="max-w-[260px] break-all font-mono text-[0.68rem]">{test.suite}</td>
                <td className="whitespace-nowrap">{test.group}</td>
                <td className="font-mono text-[0.7rem]">{formatDuration(test.durationMs)}</td>
              </tr>
            ))}
            {visible.length === 0 ? (
              <tr>
                <td colSpan={5} className="py-10 text-center muted">
                  No test matches this filter.
                </td>
              </tr>
            ) : null}
          </tbody>
        </table>
      </div>
      <p className="mt-2 text-[0.7rem] faint">
        Showing {visible.length.toLocaleString('en-GB')} of {tests.length.toLocaleString('en-GB')} recorded cases.
      </p>
    </div>
  );
}
