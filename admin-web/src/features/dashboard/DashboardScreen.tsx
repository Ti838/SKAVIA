'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  BadgeCheck,
  Building2,
  CalendarClock,
  CreditCard,
  Scale,
  ShieldAlert,
  Users,
} from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatBdt, formatDateTime } from '@/lib/formatters';
import type { DashboardMetricsDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { KpiCard } from '@/components/ui/KpiCard';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { HeroAtmosphere } from '@/features/public-website/components/HeroAtmosphere';

export default function DashboardScreen() {
  const { session, selectedBranchId } = useAdminSession();
  const { isBengali } = useTranslation();
  const [metrics, setMetrics] = useState<DashboardMetricsDto | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<{ message: string; code?: string; correlationId?: string } | null>(
    null
  );

  const loadMetrics = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId
        ? `?branchId=${encodeURIComponent(selectedBranchId)}`
        : '';
      const res = await apiFetch<{ metrics: DashboardMetricsDto }>(
        `/api/admin/dashboard${qs}`
      );
      setMetrics(res.metrics);
    } catch (err) {
      if (err instanceof AdminApiError) {
        setError({
          message: err.message,
          code: err.code,
          correlationId: err.correlationId,
        });
      } else {
        setError({
          message: err instanceof Error ? err.message : 'Failed loading dashboard.',
        });
      }
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId]);

  useEffect(() => {
    void loadMetrics();
  }, [loadMetrics]);

  const isSuper = session.primaryRole === 'Super Admin';
  const canSeeGlobalFinance = session.effectivePermissions.includes('payment.view');
  const canSeeAudit = session.effectivePermissions.includes('security.audit.view');

  const branchCols: TableColumn<DashboardMetricsDto['branchBreakdown'][number]>[] = [
    {
      key: 'code',
      header: isBengali ? 'কোড' : 'Code',
      render: (r) => <span className="font-mono-code font-semibold">{r.code}</span>,
    },
    { key: 'name', header: isBengali ? 'শাখার নাম' : 'Branch Name', render: (r) => r.name },
    {
      key: 'workers',
      header: isBengali ? 'স্পেশালিস্ট' : 'Specialists',
      align: 'right',
      render: (r) => r.workersCount,
    },
    {
      key: 'bookings',
      header: isBengali ? 'সক্রিয় বুকিং' : 'Active Bookings',
      align: 'right',
      render: (r) => r.activeBookings,
    },
    {
      key: 'volume',
      header: isBengali ? 'সম্পন্ন ভলিউম' : 'Paid so far',
      align: 'right',
      render: (r) => formatBdt(r.volumeBdt),
    },
  ];

  return (
    <div className="space-y-6">
      <div className="relative flex flex-wrap items-center justify-between gap-4 overflow-hidden rounded-3xl px-6 py-7 text-white sm:px-8 sm:py-9">
        <HeroAtmosphere dark={false} />
        <div className="relative z-10">
          <h1 className="font-heading text-3xl font-extrabold tracking-tight sm:text-4xl">
            {session.primaryRole === 'Super Admin'
              ? isBengali
                ? 'এক নজরে'
                : 'Overview'
              : session.primaryRole === 'Company Admin'
                ? isBengali
                  ? 'কোম্পানির অবস্থা'
                  : 'Company overview'
                : isBengali
                  ? 'শাখার অবস্থা'
                  : 'Branch overview'}
          </h1>
          <p className="mt-1.5 text-base text-blue-50">
            {isBengali ? `${session.fullName} হিসেবে লগইনকৃত` : `Signed in as ${session.fullName}`} ({session.primaryRole})
          </p>
        </div>

        <span className="relative z-10 rounded-full bg-white px-3.5 py-1.5 text-sm font-semibold text-[#0134AB]">
          {
            session.branchScoped
              ? isBengali
                ? 'শাখা ভিত্তিক সীমাবদ্ধ'
                : 'Your branch'
              : isBengali
                ? 'কোম্পানি ওয়াইড'
                : 'Whole company'
          }
        </span>
      </div>

      {loading && <LoadingPanel />}
      {error && (
        <ErrorPanel
          message={error.message}
          code={error.code}
          correlationId={error.correlationId}
          onRetry={() => void loadMetrics()}
        />
      )}

      {!loading && !error && metrics && (
        <>
          <section className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            <KpiCard
              label={isBengali ? 'সক্রিয় বুকিং' : 'Active Bookings'}
              value={metrics.activeBookings}
              subtitle={isBengali ? 'অনুরোধকৃত, গৃহীত ও চলমান' : 'Requested, Accepted & In Progress'}
              href="/bookings"
              tone="royal"
              icon={<CalendarClock className="h-4 w-4" />}
            />
            <KpiCard
              label={isBengali ? 'অপেক্ষমান কেওয়াইসি রিভিউ' : 'Profiles to review'}
              value={metrics.pendingVerifications}
              subtitle={
                isBengali
                  ? `${metrics.verifiedWorkers} যাচাইকৃত / ${metrics.totalWorkers} স্পেশালিস্ট`
                  : `${metrics.verifiedWorkers} verified / ${metrics.totalWorkers} specialists`
              }
              href="/verifications"
              tone="peach"
              icon={<BadgeCheck className="h-4 w-4" />}
            />
            <KpiCard
              label={isBengali ? 'উন্মুক্ত বিরোধ' : 'Open Disputes'}
              value={metrics.openDisputes}
              subtitle={isBengali ? 'মধ্যস্থতা পর্যালোচনা প্রয়োজন' : 'Need a decision'}
              href="/disputes"
              tone={metrics.openDisputes > 0 ? 'danger' : 'neutral'}
              icon={<Scale className="h-4 w-4" />}
            />
            {canSeeGlobalFinance ? (
              <KpiCard
                label={isBengali ? 'সম্পন্ন ভলিউম' : 'Paid so far'}
                value={formatBdt(metrics.completedPaymentsVolume)}
                subtitle={
                  isBengali
                    ? `${metrics.pendingFinancialApprovals} মেকার-চেকার অনুমোদন অপেক্ষমান`
                    : `${metrics.pendingFinancialApprovals} approvals pending`
                }
                href="/finance"
                tone="aqua"
                icon={<CreditCard className="h-4 w-4" />}
              />
            ) : (
              <KpiCard
                label={isBengali ? 'দৃশ্যমান গ্রাহক' : 'Visible Customers'}
                value={metrics.totalCustomers}
                subtitle={
                  isBengali
                    ? 'আপনার শাখার আওতাধীন গ্রাহকবৃন্দ'
                    : 'Customers served within your branch scope'
                }
                href="/customers"
                tone="sky"
                icon={<Users className="h-4 w-4" />}
              />
            )}
          </section>

          {isSuper && (
            <section className="grid grid-cols-1 sm:grid-cols-3 gap-4">
              <KpiCard
                label={isBengali ? 'মোট গ্রাহক' : 'Total Customers'}
                value={metrics.totalCustomers}
                subtitle={
                  isBengali
                    ? 'ব্যক্তিগত, বিজনেস ও সংস্থা'
                    : 'Individual, Business Client & Organization'
                }
                href="/customers"
                tone="sky"
                icon={<Users className="h-4 w-4" />}
              />
              <KpiCard
                label={isBengali ? 'পেন্ডিং মেকার-চেকার' : 'Waiting for approval'}
                value={metrics.pendingFinancialApprovals}
                subtitle={isBengali ? 'পেআউট, রিফান্ড ও কমিশন' : 'Payouts, refunds and fees'}
                href="/finance"
                tone="peach"
                icon={<AlertTriangle className="h-4 w-4" />}
              />
              <KpiCard
                label={isBengali ? 'উন্মুক্ত সিকিউরিটি ইনসিডেন্ট' : 'Open Security Incidents'}
                value={metrics.openSecurityIncidents}
                subtitle={isBengali ? 'সক্রিয় তদন্ত ও নিয়ন্ত্রণ' : 'Being looked into'}
                href="/security"
                tone={metrics.openSecurityIncidents > 0 ? 'danger' : 'aqua'}
                icon={<ShieldAlert className="h-4 w-4" />}
              />
            </section>
          )}

          <section className="space-y-3">
            <div className="flex items-center gap-2">
              <Building2 className="h-4 w-4 text-blue-600" />
              <h2 className="text-base font-semibold" style={{ color: 'var(--text-primary)' }}>
                {isBengali ? 'শাখাগুলো' : 'Branches'}
              </h2>
            </div>
            <DataTable
              columns={branchCols}
              rows={metrics.branchBreakdown}
              rowKey={(r) => r.branch_id}
              emptyTitle={isBengali ? 'অনুমোদিত কোনো শাখা পাওয়া যায়নি' : 'No authorized branches found'}
              emptyDescription={
                isBengali
                  ? 'অ্যাডমিন শাখা দায়িত্ব অথবা ফিল্টার চেক করুন।'
                  : 'Check the branch filter or your branch access.'
              }
            />
          </section>

          {canSeeAudit && (
            <section className="space-y-3">
              <h2 className="text-base font-semibold" style={{ color: 'var(--text-primary)' }}>
                {isBengali
                  ? 'সাম্প্রতিক কাজ'
                  : 'Recent activity'}
              </h2>
              <div
                className="rounded-2xl border divide-y"
                style={{
                  backgroundColor: 'var(--bg-surface)',
                  borderColor: 'var(--border-subtle)',
                }}
              >
                {metrics.recentAuditLogs.length === 0 ? (
                  <p className="p-6 text-xs" style={{ color: 'var(--text-muted)' }}>
                    {isBengali
                      ? 'এখনও কোনো অডিট ইভেন্ট রেকর্ড করা হয়নি।'
                      : 'No audit events recorded yet.'}
                  </p>
                ) : (
                  metrics.recentAuditLogs.map((log) => (
                    <div
                      key={log.audit_id}
                      className="px-4 py-3 flex flex-wrap items-center justify-between gap-2 text-xs"
                    >
                      <div className="min-w-0">
                        <span className="font-semibold text-[var(--brand-primary)]">
                          {log.action}
                        </span>{' '}
                        <span style={{ color: 'var(--text-secondary)' }}>
                          on {log.entity_type} {log.entity_id ? `(${log.entity_id})` : ''}
                        </span>
                      </div>
                      <span className="tabular-nums" style={{ color: 'var(--text-muted)' }}>
                        {formatDateTime(log.created_at)}
                      </span>
                    </div>
                  ))
                )}
              </div>
            </section>
          )}
        </>
      )}
    </div>
  );
}

