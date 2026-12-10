'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertCircle,
  Banknote,
  CheckCircle2,
  Clock,
  KeyRound,
  MapPin,
  Power,
  ShieldCheck,
  Wrench,
} from 'lucide-react';
import { getCurrentFirebaseIdToken } from '@/lib/firebase-client';
import { formatBdt } from '@/lib/formatters';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { useActivePortalRefresh } from '@/lib/use-active-portal-refresh';
import { EmptyPanel } from '@/components/ui/StatePanels';
import { SupportTicketPanel } from './SupportTicketPanel';

interface DispatchItem {
  id: string;
  bookingRef: string;
  serviceTitle: string;
  customerName: string;
  location: string;
  scheduledTime: string;
  amountBdt: number;
  status: string;
}

export function WorkerConsoleScreen() {
  const { t, language } = useTranslation();
  const [isOnline, setIsOnline] = useState<boolean>(true);
  const [otpInput, setOtpInput] = useState<Record<string, string>>({});
  const [otpSuccess, setOtpSuccess] = useState<Record<string, boolean>>({});
  const [otpError, setOtpError] = useState<Record<string, string | null>>({});
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(true);
  const [consoleError, setConsoleError] = useState<string | null>(null);
  const [dispatches, setDispatches] = useState<DispatchItem[]>([]);
  const [wallet, setWallet] = useState({
    totalEarned: 0,
    inEscrow: 0,
    availablePayout: 0,
    refundRecoveryDueBalance: 0,
  });

  const loadConsole = useCallback(async () => {
    setConsoleError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) {
        setIsAuthenticated(false);
        setDispatches([]);
        return;
      }
      setIsAuthenticated(true);
      const res = await fetch('/api/public/portal?scope=worker', {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        setConsoleError(body.error || 'Failed to load worker console data.');
        return;
      }
      const data = (await res.json()) as {
        workerProfile?: { is_available?: boolean } | null;
        workerDispatches?: Array<Record<string, unknown>>;
        workerWallet?: {
          totalEarned?: number;
          inEscrow?: number;
          availablePayout?: number;
          refundRecoveryDueBalance?: number;
        };
      };
      if (data.workerProfile && typeof data.workerProfile.is_available === 'boolean') {
        setIsOnline(data.workerProfile.is_available);
      }
      if (data.workerWallet) {
        setWallet({
          totalEarned: Number(data.workerWallet.totalEarned ?? 0),
          inEscrow: Number(data.workerWallet.inEscrow ?? 0),
          availablePayout: Number(data.workerWallet.availablePayout ?? 0),
          refundRecoveryDueBalance: Number(data.workerWallet.refundRecoveryDueBalance ?? 0),
        });
      }
      const mapped: DispatchItem[] = (data.workerDispatches ?? []).map((d) => {
        const rawUser = d['users!service_requests_client_id_fkey'] ?? d.users;
        const u = Array.isArray(rawUser) ? rawUser[0] : rawUser;
        const notes = String(d.service_notes ?? '');
        const addrMatch = notes.match(/Addr:([^|]+)/i);
        const clientLoc = (u as { location?: string | null } | null)?.location?.trim();
        const location = (addrMatch?.[1]?.trim() || clientLoc || 'Location pending');
        const id = String(d.service_request_id ?? '');
        return {
          id,
          bookingRef: id.slice(0, 8).toUpperCase(),
          serviceTitle: notes.split('|')[0]?.trim() || 'Assigned Service',
          customerName: (u as { full_name?: string } | null)?.full_name || 'Customer',
          location,
          scheduledTime: d.scheduled_at ? String(d.scheduled_at).slice(0, 16).replace('T', ' ') : 'Today',
          amountBdt: Number(d.agreed_price ?? 0),
          status: String(d.status ?? 'Requested'),
        };
      });
      setDispatches(mapped);
    } catch {
      setConsoleError('Network error while loading worker dispatches.');
    }
  }, []);

  useEffect(() => {
    void loadConsole();
  }, [loadConsole]);
  useActivePortalRefresh(loadConsole);

  const handleToggleAvailability = async () => {
    setConsoleError(null);
    const token = await getCurrentFirebaseIdToken();
    if (!token) {
      setConsoleError('Sign in required to change worker availability.');
      return;
    }
    const next = !isOnline;
    try {
      const res = await fetch('/api/public/portal', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({ action: 'toggle_availability', isAvailable: next }),
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        setConsoleError(body.error || 'Could not update worker availability.');
        return;
      }
      setIsOnline(next);
    } catch {
      setConsoleError('Network error updating availability.');
    }
  };

  const handleVerifyOtp = async (dispatchId: string) => {
    const code = (otpInput[dispatchId] ?? '').trim();
    if (!/^\d{4}$/.test(code)) {
      setOtpError((prev) => ({
        ...prev,
        [dispatchId]: language === 'bn' ? '৪-ডিজিটের সংখ্যা প্রদান করুন' : 'Enter 4 valid digits',
      }));
      return;
    }

    const token = await getCurrentFirebaseIdToken();
    if (!token) {
      setOtpError((prev) => ({
        ...prev,
        [dispatchId]: 'Sign in required before verifying Job OTP.',
      }));
      return;
    }

    const res = await fetch('/api/public/portal', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        action: 'verify_otp',
        serviceRequestId: dispatchId,
        otp: code,
      }),
    });

    if (!res.ok) {
      const body = (await res.json().catch(() => ({}))) as { error?: string };
      setOtpError((prev) => ({
        ...prev,
        [dispatchId]: body.error || 'OTP verification failed.',
      }));
      return;
    }

    setOtpError((prev) => ({ ...prev, [dispatchId]: null }));
    setOtpSuccess((prev) => ({ ...prev, [dispatchId]: true }));
    await loadConsole();
  };

  return (
    <div className="space-y-6">
      <div
        className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-5 rounded-2xl border"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span className="p-1.5 rounded-lg bg-teal-500/10 text-teal-600 dark:text-teal-400">
              <Wrench className="h-5 w-5" />
            </span>
            <h1 className="text-xl sm:text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
              {t.workerConsoleTitle}
            </h1>
          </div>
          <p className="text-xs sm:text-sm" style={{ color: 'var(--text-secondary)' }}>
            {t.workerConsoleSubtitle}
          </p>
        </div>

        <div className="flex items-center gap-3">
          <button
            type="button"
            onClick={() => void handleToggleAvailability()}
            className={`sakuga-spring-tap inline-flex items-center gap-2 px-4 py-2 rounded-xl text-xs sm:text-sm font-semibold transition border ${
              isOnline
                ? 'bg-emerald-500/15 border-emerald-500/30 text-emerald-700 dark:text-emerald-300'
                : 'bg-slate-200/50 dark:bg-slate-800 border-slate-300 dark:border-slate-700 text-slate-600 dark:text-slate-400'
            }`}
          >
            <Power className={`h-4 w-4 ${isOnline ? 'text-emerald-600 dark:text-emerald-400' : 'text-slate-400'}`} />
            <span>{isOnline ? t.statusAvailable : t.statusOffline}</span>
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        {!isAuthenticated && (
          <div
            className="sm:col-span-3 rounded-xl border px-4 py-3 text-xs flex flex-wrap items-center justify-between gap-2"
            style={{
              backgroundColor: 'var(--bg-surface)',
              borderColor: 'var(--border-subtle)',
              color: 'var(--text-secondary)',
            }}
          >
            <span>
              Sign in with your verified SKAVIA Specialist account to view live job dispatches, arrival OTPs, and payouts.
            </span>
            <a
              href="/portal-login?target=/worker"
              className="font-semibold text-blue-700 dark:text-sky-400 underline shrink-0"
            >
              Sign In to Worker Portal
            </a>
          </div>
        )}
        {consoleError && (
          <div className="sm:col-span-3 rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs text-red-700 dark:text-red-300 flex items-center justify-between gap-2">
            <span>{consoleError}</span>
            <button
              type="button"
              onClick={() => void loadConsole()}
              className="font-semibold underline shrink-0"
            >
              Retry
            </button>
          </div>
        )}
        <div className="rounded-2xl border p-4 sm:p-5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <div className="flex items-center justify-between text-xs font-medium mb-1.5" style={{ color: 'var(--text-muted)' }}>
            <span>{t.totalEarned}</span>
            <Banknote className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
          </div>
          <p className="text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
            {formatBdt(wallet.totalEarned)}
          </p>
          <p className="text-[11px] mt-1" style={{ color: 'var(--text-muted)' }}>
            {language === 'bn' ? 'সম্পন্ন অর্ডারের নেট আয়' : 'Net income from completed jobs'}
          </p>
        </div>

        <div className="rounded-2xl border p-4 sm:p-5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <div className="flex items-center justify-between text-xs font-medium mb-1.5" style={{ color: 'var(--text-muted)' }}>
            <span>{t.inEscrow}</span>
            <ShieldCheck className="h-4 w-4 text-blue-600 dark:text-blue-400" />
          </div>
          <p className="text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
            {formatBdt(wallet.inEscrow)}
          </p>
          <p className="text-[11px] mt-1" style={{ color: 'var(--text-muted)' }}>
            {language === 'bn' ? 'চলমান সেবায় এসক্রো রিজার্ভ' : 'Protected in escrow for active tasks'}
          </p>
        </div>

        <div className="rounded-2xl border p-4 sm:p-5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <div className="flex items-center justify-between text-xs font-medium mb-1.5" style={{ color: 'var(--text-muted)' }}>
            <span>{t.availablePayout}</span>
            <CheckCircle2 className="h-4 w-4 text-teal-600 dark:text-teal-400" />
          </div>
          <p className="text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
            {formatBdt(wallet.availablePayout)}
          </p>
          <p className="text-[11px] mt-1" style={{ color: 'var(--text-muted)' }}>
            {language === 'bn' ? 'বিকাশ / ব্যাংক উত্তোলনের উপযোগী' : 'Ready for bKash or Bank payout'}
          </p>
        </div>
      </div>

      {wallet.refundRecoveryDueBalance > 0 && (
        <p className="-mt-5 text-xs" style={{ color: 'var(--text-muted)' }}>
          Refund recovery due: {formatBdt(wallet.refundRecoveryDueBalance)}. This is offset only from future verified earnings; no wallet balance is debited.
        </p>
      )}

      <div className="rounded-2xl border p-5 sm:p-6" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-bold" style={{ color: 'var(--text-primary)' }}>
            {t.assignedDispatches}
          </h2>
          <span className="text-xs px-2.5 py-0.5 rounded-full font-medium" style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-secondary)' }}>
            {dispatches.length} {language === 'bn' ? 'সক্রিয়' : 'Active'}
          </span>
        </div>

        {dispatches.length === 0 ? (
          <EmptyPanel title={t.noDispatchesTitle} description={t.noDispatchesDesc} />
        ) : (
          <div className="space-y-4">
            {dispatches.map((item) => {
              const isVerified = otpSuccess[item.id] || item.status === 'Completed';
              return (
                <div
                  key={item.id}
                  className="rounded-xl border p-4 sm:p-5 flex flex-col md:flex-row md:items-center justify-between gap-4"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <div className="space-y-1.5">
                    <div className="flex items-center gap-2">
                      <span className="font-mono-code text-xs font-semibold px-2 py-0.5 rounded bg-blue-500/10 text-blue-600 dark:text-blue-400">
                        {item.bookingRef}
                      </span>
                      <h3 className="font-bold text-sm" style={{ color: 'var(--text-primary)' }}>
                        {item.serviceTitle}
                      </h3>
                    </div>
                    <div className="flex flex-wrap items-center gap-3 text-xs" style={{ color: 'var(--text-secondary)' }}>
                      <span>{item.customerName}</span>
                      <span className="flex items-center gap-1">
                        <MapPin className="h-3.5 w-3.5" />
                        {item.location}
                      </span>
                      <span className="flex items-center gap-1">
                        <Clock className="h-3.5 w-3.5" />
                        {item.scheduledTime}
                      </span>
                    </div>
                  </div>

                  <div className="flex items-center gap-2">
                    {isVerified ? (
                      <div className="flex items-center gap-1.5 text-xs font-semibold text-emerald-600 dark:text-emerald-400 px-3 py-2 rounded-lg bg-emerald-500/10">
                        <CheckCircle2 className="h-4 w-4" />
                        <span>{language === 'bn' ? 'আগমন ওটিপি যাচাইকৃত' : 'Handshake Verified'}</span>
                      </div>
                    ) : (
                      <div className="flex items-center gap-2">
                        <div className="relative">
                          <KeyRound className="h-4 w-4 absolute left-2.5 top-2.5 text-slate-400" />
                          <input
                            type="text"
                            maxLength={4}
                            value={otpInput[item.id] ?? ''}
                            onChange={(e) =>
                              setOtpInput((prev) => ({
                                ...prev,
                                [item.id]: e.target.value.replace(/\D/g, ''),
                              }))
                            }
                            placeholder="4-digit OTP"
                            className="w-28 pl-8 pr-2 py-1.5 text-xs font-mono-code rounded-lg border outline-none focus:ring-1 focus:ring-blue-500"
                            style={{
                              backgroundColor: 'var(--bg-surface)',
                              borderColor: 'var(--border-subtle)',
                              color: 'var(--text-primary)',
                            }}
                          />
                        </div>
                        <button
                          type="button"
                          onClick={() => void handleVerifyOtp(item.id)}
                          className="px-3 py-1.5 rounded-lg text-xs font-semibold text-white transition hover:opacity-95"
                          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                        >
                          {t.verifyOtpAction}
                        </button>
                      </div>
                    )}
                  </div>
                  {otpError[item.id] && (
                    <p className="text-[11px] text-red-500 flex items-center gap-1 mt-1">
                      <AlertCircle className="h-3.5 w-3.5" />
                      {otpError[item.id]}
                    </p>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>

      {isAuthenticated && <SupportTicketPanel requesterRole="worker" />}
    </div>
  );
}
