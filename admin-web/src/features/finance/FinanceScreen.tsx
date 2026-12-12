'use client';

import { useCallback, useEffect, useState } from 'react';
import { CheckCircle2, CreditCard, RefreshCw, ShieldCheck, XCircle } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { PermissionKey } from '@/lib/contracts';
import { formatBdt, formatDateTime } from '@/lib/formatters';
import type { FinanceLedgerDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { KpiCard } from '@/components/ui/KpiCard';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

function approvalArchivePermission(actionType: string): PermissionKey | null {
  switch (actionType) {
    case 'PAYOUT_APPROVAL':
      return 'payout.approve';
    case 'REFUND_APPROVAL':
      return 'payment.refund.approve';
    case 'COMMISSION_CHANGE':
      return 'commission.manage';
    case 'SYSTEM_CONFIG':
      return 'system.settings.manage';
    default:
      return null;
  }
}

export default function FinancePage() {
  const { session, selectedBranchId } = useAdminSession();
  const [finance, setFinance] = useState<FinanceLedgerDto | null>(null);
  const [actionType, setActionType] = useState<
    'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE'
  >('PAYOUT_APPROVAL');
  const [entityId, setEntityId] = useState('');
  const [amount, setAmount] = useState('');
  const [feePercent, setFeePercent] = useState('15');
  const [reason, setReason] = useState('');
  const [checkerNotes, setCheckerNotes] = useState('');
  const [payoutRefById, setPayoutRefById] = useState<Record<string, string>>({});
  const [archivedRequestsOnly, setArchivedRequestsOnly] = useState(false);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);

  const canRequest =
    session.effectivePermissions.includes('payout.request') ||
    session.effectivePermissions.includes('payment.refund.request') ||
    session.effectivePermissions.includes('commission.manage');
  const canApprove =
    session.effectivePermissions.includes('payout.approve') ||
    session.effectivePermissions.includes('payment.refund.approve') ||
    session.effectivePermissions.includes('commission.manage');
  const canRequestRefund = session.effectivePermissions.includes('payment.refund.request');
  const canApproveRefund = session.effectivePermissions.includes('payment.refund.approve');
  const canArchiveRequests = ([
    'payout.approve',
    'payment.refund.approve',
    'commission.manage',
    'system.settings.manage',
  ] as PermissionKey[]).some((permission) => session.effectivePermissions.includes(permission));
  const commissionScopeReady = !session.branchScoped || Boolean(selectedBranchId);

  const loadFinance = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const params = new URLSearchParams();
      if (selectedBranchId) params.set('branchId', selectedBranchId);
      if (archivedRequestsOnly) params.set('archived', 'true');
      const qs = params.toString() ? `?${params.toString()}` : '';
      const res = await apiFetch<{ finance: FinanceLedgerDto }>(`/api/admin/finance${qs}`);
      setFinance(res.finance);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading finance ledger.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, archivedRequestsOnly]);

  useEffect(() => {
    void loadFinance();
  }, [loadFinance]);

  async function handleSubmitMakerRequest(e: React.FormEvent) {
    e.preventDefault();
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      await apiFetch('/api/admin/finance/approvals', {
        method: 'POST',
        body: JSON.stringify({
          actionType,
          entityId:
            actionType === 'COMMISSION_CHANGE'
              ? 'commission-rule-change'
              : entityId.trim(),
          reason: reason.trim(),
          idempotencyKey: `req-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
          amount: actionType !== 'COMMISSION_CHANGE' && amount ? Number(amount) : undefined,
          feePercent: actionType === 'COMMISSION_CHANGE' ? Number(feePercent) / 100 : undefined,
          branchId: selectedBranchId || null,
        }),
      });
      setEntityId('');
      setAmount('');
      setReason('');
      setStatusMessage('Maker approval request submitted.');
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Maker request failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleQueuePayoutApproval(payout: FinanceLedgerDto['payoutRequests'][number]) {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      await apiFetch('/api/admin/finance/approvals', {
        method: 'POST',
        body: JSON.stringify({
          actionType: 'PAYOUT_APPROVAL',
          entityId: payout.payout_id,
          amount: payout.amount,
          reason: `Disburse ৳${payout.amount} via ${payout.channel} (${payout.destination_masked}) to ${payout.worker_name}`,
          idempotencyKey: `payout-mc-${payout.payout_id}`,
          branchId: selectedBranchId || null,
        }),
      });
      setStatusMessage(`Queued Maker-Checker approval for ${payout.worker_name}.`);
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not queue payout approval.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleQueueRefundApproval(refund: FinanceLedgerDto['refundRequests'][number]) {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      await apiFetch('/api/admin/finance/approvals', {
        method: 'POST',
        body: JSON.stringify({
          actionType: 'REFUND_APPROVAL',
          entityId: refund.refund_id,
          amount: refund.refund_amount,
          reason: refund.reason && refund.reason.trim().length >= 8
            ? refund.reason.trim()
            : `Approve customer refund ${refund.refund_id.slice(0, 8)} (${formatBdt(refund.refund_amount)})`,
          idempotencyKey: `refund-mc-${refund.refund_id}`,
          branchId: selectedBranchId || null,
        }),
      });
      setStatusMessage(`Queued Maker-Checker approval for refund ${refund.refund_id.slice(0, 8)}.`);
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not queue refund approval.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleSettleApprovedPayout(payoutId: string) {
    const gatewayPayoutRef = (payoutRefById[payoutId] ?? '').trim();
    if (gatewayPayoutRef.length < 4) {
      setError('Enter the real MFS/Bank disbursement reference (min 4 characters).');
      return;
    }
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      await apiFetch(`/api/admin/finance/payouts/${payoutId}/settle`, {
        method: 'POST',
        body: JSON.stringify({ gatewayPayoutRef }),
      });
      setPayoutRefById((prev) => ({ ...prev, [payoutId]: '' }));
      setStatusMessage(`Payout settled with reference ${gatewayPayoutRef}.`);
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Payout settlement failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleReconcileRefund(refundId: string) {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      const result = await apiFetch<{ refund: { detail: string } }>(
        `/api/admin/finance/refunds/${encodeURIComponent(refundId)}/reconcile`,
        { method: 'POST', body: JSON.stringify({}) }
      );
      setStatusMessage(result.refund.detail);
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not check SSLCommerz refund status.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleCheckerDecision(approvalId: string, decision: 'Approved' | 'Rejected') {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      const res = await apiFetch<{ approval: { status: string; executionDetail?: string } }>(
        '/api/admin/finance/approvals',
        {
          method: 'PATCH',
          body: JSON.stringify({
            approvalId,
            decision,
            checkerNotes:
              checkerNotes.trim().length >= 5
                ? checkerNotes.trim()
                : `${decision} after financial ledger & receipt verification.`,
          }),
        }

      );
      setCheckerNotes('');
      setStatusMessage(res.approval.executionDetail || `Approval marked ${decision}.`);
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Approval decision failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleRunReconciliation() {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      const res = await apiFetch<{
        reconciliation: { status: string; variance_amount: number };
      }>('/api/admin/finance/reconcile', {
        method: 'POST',
        body: JSON.stringify({ branchId: selectedBranchId || null }),
      });
      setStatusMessage(
        `Reconciliation completed: ${res.reconciliation.status} (Variance ${formatBdt(res.reconciliation.variance_amount)}).`
      );
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Reconciliation failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function archiveFinanceRequest(
    requestType: 'approval' | 'payout' | 'refund',
    entityId: string,
    action: 'archive' | 'restore'
  ) {
    setSubmitting(true);
    setError(null);
    setStatusMessage(null);
    try {
      await apiFetch('/api/admin/finance/requests/archive', {
        method: 'POST',
        body: JSON.stringify({ requestType, entityId, action }),
      });
      setStatusMessage(
        action === 'archive'
          ? 'Finance request archived. It remains in pending totals and can be restored.'
          : 'Finance request restored to the active queue.'
      );
      await loadFinance();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not update finance request archive.');
    } finally {
      setSubmitting(false);
    }
  }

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

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Financial Operations & Maker-Checker</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            Payments ledger, dual-control payout/refund execution (Maker != Checker), and reconciliation.
          </p>
        </div>
        {canApprove && (
          <div className="flex flex-wrap items-center gap-2">
            {(['payments', 'receipts', 'refunds', 'payouts', 'credit_notes'] as const).map(
              (ds) => (
                <a
                  key={ds}
                  href={`/api/admin/finance/exports?dataset=${ds}${
                    selectedBranchId ? `&branchId=${encodeURIComponent(selectedBranchId)}` : ''
                  }`}
                  className="rounded-lg border px-2.5 py-1.5 text-xs font-semibold"
                  style={{ borderColor: 'var(--border-subtle)' }}
                >
                  Export {ds.replace('_', ' ')} CSV
                </a>
              )
            )}
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleRunReconciliation()}
              className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
            style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            Run Ledger Reconciliation
          </button>
          </div>
        )}
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadFinance()} />}
      {statusMessage && (
        <div
          className="rounded-lg border px-4 py-2.5 text-xs font-medium"
          style={{
            backgroundColor: 'var(--bg-surface)',
            borderColor: 'var(--border-subtle)',
            color: 'var(--text-primary)',
          }}
        >
          {statusMessage}
        </div>
      )}

      {loading || !finance ? (
        <LoadingPanel />
      ) : (
        <>
          <section className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <KpiCard
              label="Completed Volume"
              value={formatBdt(finance.summary.completedPaymentsTotal)}
              tone="royal"
              icon={<CreditCard className="h-4 w-4" />}
            />
            <KpiCard
              label="SKAVIA Platform Fee"
              value={formatBdt(finance.summary.skaviaFeeTotal)}
              tone="aqua"
            />
            <KpiCard
              label="Pending Payouts / Refunds"
              value={`${formatBdt(finance.summary.pendingPayoutsAmount)} / ${formatBdt(finance.summary.pendingRefundsAmount)}`}
              tone="sky"
            />
            <KpiCard
              label="Pending Maker-Checker"
              value={finance.summary.pendingApprovalsCount}
              subtitle="Requires second admin verification"
              tone="peach"
              icon={<ShieldCheck className="h-4 w-4" />}
            />
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
            {canRequest && (
              <form
                onSubmit={handleSubmitMakerRequest}
                className="lg:col-span-5 rounded-xl border p-5 space-y-3.5 h-fit"
                style={{
                  backgroundColor: 'var(--bg-surface)',
                  borderColor: 'var(--border-subtle)',
                }}
              >
                <h2 className="text-base font-semibold">Submit Maker Request (Step-Up)</h2>
                <select
                  value={actionType}
                  onChange={(e) =>
                    setActionType(
                      e.target.value as 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE'
                    )
                  }
                  className="w-full rounded-lg border px-3 py-2 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <option value="PAYOUT_APPROVAL" disabled={!session.effectivePermissions.includes('payout.request')}>Specialist Payout Request</option>
                  <option value="REFUND_APPROVAL" disabled={!canRequestRefund}>Customer Refund Request</option>
                  <option value="COMMISSION_CHANGE" disabled={!session.effectivePermissions.includes('commission.manage')}>Platform Commission Rule Change</option>
                </select>

                {actionType !== 'COMMISSION_CHANGE' && (
                  <input
                    type="text"
                    required
                    value={entityId}
                    onChange={(e) => setEntityId(e.target.value)}
                    placeholder={actionType === 'PAYOUT_APPROVAL' ? 'Payout UUID' : 'Payment or Refund UUID'}
                    className="w-full rounded-lg border px-3 py-2 text-sm font-mono-code"
                    style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                  />
                )}

                {actionType === 'COMMISSION_CHANGE' ? (
                  <div className="space-y-2">
                    <label className="block text-xs font-medium" htmlFor="commission-fee-percent">Platform fee (%)</label>
                    <input
                      id="commission-fee-percent"
                      type="number"
                      step="0.1"
                      min="0"
                      max="50"
                      required
                      value={feePercent}
                      onChange={(e) => setFeePercent(e.target.value)}
                      placeholder="15"
                      className="w-full rounded-lg border px-3 py-2 text-sm"
                      style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                    />
                    <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                      Scope: {selectedBranchId ? 'selected branch' : session.branchScoped ? 'select an assigned branch' : 'global platform default'}. Specialist share is the remaining percentage. New rules require a second admin; existing booking rates stay as recorded.
                    </p>
                  </div>
                ) : (
                  <input
                    type="number"
                    min="1"
                    required
                    value={amount}
                    onChange={(e) => setAmount(e.target.value)}
                    placeholder="Amount in BDT"
                    className="w-full rounded-lg border px-3 py-2 text-sm tabular-nums"
                    style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                  />
                )}

                <textarea
                  rows={2}
                  required
                  minLength={8}
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                  placeholder="Audit justification (min 8 chars)..."
                  className="w-full rounded-lg border p-2.5 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                />

                <button
                  type="submit"
                  disabled={submitting || (actionType === 'COMMISSION_CHANGE' && !commissionScopeReady)}
                  className="w-full rounded-lg px-4 py-2 text-xs font-semibold text-white"
                  style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                >
                  {actionType === 'COMMISSION_CHANGE' && !commissionScopeReady
                    ? 'Select an assigned branch first'
                    : 'Submit For Second-Admin Approval'}
                </button>
              </form>
            )}

            <div className={`${canRequest ? 'lg:col-span-7' : 'lg:col-span-12'} space-y-3`}>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h2 className="text-base font-semibold">
                  Dual-Control Approvals Queue{archivedRequestsOnly ? ' — Archived' : ''}
                </h2>
                {canArchiveRequests && (
                  <button
                    type="button"
                    disabled={submitting}
                    onClick={() => setArchivedRequestsOnly((value) => !value)}
                    className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                    style={{ borderColor: 'var(--border-subtle)' }}
                  >
                    {archivedRequestsOnly ? 'Show Active Requests' : 'Show Archived Requests'}
                  </button>
                )}
                {canApprove && (
                  <input
                    type="text"
                    value={checkerNotes}
                    onChange={(e) => setCheckerNotes(e.target.value)}
                    placeholder="Optional checker review note..."
                    className="rounded-lg border px-3 py-1.5 text-xs w-64"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                  />
                )}
              </div>
              {archivedRequestsOnly && (
                <p className="rounded-lg border px-3 py-2 text-xs" style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}>
                  Archived requests are hidden from active queues, not deleted. Their pending amounts remain in the KPIs; restore a request to process it again.
                </p>
              )}

              <div className="space-y-3">
                {finance.approvals.length === 0 ? (
                  <div
                    className="rounded-xl border p-6 text-xs"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
                  >
                    No maker-checker approvals queued yet.
                  </div>
                ) : (
                  finance.approvals.map((app) => {
                    const isSelfMaker = app.maker_user_id === session.userId;
                    const archivePermission = approvalArchivePermission(app.action_type);
                    const canArchiveApproval =
                      archivePermission !== null &&
                      session.effectivePermissions.includes(archivePermission);
                    return (
                      <div
                        key={app.approval_id}
                        className="rounded-xl border p-4 space-y-2"
                        style={{
                          backgroundColor: 'var(--bg-surface)',
                          borderColor: 'var(--border-subtle)',
                        }}
                      >
                        <div className="flex flex-wrap items-center justify-between gap-2">
                          <div>
                            <span className="text-xs font-mono-code font-bold text-blue-700 dark:text-sky-400">
                              {app.action_type}
                            </span>{' '}
                            <span className="text-xs" style={{ color: 'var(--text-muted)' }}>
                              Entity {app.entity_id}
                            </span>
                          </div>
                          <StatusBadge status={app.status} />
                        </div>

                        <p className="text-sm">{app.maker_reason}</p>

                        <div className="flex flex-wrap items-center justify-between gap-2 pt-2 border-t text-xs" style={{ borderColor: 'var(--border-subtle)' }}>
                          <span style={{ color: 'var(--text-muted)' }}>
                            Maker: {app.maker_user_id} &middot; {formatDateTime(app.created_at)}
                          </span>

                          {archivedRequestsOnly ? (
                            canArchiveApproval && (
                              <button
                                type="button"
                                disabled={submitting}
                                onClick={() => void archiveFinanceRequest('approval', app.approval_id, 'restore')}
                                className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                                style={{ borderColor: 'var(--border-subtle)' }}
                              >
                                Restore
                              </button>
                            )
                          ) : app.status === 'Pending' && canApprove && (
                            isSelfMaker ? (
                              <span className="font-semibold text-amber-700">
                                Self-Approval Blocked (Maker != Checker)
                              </span>
                            ) : (
                              <div className="flex gap-2">
                                <button
                                  type="button"
                                  disabled={submitting}
                                  onClick={() => void handleCheckerDecision(app.approval_id, 'Rejected')}
                                  className="inline-flex items-center gap-1 rounded-lg bg-red-600 px-3 py-1 text-white font-semibold"
                                >
                                  <XCircle className="h-3.5 w-3.5" />
                                  Reject
                                </button>
                                <button
                                  type="button"
                                  disabled={submitting}
                                  onClick={() => void handleCheckerDecision(app.approval_id, 'Approved')}
                                  className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-3 py-1 text-white font-semibold"
                                >
                                  <CheckCircle2 className="h-3.5 w-3.5" />
                                  Approve & Execute
                                </button>
                              </div>
                            )
                          )}
                          {!archivedRequestsOnly && app.status === 'Pending' && canArchiveApproval && (
                            <button
                              type="button"
                              disabled={submitting}
                              onClick={() => void archiveFinanceRequest('approval', app.approval_id, 'archive')}
                              className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                              style={{ borderColor: 'var(--border-subtle)' }}
                            >
                              Archive
                            </button>
                          )}
                        </div>
                      </div>
                    );
                  })
                )}
              </div>
            </div>
          </div>

          <section className="space-y-3">
            <h2 className="text-base font-semibold">
              Specialist Payout Requests &amp; Disbursement{archivedRequestsOnly ? ' — Archived' : ''}
            </h2>
            {finance.payoutRequests.length === 0 ? (
              <div
                className="rounded-xl border p-5 text-xs"
                style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
              >
                No specialist payout requests in queue.
              </div>
            ) : (
              <div className="space-y-2.5">
                {finance.payoutRequests.map((p) => (
                  <div
                    key={p.payout_id}
                    className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-3"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                  >
                    <div>
                        <p className="text-sm font-semibold">
                        {p.worker_name} &middot; {formatBdt(p.amount)} ({p.channel})
                      </p>
                      <p className="text-xs font-mono-code" style={{ color: 'var(--text-muted)' }}>
                        {p.destination_masked} &middot; {p.payout_id.slice(0, 8)}
                        {p.gateway_payout_ref ? ` · Ref: ${p.gateway_payout_ref}` : ''}
                      </p>
                    </div>
                    <div className="flex flex-wrap items-center gap-2">
                      <StatusBadge status={p.status} />
                      {archivedRequestsOnly && session.effectivePermissions.includes('payout.approve') ? (
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => void archiveFinanceRequest('payout', p.payout_id, 'restore')}
                          className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                          style={{ borderColor: 'var(--border-subtle)' }}
                        >
                          Restore
                        </button>
                      ) : !archivedRequestsOnly && p.status === 'Requested' && canRequest && (
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => void handleQueuePayoutApproval(p)}
                          className="rounded-lg px-3 py-1.5 text-xs font-semibold text-white"
                          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                        >
                          Queue Maker Approval
                        </button>
                      )}
                      {!archivedRequestsOnly && p.status === 'Approved' && canApprove && (
                        <>
                          <input
                            type="text"
                            value={payoutRefById[p.payout_id] ?? ''}
                            onChange={(e) =>
                              setPayoutRefById((prev) => ({
                                ...prev,
                                [p.payout_id]: e.target.value,
                              }))
                            }
                            placeholder="MFS / Bank TRX Ref"
                            className="rounded-lg border px-2.5 py-1 text-xs w-40"
                            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                          />
                          <button
                            type="button"
                            disabled={submitting}
                            onClick={() => void handleSettleApprovedPayout(p.payout_id)}
                            className="rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white"
                          >
                            Mark Disbursed
                          </button>
                        </>
                      )}
                      {!archivedRequestsOnly &&
                        session.effectivePermissions.includes('payout.approve') &&
                        ['Requested', 'PendingApproval', 'Approved'].includes(p.status) &&
                        finance.approvals.some(
                          (approval) => approval.entity_id === p.payout_id && approval.status === 'Pending'
                        ) && (
                          <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                            Archive the linked approval first
                          </span>
                        )}
                      {!archivedRequestsOnly &&
                        session.effectivePermissions.includes('payout.approve') &&
                        ['Requested', 'PendingApproval', 'Approved'].includes(p.status) &&
                        !finance.approvals.some(
                          (approval) => approval.entity_id === p.payout_id && approval.status === 'Pending'
                        ) && (
                          <button
                            type="button"
                            disabled={submitting}
                            onClick={() => void archiveFinanceRequest('payout', p.payout_id, 'archive')}
                            className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                            style={{ borderColor: 'var(--border-subtle)' }}
                          >
                            Archive
                          </button>
                        )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>

          <section className="space-y-3">
            <h2 className="text-base font-semibold">
              Customer Refund Requests{archivedRequestsOnly ? ' — Archived' : ''}
            </h2>
            {finance.refundRequests.length === 0 ? (
              <div
                className="rounded-xl border p-5 text-xs"
                style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
              >
                No customer refund requests queued.
              </div>
            ) : (
              <div className="space-y-2.5">
                {finance.refundRequests.map((r) => (
                  <div
                    key={r.refund_id}
                    className="rounded-xl border p-4 flex flex-wrap items-center justify-between gap-3"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                  >
                    <div>
                      <p className="text-sm font-semibold">
                        Refund {r.refund_id.slice(0, 8)} &middot; {formatBdt(r.approved_refund_amount ?? r.refund_amount)}
                      </p>
                      <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                        Payment {r.payment_id.slice(0, 8)}
                        {r.dispute_id ? ` · Dispute ${r.dispute_id.slice(0, 8)}` : ''} &middot; {r.reason}
                      </p>
                    </div>
                    <div className="flex flex-wrap items-center gap-2">
                      <StatusBadge status={r.status} />
                      {archivedRequestsOnly && canApproveRefund ? (
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => void archiveFinanceRequest('refund', r.refund_id, 'restore')}
                          className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                          style={{ borderColor: 'var(--border-subtle)' }}
                        >
                          Restore
                        </button>
                      ) : null}
                      {!archivedRequestsOnly &&
                        canApproveRefund &&
                        ['Requested', 'Approved', 'Processing'].includes(r.status) && (
                          finance.approvals.some(
                            (approval) => approval.entity_id === r.refund_id && approval.status === 'Pending'
                          ) ? (
                            <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                              Archive the linked approval first
                            </span>
                          ) : (
                          <button
                            type="button"
                            disabled={submitting}
                            onClick={() => void archiveFinanceRequest('refund', r.refund_id, 'archive')}
                            className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                            style={{ borderColor: 'var(--border-subtle)' }}
                          >
                            Archive
                          </button>
                          )
                        )}
                      {(r.gateway_refund_id || r.refund_trans_id) && (
                        <span className="text-[11px] font-mono-code" style={{ color: 'var(--text-muted)' }}>
                          Ref {r.gateway_refund_id ?? r.refund_trans_id}
                        </span>
                      )}
                      {!archivedRequestsOnly && (
                        r.status === 'Processing' ||
                        (r.status === 'Requested' &&
                          finance.approvals.some(
                            (approval) => approval.approval_id === r.approval_id && approval.status === 'Approved'
                          ))
                      ) && canApproveRefund && (
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => void handleReconcileRefund(r.refund_id)}
                          className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                          style={{ borderColor: 'var(--border-subtle)' }}
                        >
                          Check gateway status
                        </button>
                      )}
                      {!archivedRequestsOnly && r.status === 'Requested' && !r.approval_id && canRequestRefund && (
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => void handleQueueRefundApproval(r)}
                          className="rounded-lg px-3 py-1.5 text-xs font-semibold text-white"
                          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                        >
                          Queue Maker Approval
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <section className="space-y-3">
              <h2 className="text-base font-semibold">Active Commission Rules</h2>
              {finance.commissionRules.length === 0 ? (
                <div
                  className="rounded-xl border p-5 text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
                >
                  No explicit commission rules configured (platform default applies).
                </div>
              ) : (
                <div className="space-y-2">
                  {finance.commissionRules.map((c) => (
                    <div
                      key={c.rule_id}
                      className="rounded-xl border p-3.5 flex items-center justify-between text-xs"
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
                  className="rounded-xl border p-5 text-xs"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
                >
                  No reconciliation audits recorded yet.
                </div>
              ) : (
                <div className="space-y-2">
                  {finance.reconciliationRuns.map((run) => (
                    <div
                      key={run.run_id}
                      className="rounded-xl border p-3.5 flex items-center justify-between text-xs"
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
            <h2 className="text-base font-semibold">Payments & Gateway Ledger</h2>
            <DataTable
              columns={paymentCols}
              rows={finance.payments}
              rowKey={(r) => r.payment_id}
            />
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <section className="space-y-3">
              <h2 className="text-base font-semibold">
                Official Payment Receipts ({finance.receipts.length})
              </h2>
              {finance.receipts.length === 0 ? (
                <div
                  className="rounded-xl border p-5 text-xs"
                  style={{
                    backgroundColor: 'var(--bg-surface)',
                    borderColor: 'var(--border-subtle)',
                    color: 'var(--text-muted)',
                  }}
                >
                  Receipts are generated exclusively when gateway settlements complete.
                </div>
              ) : (
                <div className="space-y-2">
                  {finance.receipts.slice(0, 25).map((rec) => (
                    <div
                      key={rec.receipt_id}
                      className="rounded-xl border p-3.5 flex items-center justify-between text-xs"
                      style={{
                        backgroundColor: 'var(--bg-surface)',
                        borderColor: 'var(--border-subtle)',
                      }}
                    >
                      <div>
                        <p className="font-mono-code font-semibold">
                          {rec.receipt_number} &middot; {formatBdt(rec.amount_bdt)}
                        </p>
                        <p style={{ color: 'var(--text-muted)' }}>
                          {rec.client_name} &middot; {rec.payment_method} &middot;{' '}
                          {rec.gateway_tx_id}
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
                  className="rounded-xl border p-5 text-xs"
                  style={{
                    backgroundColor: 'var(--bg-surface)',
                    borderColor: 'var(--border-subtle)',
                    color: 'var(--text-muted)',
                  }}
                >
                  Credit notes appear here once an approved SSLCommerz refund settles.
                </div>
              ) : (
                <div className="space-y-2">
                  {finance.creditNotes.slice(0, 25).map((cn) => (
                    <div
                      key={cn.credit_note_id}
                      className="rounded-xl border p-3.5 flex items-center justify-between text-xs"
                      style={{
                        backgroundColor: 'var(--bg-surface)',
                        borderColor: 'var(--border-subtle)',
                      }}
                    >
                      <div>
                        <p className="font-mono-code font-semibold">
                          {cn.credit_note_number} &middot; {formatBdt(cn.refund_amount)}
                        </p>
                        <p style={{ color: 'var(--text-muted)' }}>
                          Ref: {cn.gateway_refund_id || 'N/A'} &middot;{' '}
                          {formatDateTime(cn.issued_at)}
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
      )}
    </div>
  );
}
