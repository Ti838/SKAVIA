'use client';

import { formatBdt, formatDateTime } from '@/lib/formatters';
import type { FinanceLedgerDto } from '@/lib/types';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { StatusBadge } from '@/components/ui/StatusBadge';

const paymentCols: TableColumn<FinanceLedgerDto['payments'][number]>[] = [
  {
    key: 'invoice',
    header: 'Invoice / Tx',
    render: (r) => (
      <div>
        <p className="font-mono-code font-semibold text-xs">
          {r.invoice_number || r.payment_id.slice(0, 8)}
        </p>
        <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
          {r.gateway_name || 'Pending'} {r.gateway_tx_id ? `· ${r.gateway_tx_id}` : ''}
        </p>
      </div>
    ),
  },
  { key: 'client', header: 'Client', render: (r) => r.client_name },
  {
    key: 'amount',
    header: 'Total (BDT)',
    align: 'right',
    render: (r) => formatBdt(r.total_amount),
  },
  {
    key: 'fee',
    header: 'SKAVIA Fee',
    align: 'right',
    render: (r) => `${formatBdt(r.skavia_fee)} (${Math.round(r.commission_percent_snapshot * 100)}%)`,
  },
  { key: 'status', header: 'Status', render: (r) => <StatusBadge status={r.status} /> },
];

export function FinanceAuditRecordsSection({ finance }: { finance: FinanceLedgerDto }) {
  return (
    <>
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <section className="space-y-3">
          <h2 className="text-base font-semibold">Active Commission Rules</h2>
          {finance.commissionRules.length === 0 ? (
            <div
              className="rounded-2xl border p-5 text-xs"
              style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
            >
              No explicit commission rules configured (platform default applies).
            </div>
          ) : (
            <div className="space-y-2">
              {finance.commissionRules.map((c) => (
                <div
                  key={c.rule_id}
                  className="rounded-2xl border p-3.5 flex items-center justify-between text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div>
                    <p className="font-semibold">
                      Fee Rate: {Math.round(c.fee_percent * 10000) / 100}%
                    </p>
                    <p style={{ color: 'var(--text-muted)' }}>
                      Scope: {c.branch_id ? `Branch ${c.branch_id.slice(0, 8)}` : 'Global'}{' '}
                      {c.category_id ? `· Category ${c.category_id.slice(0, 8)}` : ''} &middot; From{' '}
                      {formatDateTime(c.effective_from)}
                    </p>
                  </div>
                  <StatusBadge status={c.is_active ? 'Active' : 'Inactive'} />
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="space-y-3">
          <h2 className="text-base font-semibold">Reconciliation History</h2>
          {finance.reconciliationRuns.length === 0 ? (
            <div
              className="rounded-2xl border p-5 text-xs"
              style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
            >
              No reconciliation audits recorded yet.
            </div>
          ) : (
            <div className="space-y-2">
              {finance.reconciliationRuns.map((run) => (
                <div
                  key={run.run_id}
                  className="rounded-2xl border p-3.5 flex items-center justify-between text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div>
                    <p className="font-semibold">
                      Run {run.run_id.slice(0, 8)} &middot; Variance {formatBdt(run.variance_amount)}
                    </p>
                    <p style={{ color: 'var(--text-muted)' }}>
                      Payments {formatBdt(run.total_payments)} &middot; Fee {formatBdt(run.total_skavia_fee)} &middot;{' '}
                      {formatDateTime(run.created_at)}
                    </p>
                  </div>
                  <StatusBadge status={run.status} />
                </div>
              ))}
            </div>
          )}
        </section>
      </div>

      <section className="space-y-3">
        <h2 className="text-base font-semibold">Payments &amp; Gateway Ledger</h2>
        <DataTable columns={paymentCols} rows={finance.payments} rowKey={(r) => r.payment_id} />
      </section>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <section className="space-y-3">
          <h2 className="text-base font-semibold">
            Official Payment Receipts ({finance.receipts.length})
          </h2>
          {finance.receipts.length === 0 ? (
            <div
              className="rounded-2xl border p-5 text-xs"
              style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
            >
              Receipts are generated exclusively when gateway settlements complete.
            </div>
          ) : (
            <div className="space-y-2">
              {finance.receipts.slice(0, 25).map((rec) => (
                <div
                  key={rec.receipt_id}
                  className="rounded-2xl border p-3.5 flex items-center justify-between text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div>
                    <p className="font-mono-code font-semibold">
                      {rec.receipt_number} &middot; {formatBdt(rec.amount_bdt)}
                    </p>
                    <p style={{ color: 'var(--text-muted)' }}>
                      {rec.client_name} &middot; {rec.payment_method} &middot; {rec.gateway_tx_id}
                    </p>
                  </div>
                  <StatusBadge status={rec.status} />
                </div>
              ))}
            </div>
          )}
        </section>

        <section className="space-y-3">
          <h2 className="text-base font-semibold">
            Refund Credit Notes ({finance.creditNotes.length})
          </h2>
          {finance.creditNotes.length === 0 ? (
            <div
              className="rounded-2xl border p-5 text-xs"
              style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
            >
              Credit notes appear here once an approved SSLCommerz refund settles.
            </div>
          ) : (
            <div className="space-y-2">
              {finance.creditNotes.slice(0, 25).map((cn) => (
                <div
                  key={cn.credit_note_id}
                  className="rounded-2xl border p-3.5 flex items-center justify-between text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  <div>
                    <p className="font-mono-code font-semibold">
                      {cn.credit_note_number} &middot; {formatBdt(cn.refund_amount)}
                    </p>
                    <p style={{ color: 'var(--text-muted)' }}>
                      Ref: {cn.gateway_refund_id || 'N/A'} &middot; {formatDateTime(cn.issued_at)}
                    </p>
                  </div>
                  <StatusBadge status="Refunded" />
                </div>
              ))}
            </div>
          )}
        </section>
      </div>
    </>
  );
}