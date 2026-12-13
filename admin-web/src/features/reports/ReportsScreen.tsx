'use client';

import { useCallback, useEffect, useState } from 'react';
import { Download } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatBdt } from '@/lib/formatters';
import type { DashboardMetricsDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

interface ReportAccountingSummary {
  isBalanced: boolean;
  profitAndLoss: {
    totalRevenueBdt: number;
    totalExpensesBdt: number;
    netOperatingSurplusBdt: number;
  };
  balanceSheet: {
    totalAssetsBdt: number;
    totalLiabilitiesBdt: number;
  };
}

export default function ReportsPage() {
  const { session, selectedBranchId } = useAdminSession();
  const [metrics, setMetrics] = useState<DashboardMetricsDto | null>(null);
  const [accounting, setAccounting] = useState<ReportAccountingSummary | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const canViewFinance = session.effectivePermissions.includes('payment.view');

  const loadReports = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
      const [repRes, accRes] = await Promise.all([
        apiFetch<{ metrics: DashboardMetricsDto }>(`/api/admin/reports${qs}`),
        canViewFinance
          ? apiFetch<{ accounting: ReportAccountingSummary }>(`/api/admin/finance/accounting${qs}`).catch(() => null)
          : Promise.resolve(null),
      ]);
      setMetrics(repRes.metrics);
      setAccounting(accRes?.accounting ?? null);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading reports.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, canViewFinance]);

  useEffect(() => {
    void loadReports();
  }, [loadReports]);

  const exportUrl = `/api/admin/reports?format=csv${
    selectedBranchId ? `&branchId=${encodeURIComponent(selectedBranchId)}` : ''
  }`;

  const columns: TableColumn<DashboardMetricsDto['branchBreakdown'][number]>[] = [
    { key: 'code', header: 'Code', render: (r) => <span className="font-mono-code">{r.code}</span> },
    { key: 'name', header: 'Branch', render: (r) => r.name },
    { key: 'workers', header: 'Specialists', align: 'right', render: (r) => r.workersCount },
    { key: 'bookings', header: 'Active Bookings', align: 'right', render: (r) => r.activeBookings },
    { key: 'volume', header: 'Revenue Volume', align: 'right', render: (r) => formatBdt(r.volumeBdt) },
  ];

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Operational &amp; Financial Reports</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            Audited CSV export and live P&amp;L / balance statements respect branch isolation.
          </p>
        </div>

        <a
          href={exportUrl}
          className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
        >
          <Download className="h-4 w-4" />
          Export Authorized CSV
        </a>
      </div>

      {accounting && (
        <section className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          <div className="rounded-xl border p-4" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Recognized Revenue</p>
            <p className="text-xl font-bold mt-1">{formatBdt(accounting.profitAndLoss.totalRevenueBdt)}</p>
          </div>
          <div className="rounded-xl border p-4" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Operating Expenses</p>
            <p className="text-xl font-bold mt-1">{formatBdt(accounting.profitAndLoss.totalExpensesBdt)}</p>
          </div>
          <div className="rounded-xl border p-4" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Net Operating Surplus</p>
            <p className="text-xl font-bold mt-1">{formatBdt(accounting.profitAndLoss.netOperatingSurplusBdt)}</p>
          </div>
          <div className="rounded-xl border p-4" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Escrow &amp; Worker Liabilities</p>
            <p className="text-xl font-bold mt-1">{formatBdt(accounting.balanceSheet.totalLiabilitiesBdt)}</p>
          </div>
        </section>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadReports()} />}

      {loading || !metrics ? (
        <LoadingPanel />
      ) : (
        <DataTable
          columns={columns}
          rows={metrics.branchBreakdown}
          rowKey={(r) => r.branch_id}
        />
      )}
    </div>
  );
}
