'use client';

import { Suspense } from 'react';
import Image from 'next/image';
import Link from 'next/link';
import {
  ArrowLeft,
  Eye,
  EyeOff,
  Fingerprint,
  KeyRound,
  Lock,
  ShieldAlert,
} from 'lucide-react';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';
import { HeroAtmosphere } from '@/features/public-website/components/HeroAtmosphere';
import { PlatformFooter } from '@/components/navigation/PlatformFooter';
import { VercelThemeToggle } from '@/components/theme/VercelThemeToggle';
import { MfaChallengeForm } from '@/features/auth/MfaChallengeForm';
import { usePortalLogin, type LoginScreenProps } from './use-portal-login';

function LoginPortalContent({
  forcedSurface,
  portalTitle,
  portalTitleBn,
  portalSubtitle,
  portalSubtitleBn,
}: LoginScreenProps) {
  const {
    isBengali,
    toggleLanguage,
    firebaseConfigured,
    identifier,
    setIdentifier,
    password,
    setPassword,
    showPassword,
    setShowPassword,
    totpCode,
    setTotpCode,
    recoveryMode,
    setRecoveryMode,
    recoveryCode,
    setRecoveryCode,
    mfaResolver,
    setMfaResolver,
    mfaHintLabel,
    loading,
    errorMessage,
    themePreference,
    effectiveDark,
    handleThemeChange,
    handlePrimarySubmit,
    handleGoogleSignIn,
    handlePasskeySignIn,
    handleMfaSubmit,
    isSuperAdminView,
    defaultPortalTitle,
    defaultPortalSubtitle,
  } = usePortalLogin({ forcedSurface });

  return (
    <div
      className={`min-h-screen relative flex flex-col justify-between p-4 sm:p-6 transition-colors duration-300 ${
        effectiveDark
          ? 'bg-[var(--bg-canvas)] text-slate-100'
          : 'bg-[var(--bg-canvas)] text-slate-900'
      }`}
    >
      <div aria-hidden="true" className="pointer-events-none absolute inset-x-0 top-0 h-[23rem] overflow-hidden rounded-b-[2.5rem]">
        <HeroAtmosphere dark={false} />
      </div>

      {/* Top Header / Bar */}
      <header className="relative z-10 w-full max-w-5xl mx-auto flex items-center justify-between py-2 sm:py-4">
        <div className="flex items-center">
          <Link
            href="/"
            className="inline-flex items-center gap-2 text-xs font-semibold px-3 py-1.5 rounded-full border transition hover:border-[#3898EC]"
            style={{
              borderColor: 'var(--border-subtle)',
              backgroundColor: 'var(--bg-surface)',
              color: 'var(--text-secondary)',
            }}
          >
            <ArrowLeft className="h-3.5 w-3.5 text-blue-500" />
            <span className="hidden sm:inline">{isBengali ? 'হোমপেজে ফিরুন' : 'Back to Website'}</span><span className="sm:hidden">{isBengali ? 'হোম' : 'Home'}</span>
          </Link>
        </div>

        {/* Perfectly centered SKAVIA logo and text */}
        <div className="hidden sm:flex absolute left-1/2 -translate-x-1/2 items-center">
          <Link href="/" className="flex items-center gap-2 rounded-full bg-white px-4 py-1.5 transition hover:opacity-90">
            <SkaviaBrandMark variant="emblem" size={26} />
            <span className="font-heading font-extrabold text-sm tracking-tight text-[#071433]">
              SKAVIA
            </span>
          </Link>
        </div>

        {/* Right utility buttons */}
        <div className="flex items-center gap-2">
          <VercelThemeToggle
            themeMode={themePreference}
            onSelectTheme={handleThemeChange}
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
            className="rounded-full border px-2.5 py-1.5 text-xs font-semibold transition hover:border-[#3898EC]"
            style={{
              backgroundColor: 'var(--bg-surface)',
              borderColor: 'var(--border-subtle)',
              color: 'var(--text-secondary)',
            }}
          >
            {isBengali ? 'EN' : 'বাংলা'}
          </button>
        </div>
      </header>

      {/* Main Authentication Box */}
      <main className="relative z-10 w-full max-w-md mx-auto my-auto py-6 sm:py-8">
        <div
          className="rounded-[1.75rem] border p-6 sm:p-8 shadow-[0_30px_60px_-30px_rgba(4,19,63,0.45)] space-y-6"
          style={{
            backgroundColor: 'var(--bg-surface)',
            borderColor: 'var(--border-subtle)',
          }}
        >
          {/* Portal name */}
          <div className="flex flex-col items-center text-center space-y-3">
            <SkaviaBrandMark variant="emblem" size={40} />

            <div className="space-y-1.5">
              <h1 className="font-heading text-2xl font-extrabold tracking-tight" style={{ color: 'var(--text-primary)' }}>
                {(isBengali ? portalTitleBn : portalTitle) ?? defaultPortalTitle}
              </h1>

              <p className="text-xs max-w-sm mx-auto leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
                {(isBengali ? portalSubtitleBn : portalSubtitle) ?? defaultPortalSubtitle}
              </p>
            </div>
          </div>

          {/* Config Warnings */}
          {!firebaseConfigured && (
            <div
              role="alert"
              className="rounded-xl border border-amber-300 dark:border-amber-800 bg-amber-50 dark:bg-amber-950/40 p-4 text-xs text-amber-950 dark:text-amber-200"
            >
              <div className="flex items-center gap-2 font-semibold mb-1">
                <ShieldAlert className="h-4 w-4 text-amber-700 dark:text-amber-300" />
                {isBengali ? 'ফায়ারবেস কনফিগারেশন অনুপস্থিত' : 'Sign-in is not set up on this server'}
              </div>
              <p className="leading-relaxed">
                Set <code className="font-mono-code">NEXT_PUBLIC_FIREBASE_API_KEY</code>,{' '}
                <code className="font-mono-code">NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN</code> in{' '}
                <code className="font-mono-code">admin-web/.env.local</code>.
              </p>
            </div>
          )}

          {/* Error Message Alert */}
          {errorMessage && (
            <div
              role="alert"
              className="rounded-xl border border-rose-300 dark:border-rose-900 bg-rose-50 dark:bg-rose-950/40 p-3.5 text-xs text-rose-800 dark:text-rose-200 flex items-start gap-2.5"
            >
              <ShieldAlert className="h-4 w-4 text-rose-600 dark:text-rose-400 shrink-0 mt-0.5" />
              <div className="flex-1 font-medium leading-relaxed">{errorMessage}</div>
            </div>
          )}

          {/* Main Form or MFA Challenge */}
          {!mfaResolver ? (
            <div className="space-y-4">
              {/* Fast 1-Click Passkey & Google SSO Buttons */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <button
                  type="button"
                  onClick={handlePasskeySignIn}
                  disabled={loading}
                  className="sakuga-spring-tap flex items-center justify-center gap-2 rounded-xl border p-3 text-xs font-semibold transition hover:border-[#3898EC] disabled:opacity-50"
                  style={{
                    borderColor: 'var(--border-subtle)',
                    color: 'var(--text-primary)',
                    backgroundColor: 'var(--bg-surface-subtle)',
                  }}
                >
                  <Fingerprint className="h-4 w-4 text-[var(--brand-primary)] dark:text-[#15E7CA]" />
                  <span>{isBengali ? 'পাসকি / বায়োমেট্রিক' : 'Passkey'}</span>
                </button>

                <button
                  type="button"
                  onClick={handleGoogleSignIn}
                  disabled={loading || !firebaseConfigured}
                  className="sakuga-spring-tap flex items-center justify-center gap-2 rounded-xl border p-3 text-xs font-semibold transition hover:border-[#3898EC] disabled:opacity-50"
                  style={{
                    borderColor: 'var(--border-subtle)',
                    color: 'var(--text-primary)',
                    backgroundColor: 'var(--bg-surface-subtle)',
                  }}
                >
                  <Image
                    src="/images/google-logo.png"
                    alt=""
                    width={15}
                    height={15}
                    className="object-contain"
                  />
                  <span>{isBengali ? 'গুগল' : 'Google'}</span>
                </button>
              </div>

              {/* Divider */}
              <div className="relative flex items-center justify-center py-1">
                <div className="absolute inset-0 flex items-center">
                  <div className="w-full border-t" style={{ borderColor: 'var(--border-subtle)' }} />
                </div>
                <span
                  className="relative px-3 text-[11px] font-medium text-slate-400"
                  style={{ backgroundColor: 'var(--bg-surface)' }}
                >
                  {isBengali ? 'অথবা কর্পোরেট ইমেইল' : 'or use your email'}
                </span>
              </div>

              {/* Email & Password Form */}
              <form onSubmit={handlePrimarySubmit} className="space-y-4">
                <div className="space-y-1.5">
                  <label
                    htmlFor="admin-identifier"
                    className="block text-xs font-semibold"
                    style={{ color: 'var(--text-secondary)' }}
                  >
                    {isBengali ? 'এডমিন ইমেইল বা ইউজারনেম' : 'Admin Email or Username'}
                  </label>
                  <input
                    id="admin-identifier"
                    type="text"
                    required
                    autoComplete="username"
                    value={identifier}
                    onChange={(e) => setIdentifier(e.target.value)}
                    placeholder="name@company.com or admin username"
                    className="w-full rounded-xl border px-4 py-2.5 text-sm outline-none transition focus:ring-2 focus:ring-[var(--brand-primary)]/40"
                    style={{
                      backgroundColor: 'var(--bg-canvas)',
                      borderColor: 'var(--border-subtle)',
                      color: 'var(--text-primary)',
                    }}
                  />
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <label
                      htmlFor="admin-password"
                      className="block text-xs font-semibold"
                      style={{ color: 'var(--text-secondary)' }}
                    >
                      {isBengali ? 'পাসওয়ার্ড' : 'Password'}
                    </label>
                    <button
                      type="button"
                      onClick={() => setRecoveryMode((prev) => !prev)}
                      className="text-[11px] font-medium text-blue-600 dark:text-blue-400 hover:underline inline-flex items-center gap-1"
                    >
                      <KeyRound className="h-3 w-3" />
                      {recoveryMode
                        ? (isBengali ? 'পাসওয়ার্ডে ফিরুন' : 'Hide Recovery')
                        : (isBengali ? 'জরুরি রিকভারি কোড?' : 'Use a recovery code')}
                    </button>
                  </div>

                  <div className="relative">
                    <input
                      id="admin-password"
                      type={showPassword ? 'text' : 'password'}
                      required
                      autoComplete="current-password"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      placeholder={
                        isBengali
                          ? 'এডমিনিস্ট্রেটর পাসওয়ার্ড লিখুন'
                          : 'Enter administrator password'
                      }
                      className="w-full rounded-xl border px-4 py-2.5 text-sm outline-none transition focus:ring-2 focus:ring-[var(--brand-primary)]/40 pr-10"
                      style={{
                        backgroundColor: 'var(--bg-canvas)',
                        borderColor: 'var(--border-subtle)',
                        color: 'var(--text-primary)',
                      }}
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((prev) => !prev)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200"
                      aria-label={showPassword ? 'Hide password' : 'Show password'}
                    >
                      {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                </div>

                {recoveryMode && (
                  <div className="space-y-1.5 pt-1">
                    <label
                      htmlFor="recovery-code"
                      className="block text-xs font-semibold text-amber-600 dark:text-amber-400"
                    >
                      {isBengali ? 'এককালীন জরুরি রিকভারি কোড' : 'Single-Use Recovery Code'}
                    </label>
                    <input
                      id="recovery-code"
                      type="text"
                      required
                      value={recoveryCode}
                      onChange={(e) => setRecoveryCode(e.target.value)}
                      placeholder="SKV-XXXX-XXXX"
                      className="w-full rounded-xl border px-4 py-2.5 text-sm font-mono-code uppercase outline-none transition focus:ring-2 focus:ring-amber-500/40"
                      style={{
                        backgroundColor: 'var(--bg-canvas)',
                        borderColor: 'var(--border-subtle)',
                        color: 'var(--text-primary)',
                      }}
                    />
                  </div>
                )}

                <button
                  type="submit"
                  disabled={loading || !firebaseConfigured}
                  className="sakuga-spring-tap w-full flex items-center justify-center gap-2 rounded-xl py-3 px-4 text-sm font-bold text-white shadow-sm transition-all disabled:opacity-50 hover:opacity-95"
                  style={{
                    backgroundColor: 'var(--brand-primary)',
                    color: 'var(--on-brand-primary)',
                  }}
                >
                  <Lock className="h-4 w-4" />
                  <span>
                    {loading
                      ? (isBengali ? 'পরিচয়পত্র যাচাই করা হচ্ছে...' : 'Signing in...')
                      : isSuperAdminView
                        ? (isBengali ? 'সুপার এডমিন লগইন' : 'Sign in')
                        : (isBengali ? 'এডমিন পোর্টাল লগইন' : 'Sign in')}
                  </span>
                </button>
              </form>
            </div>
          ) : (
            <MfaChallengeForm
              isBengali={isBengali}
              hintLabel={mfaHintLabel}
              totpCode={totpCode}
              loading={loading}
              onChangeCode={setTotpCode}
              onCancel={() => {
                setMfaResolver(null);
                setTotpCode('');
              }}
              onSubmit={handleMfaSubmit}
            />
          )}

        </div>
      </main>

      {/* Footer */}
      <PlatformFooter />
    </div>
  );
}

export function LoginScreen(props: LoginScreenProps = {}) {
  return (
    <Suspense
      fallback={
        <div className="min-h-screen flex items-center justify-center bg-slate-950 text-slate-300 text-sm">
          Loading SKAVIA Authentication Portal...
        </div>
      }
    >
      <LoginPortalContent {...props} />
    </Suspense>
  );
}
