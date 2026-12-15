'use client';

import { useActionState } from 'react';
import { KeyRound, Loader2, LockKeyhole, Mail, ShieldCheck } from 'lucide-react';
import { loginAction, type LoginState } from './actions';

const initial: LoginState = { error: null, lockedSeconds: 0 };

export function LoginForm({ next, disabled }: { next?: string; disabled: boolean }) {
  const [state, formAction, pending] = useActionState(loginAction, initial);
  return (
    <form action={formAction} className="space-y-4">
      <input type="hidden" name="next" value={next ?? '/'} />
      <div>
        <label htmlFor="email" className="label">
          Administrator email
        </label>
        <div className="relative">
          <Mail size={15} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 faint" />
          <input
            id="email"
            name="email"
            type="email"
            autoComplete="username"
            required
            disabled={disabled}
            placeholder="owner@weekend.app"
            className="input pl-9"
          />
        </div>
      </div>
      <div>
        <label htmlFor="password" className="label">
          Password
        </label>
        <div className="relative">
          <LockKeyhole size={15} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 faint" />
          <input
            id="password"
            name="password"
            type="password"
            autoComplete="current-password"
            required
            disabled={disabled}
            placeholder="••••••••••••"
            className="input pl-9"
          />
        </div>
      </div>
      <div>
        <label htmlFor="totp" className="label">
          Authenticator code
        </label>
        <div className="relative">
          <KeyRound size={15} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 faint" />
          <input
            id="totp"
            name="totp"
            inputMode="numeric"
            pattern="[0-9]{6,8}"
            autoComplete="one-time-code"
            required
            maxLength={8}
            disabled={disabled}
            placeholder="6-digit code"
            className="input pl-9 font-mono tracking-[0.25em]"
          />
        </div>
      </div>
      {state.error ? (
        <div role="alert" className="rounded-xl border border-[var(--danger)] bg-[var(--danger-soft)] px-3 py-2.5 text-[0.78rem] text-danger">
          {state.error}
        </div>
      ) : null}
      <button type="submit" className="btn btn-primary w-full" disabled={pending || disabled}>
        {pending ? <Loader2 size={15} className="animate-spin" /> : <ShieldCheck size={15} />}
        {pending ? 'Verifying…' : 'Verify and enter'}
      </button>
      <p className="text-center text-[0.68rem] leading-relaxed faint">
        Password and TOTP are verified server-side. Failed attempts are rate limited and audited.
      </p>
    </form>
  );
}
