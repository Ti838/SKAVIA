'use client';

import { Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import { useSearchParams } from 'next/navigation';
import { Loader2, ShieldCheck } from 'lucide-react';
import {
  consumeDesktopGoogleRedirectResult,
  signInDesktopWithGooglePopup,
  startDesktopGoogleRedirect,
} from '@/lib/firebase-client';

const STORAGE_PORT_KEY = 'skavia_desktop_auth_port';
const STORAGE_STATE_KEY = 'skavia_desktop_auth_state';

function DesktopAuthContent() {
  const searchParams = useSearchParams();
  const [storedPort, setStoredPort] = useState<string>('');
  const [storedState, setStoredState] = useState<string>('');

  const queryPort = searchParams.get('port') || '';
  const queryState = searchParams.get('state') || '';

  useEffect(() => {
    try {
      if (queryPort && queryState) {
        sessionStorage.setItem(STORAGE_PORT_KEY, queryPort);
        sessionStorage.setItem(STORAGE_STATE_KEY, queryState);
      } else {
        setStoredPort(sessionStorage.getItem(STORAGE_PORT_KEY) || '');
        setStoredState(sessionStorage.getItem(STORAGE_STATE_KEY) || '');
      }
    } catch {
      // Ignore storage restrictions
    }
  }, [queryPort, queryState]);

  const portRaw = queryPort || storedPort;
  const state = queryState || storedState;

  const port = useMemo(() => {
    const num = Number.parseInt(portRaw, 10);
    return Number.isInteger(num) && num >= 1024 && num <= 65535 ? num : null;
  }, [portRaw]);

  const validState = useMemo(() => /^[a-zA-Z0-9_-]{16,128}$/.test(state), [state]);
  const [status, setStatus] = useState<'idle' | 'loading' | 'redirecting' | 'error'>('idle');
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const forwardTokensToDesktop = useCallback(
    (tokens: { idToken: string | null; accessToken: string | null }) => {
      if (!port || !validState) return;
      if (!tokens.idToken && !tokens.accessToken) {
        throw new Error('Google did not return an authentication token. Please try again.');
      }
      setStatus('redirecting');
      try {
        sessionStorage.removeItem(STORAGE_PORT_KEY);
        sessionStorage.removeItem(STORAGE_STATE_KEY);
      } catch {
        // Ignore storage restrictions
      }
      const callbackUrl = new URL('http://127.0.0.1:' + port + '/callback');
      callbackUrl.searchParams.set('state', state);
      if (tokens.idToken) callbackUrl.searchParams.set('id_token', tokens.idToken);
      if (tokens.accessToken) callbackUrl.searchParams.set('access_token', tokens.accessToken);
      window.location.assign(callbackUrl.toString());
    },
    [port, validState, state]
  );

  // Complete signInWithRedirect flow if returning from Google OAuth
  useEffect(() => {
    if (!port || !validState) return;
    let cancelled = false;
    (async () => {
      try {
        const redirectTokens = await consumeDesktopGoogleRedirectResult();
        if (!cancelled && redirectTokens) {
          forwardTokensToDesktop(redirectTokens);
        }
      } catch (err: unknown) {
        if (!cancelled) {
          setStatus('error');
          setErrorMsg(
            err instanceof Error ? err.message : 'Google Sign-In redirect failed. Please try again.'
          );
        }
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [port, validState, forwardTokensToDesktop]);

  const handleContinueWithGoogle = useCallback(async () => {
    if (!port || !validState) return;
    setStatus('loading');
    setErrorMsg(null);
    try {
      sessionStorage.setItem(STORAGE_PORT_KEY, String(port));
      sessionStorage.setItem(STORAGE_STATE_KEY, state);
      const res = await signInDesktopWithGooglePopup();
      if (res.redirected) {
        setStatus('redirecting');
        return;
      }
      forwardTokensToDesktop(res);
    } catch (err: unknown) {
      setStatus('error');
      const message =
        err instanceof Error ? err.message : 'Google Sign-In was cancelled or failed.';
      setErrorMsg(message);
    }
  }, [port, validState, state, forwardTokensToDesktop]);

  const handleFullPageRedirect = useCallback(async () => {
    if (!port || !validState) return;
    setStatus('redirecting');
    setErrorMsg(null);
    try {
      sessionStorage.setItem(STORAGE_PORT_KEY, String(port));
      sessionStorage.setItem(STORAGE_STATE_KEY, state);
      await startDesktopGoogleRedirect();
    } catch (err: unknown) {
      setStatus('error');
      setErrorMsg(
        err instanceof Error ? err.message : 'Could not start Google Sign-In redirect.'
      );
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

        <button
          type="button"
          disabled={status === 'loading' || status === 'redirecting'}
          onClick={handleFullPageRedirect}
          className="w-full text-center text-xs font-semibold text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-200 underline underline-offset-4 transition"
        >
          Popup blocked? Use full-page Google Sign-In instead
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
