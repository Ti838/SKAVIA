'use client';

import { Suspense, useEffect, useMemo } from 'react';
import { useSearchParams } from 'next/navigation';
import { Loader2, ShieldCheck } from 'lucide-react';

const FIREBASE_DESKTOP_AUTH_URL = 'https://skavia-113a3.firebaseapp.com/desktop-auth.html';

function DesktopAuthContent() {
  const searchParams = useSearchParams();
  const portRaw = searchParams.get('port') || '';
  const state = searchParams.get('state') || '';

  const port = useMemo(() => {
    const num = Number.parseInt(portRaw, 10);
    return Number.isInteger(num) && num >= 1024 && num <= 65535 ? num : null;
  }, [portRaw]);

  const validState = useMemo(() => /^[a-zA-Z0-9_-]{16,128}$/.test(state), [state]);

  useEffect(() => {
    if (!port || !validState) return;
    const target = new URL(FIREBASE_DESKTOP_AUTH_URL);
    target.searchParams.set('port', String(port));
    target.searchParams.set('state', state);
    window.location.replace(target.toString());
  }, [port, validState, state]);

  if (!port || !validState) {
    return (
      <main className="min-h-[70vh] flex items-center justify-center px-4 py-16">
        <div className="max-w-md w-full rounded-2xl border border-red-200 dark:border-red-900/60 bg-white dark:bg-[#0B1220] p-7 text-center space-y-3 shadow-sm">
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
      <div className="max-w-md w-full rounded-2xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-[#0B1220] p-7 space-y-4 shadow-sm text-center">
        <div className="mx-auto h-11 w-11 rounded-2xl bg-blue-600/10 border border-blue-500/25 flex items-center justify-center text-blue-600 dark:text-sky-400">
          <ShieldCheck className="h-5 w-5" />
        </div>
        <h1 className="text-lg font-extrabold text-slate-900 dark:text-white">
          Connecting to Google Sign-In...
        </h1>
        <p className="text-xs text-slate-500 dark:text-slate-400 flex items-center justify-center gap-2">
          <Loader2 className="h-3.5 w-3.5 animate-spin" />
          <span>Forwarding securely to SKAVIA Auth (127.0.0.1:{port})</span>
        </p>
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
