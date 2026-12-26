'use client';

import { useEffect, useState } from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import { startAuthentication } from '@simplewebauthn/browser';
import type { PublicKeyCredentialRequestOptionsJSON } from '@simplewebauthn/server';
import type { MultiFactorResolver } from 'firebase/auth';
import { type ThemeMode } from '@/components/theme/VercelThemeToggle';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import {
  completeTotpMfaChallenge,
  isFirebaseWebConfigured,
  signInAdminWithEmail,
  signInAdminWithGoogle,
  type FirebaseLoginResult,
} from '@/lib/firebase-client';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { AdminSessionContext } from '@/lib/types';

export type SurfaceView = 'superadmin' | 'admin';

export interface LoginScreenProps {
  forcedSurface?: SurfaceView;
  portalTitle?: string;
  portalTitleBn?: string;
  portalSubtitle?: string;
  portalSubtitleBn?: string;
}

function workspaceRoute(session: AdminSessionContext): string {
  if (session.isPrimarySuperAdmin) return '/super-admin';
  if (session.primaryRole === 'Company Admin') return '/company-admin';
  if (session.primaryRole === 'Branch Manager') return '/branch-manager';
  const routes: Record<string, string> = {
    dashboard: '/dashboard', companies: '/customers', branches: '/branches',
    admins: '/admins', hr: '/hr', finance: '/finance', payments: '/finance',
    support: '/support', verifications: '/verifications', services: '/services',
    projects: '/bookings', emails: '/notifications', security: '/security',
    reports: '/reports', settings: '/settings',
  };
  return routes[session.defaultWorkspace ?? 'dashboard'] ?? '/dashboard';
}

