'use client';

import { Suspense, useCallback, useMemo, useState } from 'react';
import { useSearchParams } from 'next/navigation';
import { Loader2, ShieldCheck } from 'lucide-react';
import { signInDesktopWithGooglePopup } from '@/lib/firebase-client';

function DesktopAuthContent() {
  const searchParams = useSearchParams();
  const portRaw = searchParams.get('port') || '';
  const state = searchParams.get('state') || '';

  const port = useMemo(() => {
    const num = Number.parseInt(portRaw, 10);
    return Number.isInteger(num) && num >= 1024 && num <= 65535 ? num : null;
  }, [portRaw]);

  const validState = useMemo(() => /^[a-zA-Z0-9_-]{16,128}$/.test(state), [state]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'redirecting' | 'error'>('idle');
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const handleContinueWithGoogle = useCallback(async () => {
    if (!port || !validState) return;
    setStatus('loading');
    setErrorMsg(null);
    try {
      const { idToken, accessToken } = await signInDesktopWithGooglePopup();
      if (!idToken && !accessToken) {
        throw new Error('Google did not return an authentication token. Please try again.');
      }
      setStatus('redirecting');
      const callbackUrl = new URL('http://127.0.0.1:' + port + '/callback');
      callbackUrl.searchParams.set('state', state);
      if (idToken) callbackUrl.searchParams.set('id_token', idToken);
      if (accessToken) callbackUrl.searchParams.set('access_token', accessToken);
      window.location.assign(callbackUrl.toString());
    } catch (err: unknown) {
      setStatus('error');
      const message =
        err instanceof Error ? err.message : 'Google Sign-In was cancelled or failed.';
      setErrorMsg(message);
    }
  }, [port, validState, state]);

  if (!port || !validState) {
    return (
      <main className="min-h-[70vh] flex items-center justify-center px-4 py-16">
        <div className="max-w-md w-full rounded-3xl border border-red-200 dark:border-red-900/60 bg-white dark:bg-[#0B1220] p-7 text-center space-y-3 shadow-lg">
          <h1 className="text-xl font-extrabold text-slate-900 dark:text-white">
            Invalid Desktop Sign-In Request
          </h1>
          <p className="text-sm text-slate-600 dark:text-slate-300">
            This page must be launched directly from the SKAVIA Desktop application.
          </p>
        </div>
      </main>
    );
  }

  return (
    <main className="min-h-[70vh] flex items-center justify-center px-4 py-16">
      <div className="max-w-md w-full rounded-3xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-[#0B1220] p-7 space-y-5 shadow-xl">
        <div className="flex items-center gap-3">
          <div className="h-11 w-11 rounded-2xl bg-blue-600/10 border border-blue-500/25 flex items-center justify-center text-blue-600 dark:text-sky-400">
            <ShieldCheck className="h-5 w-5" />
          </div>
          <div>
            <h1 className="text-lg font-extrabold text-slate-900 dark:text-white">
              SKAVIA Desktop Sign-In
            </h1>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Secure Google OAuth Loopback (127.0.0.1:{port})
            </p>
          </div>
        </div>

        <p className="text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
          Click below to authenticate with Google. After sign-in, this tab will securely return your session to the SKAVIA Desktop app.
        </p>

        {errorMsg && (
          <div className="rounded-2xl border border-red-200 dark:border-red-900/60 bg-red-50 dark:bg-red-950/30 p-3.5 text-xs text-red-700 dark:text-red-300">
            {errorMsg}
          </div>
        )}

        <button
          type="button"
          disabled={status === 'loading' || status === 'redirecting'}
          onClick={handleContinueWithGoogle}
          className="w-full inline-flex items-center justify-center gap-2.5 px-5 py-3 rounded-xl bg-[#003399] hover:bg-[#00287a] disabled:opacity-60 text-white text-sm font-bold transition"
        >
          {(status === 'loading' || status === 'redirecting') && (
            <Loader2 className="h-4 w-4 animate-spin" />
          )}
          <span>
            {status === 'redirecting'
              ? 'Returning to SKAVIA Desktop...'
              : status === 'loading'
                ? 'Waiting for Google Sign-In...'
                : 'Continue with Google'}
          </span>
        </button>
      </div>
    </main>
  );
}

export default function DesktopAuthPage() {
  return (
    <Suspense
      fallback={
        <main className="min-h-[70vh] flex items-center justify-center">
          <Loader2 className="h-6 w-6 animate-spin text-blue-600" />
        </main>
      }
    >
      <DesktopAuthContent />
    </Suspense>
  );
}
