'use client';

import { useState, type FormEvent } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ShieldCheck } from 'lucide-react';
import {
  isFirebaseWebConfigured,
  signInAdminWithEmail,
  signInAdminWithGoogle,
} from '@/lib/firebase-client';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';

export default function StaffLoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function exchangeStaffCookie(idToken: string) {
    const res = await fetch('/api/staff/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken }),
    });
    const body = (await res.json().catch(() => ({}))) as {
      authenticated?: boolean;
      staffRole?: string;
      error?: string;
    };
    if (!res.ok || !body.authenticated) {
      throw new Error(body.error || 'Staff verification failed.');
    }
    router.push(body.staffRole === 'HR Manager' ? '/hr' : '/staff');
    router.refresh();
  }

  async function handleEmailSignIn(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const res = await signInAdminWithEmail(email.trim(), password);
      if (!res.idToken) {
        setError('Please sign in via /login if admin MFA is enrolled on your account.');
        return;
      }
      await exchangeStaffCookie(res.idToken);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in.');
    } finally {
      setBusy(false);
    }
  }

  async function handleGoogleSignIn() {
    setBusy(true);
    setError(null);
    try {
      const res = await signInAdminWithGoogle(email.trim() || undefined);
      if (!res.idToken) {
        setError('Google sign-in incomplete.');
        return;
      }
      await exchangeStaffCookie(res.idToken);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in with Google.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center p-6 bg-slate-950 text-slate-100">
      <div className="w-full max-w-md rounded-2xl border border-slate-800 bg-slate-900 p-7 space-y-5">
        <div className="flex items-center gap-3">
          <div className="h-10 w-10 rounded-xl bg-slate-950 border border-slate-800 flex items-center justify-center">
            <SkaviaBrandMark variant="emblem" size={26} />
          </div>
          <div>
            <h1 className="text-lg font-bold">SKAVIA Staff &amp; HR Portal</h1>
            <p className="text-xs text-slate-400">
              Internal Corporate Employee Sign-In (Separate from Marketplace &amp; Super Admin)
            </p>
          </div>
        </div>

        {error && (
          <div className="rounded-xl border border-red-500/40 bg-red-500/10 p-3 text-xs text-red-200">
            {error}
          </div>
        )}

        <form onSubmit={handleEmailSignIn} className="space-y-3">
          <input
            required
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="Corporate Email"
            className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3.5 py-2.5 text-sm text-white"
          />
          <input
            required
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Password"
            className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3.5 py-2.5 text-sm text-white"
          />
          <button
            type="submit"
            disabled={busy || !isFirebaseWebConfigured()}
            className="w-full rounded-xl bg-blue-600 hover:bg-blue-500 disabled:opacity-50 py-2.5 text-sm font-semibold text-white"
          >
            {busy ? 'Verifying Staff Profile...' : 'Sign In to Internal Staff Portal'}
          </button>
        </form>

        <button
          type="button"
          disabled={busy || !isFirebaseWebConfigured()}
          onClick={() => void handleGoogleSignIn()}
          className="w-full rounded-xl border border-slate-700 hover:bg-slate-800 py-2.5 text-xs font-semibold text-slate-200"
        >
          Continue with Google
        </button>

        <div className="pt-2 border-t border-slate-800 flex items-center justify-between text-[11px] text-slate-400">
          <span className="inline-flex items-center gap-1">
            <ShieldCheck className="h-3.5 w-3.5 text-emerald-400" />
            Verified SKV-STF employee session
          </span>
          <Link href="/" className="hover:text-white underline">
            SKAVIA Home
          </Link>
        </div>
      </div>
    </div>
  );
}
