'use client';

import { Suspense, useState, type FormEvent } from 'react';
import Link from 'next/link';
import { useRouter, useSearchParams } from 'next/navigation';
import { ShieldCheck } from 'lucide-react';
import {
  isFirebaseWebConfigured,
  signInAdminWithEmail,
  signInAdminWithGoogle,
} from '@/lib/firebase-client';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';
import { PlatformFooter } from '@/components/navigation/PlatformFooter';

const ALLOWED_TARGETS = new Set([
  '/customer',
  '/customer-portal',
  '/worker',
  '/worker-console',
  '/business-portal',
  '/team-leader',
]);

const PORTAL_LABELS: Record<string, string> = {
  '/customer': 'Customer',
  '/customer-portal': 'Customer',
  '/worker': 'Worker',
  '/worker-console': 'Worker',
  '/business-portal': 'Business',
  '/team-leader': 'Team Leader',
};

export default function PortalLoginPage() {
  return (
    <Suspense
      fallback={
        <div className="min-h-screen flex items-center justify-center bg-slate-950 text-slate-400 text-sm">
          Loading SKAVIA Portal Sign-In...
        </div>
      }
    >
      <PortalLoginContent />
    </Suspense>
  );
}

function PortalLoginContent() {
  const router = useRouter();
  const params = useSearchParams();
  const rawTarget = params.get('target') || '/customer';
  const target = ALLOWED_TARGETS.has(rawTarget) ? rawTarget : '/customer';
  const portalLabel = PORTAL_LABELS[target] ?? 'Customer';

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleEmailSignIn(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      const res = await signInAdminWithEmail(email.trim(), password);
      if (res.status === 'mfa_required') {
        setError('Accounts with admin MFA enabled must sign in via the Internal Admin Portal (/login).');
        return;
      }
      router.push(target);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in.');
    } finally {
      setBusy(false);
    }
  }

  async function handleGoogleSignIn() {
    setError(null);
    setBusy(true);
    try {
      const res = await signInAdminWithGoogle(email.trim() || undefined);
      if (res.status === 'mfa_required') {
        setError('Accounts with admin MFA enabled must sign in via the Internal Admin Portal (/login).');
        return;
      }
      router.push(target);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in with Google.');
    } finally {
      setBusy(false);
    }
  }

  const configured = isFirebaseWebConfigured();

  return (
    <div className="min-h-screen flex flex-col bg-slate-950 text-slate-100">
      <main className="flex flex-1 items-center justify-center p-6">
        <div className="w-full max-w-md rounded-2xl border border-slate-800 bg-slate-900/90 p-7 space-y-6">
          <div className="flex items-center gap-3">
            <div className="h-10 w-10 rounded-xl bg-slate-950 border border-slate-800 flex items-center justify-center">
              <SkaviaBrandMark variant="emblem" size={26} />
            </div>
            <div>
              <h1 className="text-lg font-bold tracking-tight">
                SKAVIA {portalLabel} Portal Sign-In
              </h1>
              <p className="text-xs text-slate-400">
                Dedicated sign-in for your {portalLabel.toLowerCase()} portal
              </p>
            </div>
          </div>

          {!configured && (
            <div className="rounded-xl border border-amber-500/40 bg-amber-500/10 p-3 text-xs text-amber-200">
              Firebase Web SDK environment variables are not configured on this server.
            </div>
          )}

          {error && (
            <div className="rounded-xl border border-red-500/40 bg-red-500/10 p-3 text-xs text-red-200">
              {error}
            </div>
          )}

          <form onSubmit={handleEmailSignIn} className="space-y-4">
            <div className="space-y-1">
              <label className="text-xs font-semibold text-slate-300" htmlFor="portal-email">
                Account Email
              </label>
              <input
                id="portal-email"
                type="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3.5 py-2.5 text-sm text-white outline-none focus:border-blue-500"
                placeholder="name@example.com"
              />
            </div>
            <div className="space-y-1">
              <label className="text-xs font-semibold text-slate-300" htmlFor="portal-password">
                Password
              </label>
              <input
                id="portal-password"
                type="password"
                required
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3.5 py-2.5 text-sm text-white outline-none focus:border-blue-500"
                placeholder="••••••••"
              />
            </div>
            <button
              type="submit"
              disabled={busy || !configured}
              className="w-full rounded-xl bg-blue-600 hover:bg-blue-500 disabled:opacity-50 py-2.5 text-sm font-semibold text-white transition-colors"
            >
              {busy ? 'Signing in...' : `Continue to ${portalLabel} Portal`}
            </button>
          </form>

          <button
            type="button"
            disabled={busy || !configured}
            onClick={() => void handleGoogleSignIn()}
            className="w-full rounded-xl border border-slate-700 hover:bg-slate-800 py-2.5 text-xs font-semibold text-slate-200 transition-colors"
          >
            Continue with Google
          </button>

          <div className="pt-2 border-t border-slate-800 flex items-center justify-between text-[11px] text-slate-400">
            <span className="inline-flex items-center gap-1">
              <ShieldCheck className="h-3.5 w-3.5 text-emerald-400" />
              Role-isolated portal access
            </span>
            <Link href="/" className="hover:text-white underline">
              Back to SKAVIA
            </Link>
          </div>
        </div>
      </main>
      <PlatformFooter />
    </div>
  );
}
