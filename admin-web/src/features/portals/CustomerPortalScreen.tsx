'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  Download,
  FileText,
  KeyRound,
  RefreshCw,
  ShieldCheck,
  UserCheck,
} from 'lucide-react';
import { getCurrentFirebaseIdToken } from '@/lib/firebase-client';
import { formatBdt } from '@/lib/formatters';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { EmptyPanel } from '@/components/ui/StatePanels';

interface CustomerBooking {
  id: string;
  bookingRef: string;
  serviceTitle: string;
  workerName: string;
  scheduledAt: string;
  status: string;
  amountBdt: number;
  arrivalOtp: string;
}

export function CustomerPortalScreen() {
  const { t, language } = useTranslation();
  const [activeBookings, setActiveBookings] = useState<CustomerBooking[]>([]);
  const [pastBookings, setPastBookings] = useState<CustomerBooking[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadPortal = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) {
        setActiveBookings([]);
        setPastBookings([]);
        return;
      }
      const res = await fetch('/api/public/portal', {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        throw new Error(body.error || 'Failed to load bookings.');
      }
      const data = (await res.json()) as {
        customerBookings?: Array<Record<string, unknown>>;
      };

      const active: CustomerBooking[] = [];
      const past: CustomerBooking[] = [];
      for (const row of data.customerBookings ?? []) {
        const wp = row.worker_profiles as
          | { users?: { full_name?: string } | Array<{ full_name?: string }> }
          | Array<{ users?: { full_name?: string } | Array<{ full_name?: string }> }>
          | null;
        const wpObj = Array.isArray(wp) ? wp[0] : wp;
        const wu = wpObj?.users
          ? Array.isArray(wpObj.users)
            ? wpObj.users[0]
            : wpObj.users
          : null;
        const otpRaw = row.service_request_otps as
          | { otp_code?: string }
          | Array<{ otp_code?: string }>
          | null;
        const otpObj = Array.isArray(otpRaw) ? otpRaw[0] : otpRaw;

        const id = String(row.service_request_id ?? '');
        const status = String(row.status ?? 'Requested');
        const notes = String(row.service_notes ?? '');
        const item: CustomerBooking = {
          id,
          bookingRef: id.slice(0, 8).toUpperCase(),
          serviceTitle: notes.split('|')[0]?.trim() || 'On-Demand Technical Service',
          workerName: wu?.full_name || 'Assigned Specialist',
          scheduledAt: row.scheduled_at ? String(row.scheduled_at).slice(0, 16).replace('T', ' ') : 'Scheduled',
          status,
          amountBdt: Number(row.agreed_price ?? 0),
          arrivalOtp: otpObj?.otp_code || '----',
        };
        if (status === 'Completed' || status === 'Canceled' || status === 'Cancelled') {
          past.push(item);
        } else {
          active.push(item);
        }
      }
      setActiveBookings(active);
      setPastBookings(past);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to fetch portal bookings.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadPortal();
  }, [loadPortal]);

  function handleDownloadReceipt(b: CustomerBooking) {
    const content = [
      `SKAVIA Service Receipt (${b.bookingRef})`,
      `Service: ${b.serviceTitle}`,
      `Specialist: ${b.workerName}`,
      `Status: ${b.status}`,
      `Amount: ${formatBdt(b.amountBdt)}`,
      `Date: ${b.scheduledAt}`,
    ].join('\n');
    const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `SKAVIA-Receipt-${b.bookingRef}.txt`;
    link.click();
    URL.revokeObjectURL(url);
  }

  return (
    <div className="space-y-6">
      <div
        className="p-5 rounded-2xl border flex flex-col sm:flex-row sm:items-center justify-between gap-4"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span className="p-1.5 rounded-lg bg-blue-500/10 text-blue-600 dark:text-blue-400">
              <UserCheck className="h-5 w-5" />
            </span>
            <h1 className="text-xl sm:text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
              {t.customerPortalTitle}
            </h1>
          </div>
          <p className="text-xs sm:text-sm" style={{ color: 'var(--text-secondary)' }}>
            {t.customerPortalSubtitle}
          </p>
        </div>

        <div className="flex items-center gap-2">
          <button
            type="button"
            disabled={loading}
            onClick={() => void loadPortal()}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border"
            style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            {loading ? 'Loading...' : 'Refresh'}
          </button>
          <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold bg-emerald-500/10 text-emerald-700 dark:text-emerald-400 border border-emerald-500/20">
            <ShieldCheck className="h-4 w-4" />
            {t.escrowProtected}
          </span>
        </div>
      </div>

      {error && (
        <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs text-red-700 dark:text-red-300">
          {error}
        </div>
      )}

      <div
        className="rounded-2xl border p-5 sm:p-6"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-bold" style={{ color: 'var(--text-primary)' }}>
            {t.activeRequests}
          </h2>
          <span
            className="text-xs px-2.5 py-0.5 rounded-full font-medium"
            style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-secondary)' }}
          >
            {activeBookings.length} {language === 'bn' ? 'চলমান' : 'Active'}
          </span>
        </div>

        {activeBookings.length === 0 ? (
          <EmptyPanel title={t.noRequestsTitle} description={t.noRequestsDesc} />
        ) : (
          <div className="space-y-4">
            {activeBookings.map((b) => (
              <div
                key={b.id}
                className="rounded-xl border p-4 sm:p-5 flex flex-col md:flex-row md:items-center justify-between gap-4"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="space-y-1.5">
                  <div className="flex items-center gap-2">
                    <span className="font-mono-code text-xs font-semibold px-2 py-0.5 rounded bg-blue-500/10 text-blue-600 dark:text-blue-400">
                      {b.bookingRef}
                    </span>
                    <h3 className="font-bold text-sm" style={{ color: 'var(--text-primary)' }}>
                      {b.serviceTitle}
                    </h3>
                  </div>
                  <p className="text-xs" style={{ color: 'var(--text-secondary)' }}>
                    {language === 'bn' ? 'নিয়োজিত টেকনিশিয়ান:' : 'Assigned Specialist:'} {b.workerName} · {b.scheduledAt} · {formatBdt(b.amountBdt)}
                  </p>
                </div>

                <div className="p-3.5 rounded-xl border border-blue-200 dark:border-blue-900/60 bg-blue-50/50 dark:bg-blue-950/20 max-w-sm">
                  <div className="flex items-center gap-2 text-xs font-semibold text-blue-800 dark:text-blue-300 mb-1">
                    <KeyRound className="h-4 w-4" />
                    <span>
                      {t.yourArrivalOtp}:{' '}
                      <strong className="font-mono-code text-base text-blue-700 dark:text-blue-400">
                        {b.arrivalOtp}
                      </strong>
                    </span>
                  </div>
                  <p className="text-[11px] leading-relaxed text-blue-700/80 dark:text-blue-300/70">
                    {t.shareOtpWithWorker}
                  </p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      <div
        className="rounded-2xl border p-5 sm:p-6"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-bold" style={{ color: 'var(--text-primary)' }}>
            {t.completedBookings}
          </h2>
          <span
            className="text-xs px-2.5 py-0.5 rounded-full font-medium"
            style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-secondary)' }}
          >
            {pastBookings.length} {language === 'bn' ? 'সম্পন্ন' : 'Completed'}
          </span>
        </div>

        {pastBookings.length === 0 ? (
          <EmptyPanel
            title={language === 'bn' ? 'কোনো পূর্ববর্তী অর্ডার নেই' : 'No Past Orders Recorded'}
            description={
              language === 'bn'
                ? 'আপনার সম্পন্ন সেবাসমূহ ও অফিসিয়াল ট্যাক্স রসিদ এখানে সংরক্ষিত হবে।'
                : 'Your completed service orders and certified VAT invoices will appear here upon job signoff.'
            }
          />
        ) : (
          <div className="space-y-3">
            {pastBookings.map((b) => (
              <div
                key={b.id}
                className="flex items-center justify-between p-3.5 rounded-xl border"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="flex items-center gap-3">
                  <FileText className="h-5 w-5 text-slate-400" />
                  <div>
                    <p className="text-xs font-bold" style={{ color: 'var(--text-primary)' }}>
                      {b.serviceTitle} ({b.bookingRef}) · {formatBdt(b.amountBdt)}
                    </p>
                    <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                      {b.scheduledAt} · {b.status}
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => handleDownloadReceipt(b)}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold border transition hover:bg-slate-50 dark:hover:bg-slate-800"
                  style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
                >
                  <Download className="h-3.5 w-3.5" />
                  <span>{t.downloadReceipt}</span>
                </button>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
