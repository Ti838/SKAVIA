'use client';

import { useCallback, useEffect, useState } from 'react';
import { Briefcase, Building2, RefreshCw } from 'lucide-react';
import { getCurrentFirebaseIdToken } from '@/lib/firebase-client';
import { formatBdt } from '@/lib/formatters';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { useActivePortalRefresh } from '@/lib/use-active-portal-refresh';
import { EmptyPanel } from '@/components/ui/StatePanels';

interface CorporateProject {
  id: string;
  projectCode: string;
  title: string;
  branchName: string;
  progressPercent: number;
  status: string;
  totalBudget: number;
}

interface CorporateInvoice {
  paymentId: string;
  invoiceNumber: string;
  totalAmount: number;
  status: string;
  issuedAt: string;
}

export function BusinessPortalScreen() {
  const { t, language } = useTranslation();
  const [projects, setProjects] = useState<CorporateProject[]>([]);
  const [invoices, setInvoices] = useState<CorporateInvoice[]>([]);
  const [loading, setLoading] = useState(true);
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);

  const loadBusinessData = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    setError(null);
    try {
      const token = await getCurrentFirebaseIdToken();
      if (!token) {
        setIsAuthenticated(false);
        setProjects([]);
        setInvoices([]);
        return;
      }
      setIsAuthenticated(true);
      const res = await fetch('/api/public/portal?scope=business', {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as { error?: string };
        setError(body.error || 'Failed to load business projects and invoices.');
        return;
      }
      const data = (await res.json()) as {
        projects?: Array<Record<string, unknown>>;
        payments?: Array<Record<string, unknown>>;
      };

      const mappedProjects: CorporateProject[] = (data.projects ?? []).map((p) => {
        const tasks = Array.isArray(p.tasks) ? (p.tasks as Array<{ status?: string }>) : [];
        const completed = tasks.filter((tk) => tk.status === 'Completed').length;
        const progressPercent = tasks.length > 0 ? Math.round((completed / tasks.length) * 100) : 0;
        const br = p.branches as { name?: string } | Array<{ name?: string }> | null;
        const branchName = (Array.isArray(br) ? br[0]?.name : br?.name) || 'SKAVIA Corporate';
        const id = String(p.project_id ?? '');
        return {
          id,
          projectCode: id.slice(0, 8).toUpperCase(),
          title: String(p.title ?? 'Turnkey Project'),
          branchName,
          progressPercent,
          status: String(p.status ?? 'Planning'),
          totalBudget: Number(p.total_budget ?? 0),
        };
      });

      const mappedInvoices: CorporateInvoice[] = (data.payments ?? [])
        .filter((pay) => Boolean(pay.project_id))
        .map((pay) => {
          const inv = pay.invoices as { invoice_number?: string } | Array<{ invoice_number?: string }> | null;
          const invoiceNumber =
            (Array.isArray(inv) ? inv[0]?.invoice_number : inv?.invoice_number) ||
            String(pay.payment_id ?? '').slice(0, 8).toUpperCase();
          return {
            paymentId: String(pay.payment_id ?? ''),
            invoiceNumber,
            totalAmount: Number(pay.total_amount ?? 0),
            status: String(pay.status ?? 'Pending'),
            issuedAt: String(pay.paid_at ?? pay.created_at ?? '').slice(0, 10),
          };
        });

      setProjects(mappedProjects);
      setInvoices(mappedInvoices);
    } catch {
      setError('Network error while loading business portal data.');
    } finally {
      if (!silent) setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadBusinessData();
  }, [loadBusinessData]);
  useActivePortalRefresh(loadBusinessData);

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
            <span className="p-1.5 rounded-lg bg-indigo-500/10 text-indigo-600 dark:text-indigo-400">
              <Building2 className="h-5 w-5" />
            </span>
            <h1 className="text-xl sm:text-2xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
              {t.businessPortalTitle}
            </h1>
          </div>
          <p className="text-xs sm:text-sm" style={{ color: 'var(--text-secondary)' }}>
            {t.businessPortalSubtitle}
          </p>
        </div>

        <div className="flex items-center gap-2">
          <button
            type="button"
            disabled={loading}
            onClick={() => void loadBusinessData()}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border"
            style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            {loading ? 'Loading...' : 'Refresh'}
          </button>
          <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold bg-blue-500/10 text-blue-700 dark:text-blue-400 border border-blue-500/20">
            <Briefcase className="h-4 w-4" />
            {language === 'bn' ? 'কর্পোরেট এসএলএ চুক্তি' : 'Corporate SLA Contract'}
          </span>
        </div>
      </div>

      <div
        className="rounded-2xl border p-5 sm:p-6"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        {!loading && !isAuthenticated && (
          <div
            className="mb-4 rounded-xl border px-4 py-3 text-xs flex flex-wrap items-center justify-between gap-2"
            style={{
              backgroundColor: 'var(--bg-canvas)',
              borderColor: 'var(--border-subtle)',
              color: 'var(--text-secondary)',
            }}
          >
            <span>
              Sign in with your authorized Business / Organization account to view turnkey projects and VAT invoices.
            </span>
            <a
              href="/portal-login?target=/business-portal"
              className="font-semibold text-blue-700 dark:text-sky-400 underline shrink-0"
            >
              Sign In to Business Portal
            </a>
          </div>
        )}
        {error && (
          <div className="mb-4 rounded-xl border border-red-500/30 bg-red-500/10 px-4 py-3 text-xs text-red-700 dark:text-red-300 flex items-center justify-between gap-2">
            <span>{error}</span>
            <button
              type="button"
              onClick={() => void loadBusinessData()}
              className="font-semibold underline shrink-0"
            >
              Retry
            </button>
          </div>
        )}
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base sm:text-lg font-bold" style={{ color: 'var(--text-primary)' }}>
            {t.corporateProjects}
          </h2>
          <span
            className="text-xs px-2.5 py-0.5 rounded-full font-medium"
            style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-secondary)' }}
          >
            {projects.length} {language === 'bn' ? 'প্রকল্প' : 'Projects'}
          </span>
        </div>

        {projects.length === 0 ? (
          <EmptyPanel title={t.noProjectsTitle} description={t.noProjectsDesc} />
        ) : (
          <div className="space-y-4">
            {projects.map((p) => (
              <div
                key={p.id}
                className="rounded-xl border p-4 sm:p-5 space-y-3"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <span className="font-mono-code text-xs font-semibold px-2 py-0.5 rounded bg-indigo-500/10 text-indigo-600 dark:text-indigo-400">
                      {p.projectCode}
                    </span>
                    <h3 className="font-bold text-sm" style={{ color: 'var(--text-primary)' }}>
                      {p.title}
                    </h3>
                  </div>
                  <span className="text-xs font-medium px-2.5 py-0.5 rounded-full bg-slate-200 dark:bg-slate-800 text-slate-700 dark:text-slate-300 self-start sm:self-auto">
                    {p.branchName} · {formatBdt(p.totalBudget)}
                  </span>
                </div>

                <div>
                  <div className="flex justify-between text-xs mb-1" style={{ color: 'var(--text-muted)' }}>
                    <span>{language === 'bn' ? 'অগ্রগতি' : `Progress (${p.status})`}</span>
                    <span>{p.progressPercent}%</span>
                  </div>
                  <div className="h-2 w-full rounded-full bg-slate-200 dark:bg-slate-700 overflow-hidden">
                    <div
                      className="h-full bg-indigo-600 dark:bg-indigo-400 rounded-full transition-all duration-300"
                      style={{ width: `${p.progressPercent}%` }}
                    />
                  </div>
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
            {t.corporateBilling}
          </h2>
        </div>

        {invoices.length === 0 ? (
          <EmptyPanel
            title={language === 'bn' ? 'কোনো অমীমাংসিত চালান নেই' : 'No Pending Corporate Invoices'}
            description={
              language === 'bn'
                ? 'আপনার প্রতিষ্ঠানের সমস্ত মাসিক বিলিং বিবরণী এবং সরকারি ভ্যাট চালান এখানে উপলব্ধ হবে।'
                : 'All monthly consolidated billing statements and certified VAT invoices will appear here.'
            }
          />
        ) : (
          <div className="space-y-3">
            {invoices.map((inv) => (
              <div
                key={inv.paymentId}
                className="flex items-center justify-between rounded-xl border p-3.5 text-xs"
                style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
              >
                <div>
                  <p className="font-mono-code font-bold">{inv.invoiceNumber}</p>
                  <p style={{ color: 'var(--text-muted)' }}>{inv.issuedAt}</p>
                </div>
                <div className="text-right">
                  <p className="font-bold">{formatBdt(inv.totalAmount)}</p>
                  <p style={{ color: 'var(--text-secondary)' }}>{inv.status}</p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
