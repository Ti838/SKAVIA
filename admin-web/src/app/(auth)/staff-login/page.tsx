'use client';

import { useState, type FormEvent } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import type { MultiFactorResolver } from 'firebase/auth';
import { ArrowLeft, Eye, EyeOff, ShieldAlert, ShieldCheck } from 'lucide-react';
import {
  completeTotpMfaChallenge,
  isFirebaseWebConfigured,
  signInAdminWithEmail,
  signInAdminWithGoogle,
  type FirebaseLoginResult,
} from '@/lib/firebase-client';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';
import { VercelThemeToggle } from '@/components/theme/VercelThemeToggle';
import { MfaChallengeForm } from '@/features/auth/MfaChallengeForm';
import { PublicThemeProvider, usePublicTheme } from '@/features/public-website/components/PublicThemeProvider';
import { useTranslation } from '@/lib/l10n/LanguageContext';

function StaffLoginContent() {
  const router = useRouter();
  const { isBengali, toggleLanguage } = useTranslation();
  const { themeMode, setThemeMode } = usePublicTheme();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [mfaResolver, setMfaResolver] = useState<MultiFactorResolver | null>(null);
  const [mfaHintLabel, setMfaHintLabel] = useState('');
  const [totpCode, setTotpCode] = useState('');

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
      throw new Error(body.error || (isBengali ? 'স্টাফ পরিচয় যাচাই করা যায়নি।' : 'Staff verification failed.'));
    }
    router.replace(body.staffRole === 'HR Manager' ? '/hr' : '/staff');
    router.refresh();
  }

  async function finalizeSignIn(result: FirebaseLoginResult) {
    if (result.status === 'mfa_required' && result.mfaResolver) {
      setMfaResolver(result.mfaResolver);
      setMfaHintLabel(result.hintLabel || (isBengali ? 'অথেন্টিকেটর অ্যাপ' : 'Authenticator App'));
      return;
    }
    if (!result.idToken) {
      throw new Error(isBengali ? 'সাইন-ইন টোকেন পাওয়া যায়নি।' : 'Sign-in did not return an ID token.');
    }
    await exchangeStaffCookie(result.idToken);
  }

  async function handleEmailSignIn(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const res = await signInAdminWithEmail(email.trim(), password);
      await finalizeSignIn(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : isBengali ? 'সাইন-ইন করা যায়নি।' : 'Unable to sign in.');
    } finally {
      setBusy(false);
    }
  }

  async function handleGoogleSignIn() {
    setBusy(true);
    setError(null);
    try {
      const res = await signInAdminWithGoogle(email.trim() || undefined);
      await finalizeSignIn(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : isBengali ? 'গুগল দিয়ে সাইন-ইন করা যায়নি।' : 'Unable to sign in with Google.');
    } finally {
      setBusy(false);
    }
  }

  async function handleMfaSubmit(e: FormEvent) {
    e.preventDefault();
    if (!mfaResolver) return;
    setBusy(true);
    setError(null);
    try {
      const idToken = await completeTotpMfaChallenge(mfaResolver, totpCode);
      await exchangeStaffCookie(idToken);
    } catch (err) {
      setError(err instanceof Error ? err.message : isBengali ? 'এমএফএ যাচাই করা যায়নি।' : 'MFA verification failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="relative flex min-h-screen flex-col justify-between overflow-hidden bg-[var(--bg-canvas)] p-4 text-[var(--text-primary)] transition-colors sm:p-6">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 bg-[radial-gradient(ellipse_80%_50%_at_50%_0%,rgba(0,51,153,0.12),transparent)]"
      />
      <header className="relative z-10 mx-auto flex w-full max-w-5xl items-center justify-between gap-3 py-2 sm:py-4">
        <Link
          href="/"
          className="inline-flex min-h-10 items-center gap-2 rounded-full border bg-[var(--bg-surface)] px-3 text-xs font-semibold text-[var(--text-secondary)] transition hover:border-[#3898EC]"
        >
          <ArrowLeft className="h-3.5 w-3.5 text-blue-600" />
          <span>{isBengali ? 'ওয়েবসাইটে ফিরুন' : 'Back to Website'}</span>
        </Link>
        <Link href="/" aria-label="SKAVIA home" className="hidden items-center gap-2 sm:flex">
          <SkaviaBrandMark variant="emblem" size={26} />
          <span className="font-heading text-sm font-extrabold tracking-tight">SKAVIA</span>
        </Link>
        <div className="flex items-center gap-2">
          <VercelThemeToggle
            themeMode={themeMode}
            onSelectTheme={setThemeMode}
            labels={{
              system: isBengali ? 'সিস্টেম' : 'System',
              light: isBengali ? 'লাইট' : 'Light',
              dark: isBengali ? 'ডার্ক' : 'Dark',
            }}
            compact
          />
          <button
            type="button"
            onClick={toggleLanguage}
            aria-label={isBengali ? 'Switch language to English' : 'Switch language to Bengali'}
            className="min-h-9 rounded-full border bg-[var(--bg-surface)] px-2.5 text-xs font-semibold text-[var(--text-secondary)]"
          >
            {isBengali ? 'EN' : 'বাংলা'}
          </button>
        </div>
      </header>

      <main className="relative z-10 mx-auto my-auto w-full max-w-md py-6 sm:py-8">
        <section className="space-y-6 rounded-3xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 shadow-2xl sm:p-8">
          <div className="space-y-3 text-center">
            <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-blue-500/20 bg-blue-600/10">
              <SkaviaBrandMark variant="emblem" size={32} />
            </div>
            <div className="space-y-1.5">
              <span className="inline-flex rounded-full border border-blue-500/20 bg-blue-500/10 px-3 py-1 font-mono-code text-[11px] font-semibold text-blue-700 dark:text-blue-300">
                {isBengali ? 'স্টাফ ও এইচআর প্রবেশ' : 'STAFF & HR ACCESS'}
              </span>
              <h1 className="font-heading text-2xl font-extrabold tracking-tight">
                {isBengali ? 'স্ক্যাভিয়া স্টাফ ও এইচআর পোর্টাল' : 'SKAVIA Staff & HR Portal'}
              </h1>
              <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                {isBengali
                  ? 'অভ্যন্তরীণ কর্মীদের জন্য নিরাপদ প্রবেশ। আপনার কর্মী প্রোফাইল ও ভূমিকা সার্ভারে যাচাই করা হবে।'
                  : 'Secure access for internal employees. Your staff profile and role are verified by the server.'}
              </p>
            </div>
          </div>

          {!isFirebaseWebConfigured() && (
            <div role="alert" className="rounded-xl border border-amber-300 bg-amber-50 p-3 text-sm text-amber-950 dark:border-amber-800 dark:bg-amber-950/40 dark:text-amber-200">
              {isBengali ? 'স্টাফ সাইন-ইন সাময়িকভাবে উপলভ্য নয়। সহায়তার জন্য সিস্টেম অ্যাডমিনের সাথে যোগাযোগ করুন।' : 'Staff sign-in is temporarily unavailable. Contact your system administrator for help.'}
            </div>
          )}

          {error && (
            <div role="alert" aria-live="assertive" className="flex items-start gap-2.5 rounded-xl border border-rose-300 bg-rose-50 p-3.5 text-sm text-rose-800 dark:border-rose-900 dark:bg-rose-950/40 dark:text-rose-200">
              <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{error}</span>
            </div>
          )}

          {mfaResolver ? (
            <MfaChallengeForm
              isBengali={isBengali}
              hintLabel={mfaHintLabel}
              totpCode={totpCode}
              loading={busy}
              onChangeCode={setTotpCode}
              onCancel={() => {
                setMfaResolver(null);
                setTotpCode('');
              }}
              onSubmit={handleMfaSubmit}
            />
          ) : (
            <>
              <form onSubmit={handleEmailSignIn} className="space-y-4" aria-busy={busy}>
                <div className="space-y-1.5">
                  <label htmlFor="staff-email" className="block text-xs font-semibold text-[var(--text-secondary)]">
                    {isBengali ? 'কর্মী ইমেইল' : 'Staff email'}
                  </label>
                  <input
                    id="staff-email"
                    required
                    type="email"
                    autoComplete="username"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="name@company.com"
                    className="min-h-11 w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-4 text-sm outline-none transition focus-visible:ring-2 focus-visible:ring-blue-500"
                  />
                </div>
                <div className="space-y-1.5">
                  <label htmlFor="staff-password" className="block text-xs font-semibold text-[var(--text-secondary)]">
                    {isBengali ? 'পাসওয়ার্ড' : 'Password'}
                  </label>
                  <div className="relative">
                    <input
                      id="staff-password"
                      required
                      type={showPassword ? 'text' : 'password'}
                      autoComplete="current-password"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      className="min-h-11 w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-4 pr-12 text-sm outline-none transition focus-visible:ring-2 focus-visible:ring-blue-500"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((shown) => !shown)}
                      aria-label={showPassword
                        ? (isBengali ? 'পাসওয়ার্ড লুকান' : 'Hide password')
                        : (isBengali ? 'পাসওয়ার্ড দেখান' : 'Show password')}
                      className="absolute inset-y-0 right-1 inline-flex w-10 items-center justify-center rounded-lg text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                    >
                      {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                </div>
                <button
                  type="submit"
                  disabled={busy || !isFirebaseWebConfigured()}
                  className="min-h-11 w-full rounded-xl bg-[var(--brand-primary)] px-4 text-sm font-bold text-[var(--on-brand-primary)] shadow-lg transition hover:opacity-95 disabled:cursor-not-allowed disabled:opacity-50"
                >
                  {busy
                    ? (isBengali ? 'কর্মী প্রোফাইল যাচাই হচ্ছে...' : 'Verifying staff profile...')
                    : (isBengali ? 'স্টাফ পোর্টালে প্রবেশ করুন' : 'Sign in to Staff Portal')}
                </button>
              </form>

              <div className="relative flex items-center justify-center">
                <div className="absolute inset-x-0 border-t border-[var(--border-subtle)]" />
                <span className="relative bg-[var(--bg-surface)] px-3 text-xs text-[var(--text-muted)]">
                  {isBengali ? 'অথবা' : 'or'}
                </span>
              </div>

              <button
                type="button"
                disabled={busy || !isFirebaseWebConfigured()}
                onClick={() => void handleGoogleSignIn()}
                className="min-h-11 w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface-subtle)] px-4 text-sm font-semibold text-[var(--text-primary)] transition hover:border-[#3898EC] disabled:cursor-not-allowed disabled:opacity-50"
              >
                {isBengali ? 'গুগল দিয়ে চালিয়ে যান' : 'Continue with Google'}
              </button>
            </>
          )}

          <div className="flex flex-wrap items-center justify-between gap-3 border-t border-[var(--border-subtle)] pt-4 text-xs text-[var(--text-muted)]">
            <span className="inline-flex items-center gap-1.5">
              <ShieldCheck className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
              {isBengali ? 'যাচাইকৃত কর্মী সেশন' : 'Verified staff session'}
            </span>
            <Link href="/login" className="font-semibold text-blue-700 hover:underline dark:text-sky-400">
              {isBengali ? 'অ্যাডমিন পোর্টাল' : 'Admin portals'}
            </Link>
          </div>
        </section>
      </main>

      <footer className="relative z-10 mx-auto w-full max-w-5xl py-3 text-center text-xs text-[var(--text-muted)]">
        © {new Date().getFullYear()} SKAVIA · {isBengali ? 'অভ্যন্তরীণ কর্মী প্রবেশ' : 'Internal employee access'}
      </footer>
    </div>
  );
}

export default function StaffLoginPage() {
  return (
    <PublicThemeProvider>
      <StaffLoginContent />
    </PublicThemeProvider>
  );
}