/** What LoginPortalContent knows and does; the screen itself only lays it out. */
export function usePortalLogin({ forcedSurface }: Pick<LoginScreenProps, 'forcedSurface'>) {
  const router = useRouter();

  const searchParams = useSearchParams();

  const { isBengali, toggleLanguage } = useTranslation();

  const firebaseConfigured = isFirebaseWebConfigured();

  const [surfaceView, setSurfaceView] = useState<SurfaceView>(forcedSurface ?? 'admin');

  const [identifier, setIdentifier] = useState('');

  const [password, setPassword] = useState('');

  const [showPassword, setShowPassword] = useState(false);

  const [totpCode, setTotpCode] = useState('');

  const [recoveryMode, setRecoveryMode] = useState(false);

  const [recoveryCode, setRecoveryCode] = useState('');

  const [mfaResolver, setMfaResolver] = useState<MultiFactorResolver | null>(null);

  const [mfaHintLabel, setMfaHintLabel] = useState('');

  const [loading, setLoading] = useState(false);

  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  // Theme support
  const [themePreference, setThemePreference] = useState<ThemeMode>('system');

  const [isSystemDark, setIsSystemDark] = useState<boolean>(true);

  useEffect(() => {
    try {
      const savedTheme = localStorage.getItem('skavia-theme');
      if (savedTheme === 'light' || savedTheme === 'dark' || savedTheme === 'system') {
        setThemePreference(savedTheme);
      }
      if (window.matchMedia) {
        setIsSystemDark(window.matchMedia('(prefers-color-scheme: dark)').matches);
      }
    } catch {}

    const mediaQuery = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : null;
    const handleChange = (e: MediaQueryListEvent) => {
      setIsSystemDark(e.matches);
    };

    mediaQuery?.addEventListener('change', handleChange);
    return () => mediaQuery?.removeEventListener('change', handleChange);
  }, []);

  const effectiveDark =
    themePreference === 'system' ? isSystemDark : themePreference === 'dark';

  useEffect(() => {
    try {
      if (effectiveDark) {
        document.documentElement.classList.add('dark');
        document.documentElement.setAttribute('data-theme', 'dark');
      } else {
        document.documentElement.classList.remove('dark');
        document.documentElement.setAttribute('data-theme', 'light');
      }
    } catch {}
  }, [effectiveDark]);

  const handleThemeChange = (nextPreference: ThemeMode) => {
    setThemePreference(nextPreference);
    try {
      localStorage.setItem('skavia-theme', nextPreference);
    } catch {}
  };

  useEffect(() => {
    if (forcedSurface) {
      setSurfaceView(forcedSurface);
      return;
    }
    const host = window.location.hostname.toLowerCase();
    const qPortal = searchParams.get('portal')?.toLowerCase();
    const explicitAdminHost = (process.env.NEXT_PUBLIC_ADMIN_HOST || '').trim().toLowerCase();
    if (
      host.startsWith('admin.') ||
      (Boolean(explicitAdminHost) && host === explicitAdminHost) ||
      qPortal === 'admin'
    ) {
      setSurfaceView('admin');
    } else {
      // Default to 'superadmin' so the primary owner is never locked out
      setSurfaceView('superadmin');
    }
  }, [forcedSurface, searchParams]);

  async function exchangeTokenAndEnter(idToken: string) {
    try {
      const res = await apiFetch<{ session: AdminSessionContext }>(
        '/api/admin/auth/session',
        {
          method: 'POST',
          body: JSON.stringify({
            idToken,
            surface: surfaceView,
            deviceLabel: navigator.userAgent.slice(0, 100),
          }),
        }
      );
      if (res.session) {
        router.replace(workspaceRoute(res.session));
        router.refresh();
      }
    } catch (err) {
      // Transparent auto-detection: if on single host and wrong portal was selected, retry with correct surface
      if (err instanceof AdminApiError && err.code === 'USE_SUPERADMIN_PORTAL') {
        setSurfaceView('superadmin');
        const retryRes = await apiFetch<{ session: AdminSessionContext }>(
          '/api/admin/auth/session',
          {
            method: 'POST',
            body: JSON.stringify({
              idToken,
              surface: 'superadmin',
              deviceLabel: navigator.userAgent.slice(0, 100),
            }),
          }
        );
        if (retryRes.session) {
          router.replace(workspaceRoute(retryRes.session));
          router.refresh();
          return;
        }
      }
      if (err instanceof AdminApiError && err.code === 'SUPERADMIN_SURFACE_REQUIRED') {
        setSurfaceView('admin');
        const retryRes = await apiFetch<{ session: AdminSessionContext }>(
          '/api/admin/auth/session',
          {
            method: 'POST',
            body: JSON.stringify({
              idToken,
              surface: 'admin',
              deviceLabel: navigator.userAgent.slice(0, 100),
            }),
          }
        );
        if (retryRes.session) {
          router.replace(workspaceRoute(retryRes.session));
          router.refresh();
          return;
        }
      }
      throw err;
    }
  }

  function formatAuthError(err: unknown, fallback: string): string {
    if (err instanceof AdminApiError) return `${err.message} (${err.code})`;
    if (err instanceof Error) return err.message;
    return fallback;
  }

  async function resolveLoginEmail(rawIdentifier: string): Promise<string> {
    const trimmed = rawIdentifier.trim();
    if (trimmed.includes('@')) return trimmed.toLowerCase();
    const res = await apiFetch<{ email: string }>('/api/admin/auth/resolve-identifier', {
      method: 'POST',
      body: JSON.stringify({
        identifier: trimmed,
        surface: surfaceView,
      }),
    });
    return res.email;
  }

  async function finalizeFirebaseLogin(loginRes: FirebaseLoginResult) {
    if (loginRes.status === 'mfa_required' && loginRes.mfaResolver) {
      if (recoveryMode && recoveryCode.trim()) {
        throw new Error(
          isBengali
            ? 'রিকভারি কোড ব্যবহার করতে TOTP ব্যতিরেকে পাসওয়ার্ড বা গুগল দিয়ে সাইন ইন করুন।'
            : 'Sign in with primary password/Google without TOTP to consume recovery code.'
        );
      }
      setMfaResolver(loginRes.mfaResolver);
      setMfaHintLabel(loginRes.hintLabel || (isBengali ? 'অথেন্টিকেটর অ্যাপ' : 'Authenticator App'));
      return;
    }
    if (!loginRes.idToken) {
      throw new Error(
        isBengali
          ? 'অথেনটিকেশন সফল হলেও টোকেন পাওয়া যায়নি।'
          : 'Authentication did not return an ID token.'
      );
    }

    if (recoveryMode && recoveryCode.trim()) {
      const res = await apiFetch<{ session: AdminSessionContext }>(
        '/api/admin/auth/recovery',
        {
          method: 'PUT',
          body: JSON.stringify({
            idToken: loginRes.idToken,
            recoveryCode: recoveryCode.trim(),
            surface: surfaceView,
            mode: 'login',
            deviceLabel: navigator.userAgent.slice(0, 100),
          }),
        }
      );
      if (res.session) {
        router.replace(workspaceRoute(res.session));
        router.refresh();
      }
      return;
    }

    await exchangeTokenAndEnter(loginRes.idToken);
  }

  async function handlePrimarySubmit(e: React.FormEvent) {
    e.preventDefault();
    setErrorMessage(null);
    setLoading(true);
    try {
      const resolvedEmail = await resolveLoginEmail(identifier);
      const loginRes = await signInAdminWithEmail(resolvedEmail, password);
      await finalizeFirebaseLogin(loginRes);
    } catch (err: unknown) {
      setErrorMessage(
        formatAuthError(
          err,
          isBengali ? 'সাইন ইন ব্যর্থ হয়েছে। পরিচয়পত্র পরীক্ষা করুন।' : 'Sign-in failed. Please verify credentials.'
        )
      );
    } finally {
      setLoading(false);
    }
  }

  async function handleGoogleSignIn() {
    setErrorMessage(null);
    setLoading(true);
    try {
      const hintEmail = identifier.includes('@') ? identifier.trim() : undefined;
      const loginRes = await signInAdminWithGoogle(hintEmail);
      await finalizeFirebaseLogin(loginRes);
    } catch (err: unknown) {
      setErrorMessage(
        formatAuthError(
          err,
          isBengali ? 'গুগল সাইন ইন সম্পন্ন করা যায়নি।' : 'Google sign-in failed.'
        )
      );
    } finally {
      setLoading(false);
    }
  }

  async function handlePasskeySignIn() {
    setErrorMessage(null);
    setLoading(true);
    try {
      const startRes = await apiFetch<{
        challengeId: string;
        options: PublicKeyCredentialRequestOptionsJSON;
      }>('/api/admin/auth/passkey/auth-options', {
        method: 'POST',
        body: JSON.stringify({ mode: 'login' }),
      });

      const assertion = await startAuthentication({ optionsJSON: startRes.options });

      const verifyRes = await apiFetch<{ session: AdminSessionContext }>(
        '/api/admin/auth/passkey/auth-verify',
        {
          method: 'POST',
          body: JSON.stringify({
            challengeId: startRes.challengeId,
            mode: 'login',
            surface: surfaceView,
            deviceLabel: `Passkey (${navigator.platform || 'Device'})`,
            response: assertion,
          }),
        }
      );

      if (verifyRes.session) {
        router.replace(workspaceRoute(verifyRes.session));
        router.refresh();
      }
    } catch (err: unknown) {
      setErrorMessage(
        formatAuthError(
          err,
          isBengali ? 'পাসকি / বায়োমেট্রিক সাইন ইন ব্যর্থ হয়েছে।' : 'Passkey / biometric sign-in failed.'
        )
      );
    } finally {
      setLoading(false);
    }
  }

  async function handleMfaSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!mfaResolver) return;
    setErrorMessage(null);
    setLoading(true);
    try {
      const idToken = await completeTotpMfaChallenge(mfaResolver, totpCode);
      await exchangeTokenAndEnter(idToken);
    } catch (err: unknown) {
      setErrorMessage(
        formatAuthError(
          err,
          isBengali ? 'প্রদত্ত এমএফএ ওটিপি সঠিক নয়।' : 'Invalid MFA code.'
        )
      );
    } finally {
      setLoading(false);
    }
  }

  const isSuperAdminView = surfaceView === 'superadmin';

  const defaultPortalTitle = isSuperAdminView
    ? isBengali
      ? 'স্ক্যাভিয়া সুপার অ্যাডমিন পোর্টাল'
      : 'SKAVIA Super Admin Portal'
    : isBengali
      ? 'স্ক্যাভিয়া অ্যাডমিন পোর্টাল'
      : 'SKAVIA Admin Portal';

  const defaultPortalSubtitle = isSuperAdminView
    ? isBengali
      ? 'প্ল্যাটফর্ম পরিচালনা, নিরাপত্তা, অর্থ অনুমোদন ও রিলিজ নিয়ন্ত্রণের জন্য মালিক-নির্দিষ্ট প্রবেশাধিকার।'
      : 'Owner-only access for platform governance, security, finance approvals and release control.'
    : isBengali
      ? 'কোম্পানি অ্যাডমিন ও ব্রাঞ্চ ম্যানেজারদের জন্য অনুমোদিত কার্যক্রম।'
      : 'Authorized operations for company administrators and branch managers.';

  return {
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
  };
}
