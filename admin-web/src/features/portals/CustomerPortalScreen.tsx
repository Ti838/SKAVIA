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
import { useActivePortalRefresh } from '@/lib/use-active-portal-refresh';
import { EmptyPanel } from '@/components/ui/StatePanels';
import { SupportTicketPanel } from './SupportTicketPanel';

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

interface VerifiedReceipt {
  receipt_id: string;
  payment_id: string;
  receipt_number: string;
  amount_bdt: number;
  currency: string;
  payment_method: string;
  gateway_tx_id: string;
  status: string;
  paid_at: string;
}

interface VerifiedCreditNote {
  credit_note_id: string;
  credit_note_number: string;
  refund_amount: number;
  currency: string;
  gateway_refund_id: string | null;
  issued_at: string;
}

export function CustomerPortalScreen() {
  const { t, language } = useTranslation();
  const [activeBookings, setActiveBookings] = useState<CustomerBooking[]>([]);
  const [pastBookings, setPastBookings] = useState<CustomerBooking[]>([]);
  const [receipts, setReceipts] = useState<VerifiedReceipt[]>([]);
  const [creditNotes, setCreditNotes] = useState<VerifiedCreditNote[]>([]);
  const [loading, setLoading] = useState(true);
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);

  const loadPortal = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) {
        setIsAuthenticated(false);
        setActiveBookings([]);
        setPastBookings([]);
        setReceipts([]);
        setCreditNotes([]);
        return;
      }
      setIsAuthenticated(true);
      const [res, recRes] = await Promise.all([
        fetch('/api/public/portal?scope=customer', {
          headers: { Authorization: `Bearer ${token}` },
        }),
        fetch('/api/public/receipts', {
          headers: { Authorization: `Bearer ${token}` },
        }),
      ]);
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        throw new Error(body.error || 'Failed to load bookings.');
      }
      const data = (await res.json()) as {
        customerBookings?: Array<Record<string, unknown>>;
      };
      if (recRes.ok) {
        const recBody = (await recRes.json()) as {
          receipts?: VerifiedReceipt[];
          creditNotes?: VerifiedCreditNote[];
        };
        setReceipts(recBody.receipts ?? []);
        setCreditNotes(recBody.creditNotes ?? []);
      }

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
      if (!silent) setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadPortal();
  }, [loadPortal]);
  useActivePortalRefresh(loadPortal);

  async function handleDownloadDocumentPdf(
    docId: string,
    docNumber: string,
    kind: 'receipt' | 'credit_note'
  ) {
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) throw new Error('Sign in required to download official PDF.');
      const res = await fetch(
        `/api/public/receipts/${encodeURIComponent(docId)}/pdf?kind=${kind}`,
        {
          headers: { Authorization: `Bearer ${token}` },
        }
      );
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        throw new Error(body.error || 'Official PDF unavailable.');
      }
      const blob = await res.blob();
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = `SKAVIA-${docNumber}.pdf`;
      link.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to download PDF.');
    }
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
        <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs text-red-700 dark:text-red-300 flex items-center justify-between gap-2">
          <span>{error}</span>
          <button
            type="button"
            onClick={() => void loadPortal()}
            className="font-semibold underline shrink-0"
          >
            Retry
          </button>
        </div>
      )}

      {!loading && !isAuthenticated && (
        <div
          className="rounded-xl border px-4 py-3 text-xs flex flex-wrap items-center justify-between gap-2"
          style={{
            backgroundColor: 'var(--bg-surface)',
            borderColor: 'var(--border-subtle)',
            color: 'var(--text-secondary)',
          }}
        >
          <span>
            Sign in with your verified SKAVIA account to view live customer bookings, arrival OTPs, and receipts.
          </span>
          <a
            href="/portal-login?target=/customer"
            className="font-semibold text-blue-700 dark:text-sky-400 underline shrink-0"
          >
            Sign In to Customer Portal
          </a>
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
                <span className="text-[11px] font-mono-code px-2.5 py-1 rounded-lg bg-slate-500/10">
                  {b.status}
                </span>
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
            Official Payment Receipts &amp; Credit Notes
          </h2>
          <span
            className="text-xs px-2.5 py-0.5 rounded-full font-medium"
            style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-secondary)' }}
          >
            {receipts.length} Verified
          </span>
        </div>

        {receipts.length === 0 && creditNotes.length === 0 ? (
          <EmptyPanel
            title="No Verified Receipts Yet"
            description="Official PDF receipts are generated exclusively after verified gateway payment settlement. Pending or cancelled bookings do not generate receipts."
          />
        ) : (
          <div className="space-y-3">
            {receipts.map((rec) => (
              <div
                key={rec.receipt_id}
                className="flex flex-wrap items-center justify-between gap-2 p-3.5 rounded-xl border"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div>
                  <p className="text-xs font-bold font-mono-code" style={{ color: 'var(--text-primary)' }}>
                    {rec.receipt_number} · {formatBdt(rec.amount_bdt)} ({rec.status})
                  </p>
                  <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                    {rec.payment_method} · Ref {rec.gateway_tx_id} · {rec.paid_at.slice(0, 10)}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() =>
                    void handleDownloadDocumentPdf(rec.receipt_id, rec.receipt_number, 'receipt')
                  }
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold border transition hover:bg-slate-50 dark:hover:bg-slate-800"
                  style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
                >
                  <Download className="h-3.5 w-3.5" />
                  <span>{t.downloadReceipt}</span>
                </button>
              </div>
            ))}
            {creditNotes.map((cn) => (
              <div
                key={cn.credit_note_id}
                className="flex flex-wrap items-center justify-between gap-2 p-3.5 rounded-xl border border-emerald-500/30 bg-emerald-500/5"
              >
                <div>
                  <p className="text-xs font-bold font-mono-code text-emerald-700 dark:text-emerald-300">
                    Credit Note {cn.credit_note_number} · {formatBdt(cn.refund_amount)}
                  </p>
                  <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                    Gateway Refund Ref {cn.gateway_refund_id || 'Verified'} · {cn.issued_at.slice(0, 10)}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() =>
                    void handleDownloadDocumentPdf(
                      cn.credit_note_id,
                      cn.credit_note_number,
                      'credit_note'
                    )
                  }
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold border border-emerald-500/40"
                >
                  <Download className="h-3.5 w-3.5" />
                  <span>Credit Note PDF</span>
                </button>
              </div>
            ))}
          </div>
        )}
      </div>

      {isAuthenticated && <SupportTicketPanel requesterRole="customer" />}
    </div>
  );
}
