'use client';

import type { PermissionKey } from '@/lib/contracts';
import { formatBdt } from '@/lib/formatters';
import type { FinanceLedgerDto } from '@/lib/types';
import { StatusBadge } from '@/components/ui/StatusBadge';

interface PayoutRefundQueuesProps {
  payoutRequests: FinanceLedgerDto['payoutRequests'];
  refundRequests: FinanceLedgerDto['refundRequests'];
  approvals: FinanceLedgerDto['approvals'];
  effectivePermissions: PermissionKey[];
  canRequest: boolean;
  canApprove: boolean;
  canRequestRefund: boolean;
  canApproveRefund: boolean;
  archivedRequestsOnly: boolean;
  submitting: boolean;
  payoutRefById: Record<string, string>;
  onPayoutRefChange: (payoutId: string, value: string) => void;
  onQueuePayoutApproval: (payout: FinanceLedgerDto['payoutRequests'][number]) => void;
  onSettlePayout: (payoutId: string) => void;
  onQueueRefundApproval: (refund: FinanceLedgerDto['refundRequests'][number]) => void;
  onReconcileRefund: (refundId: string) => void;
  onArchiveToggle: (requestType: 'payout' | 'refund', entityId: string, action: 'archive' | 'restore') => void;
}

export function PayoutRefundQueues({
  payoutRequests,
  refundRequests,
  approvals,
  effectivePermissions,
  canRequest,
  canApprove,
  canRequestRefund,
  canApproveRefund,
  archivedRequestsOnly,
  submitting,
  payoutRefById,
  onPayoutRefChange,
  onQueuePayoutApproval,
  onSettlePayout,
  onQueueRefundApproval,
  onReconcileRefund,
  onArchiveToggle,
}: PayoutRefundQueuesProps) {
  return (
    <>
      <section className="space-y-3">
        <h2 className="text-base font-semibold">
          Specialist Payout Requests &amp; Disbursement{archivedRequestsOnly ? ' — Archived' : ''}
        </h2>
        {payoutRequests.length === 0 ? (
          <div
            className="rounded-2xl border p-5 text-xs"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
          >
            No specialist payout requests in queue.
          </div>
        ) : (
          <div className="space-y-2.5">
            {payoutRequests.map((p) => (
              <div
                key={p.payout_id}
                className="rounded-2xl border p-4 flex flex-wrap items-center justify-between gap-3"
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
                  {archivedRequestsOnly && effectivePermissions.includes('payout.approve') ? (
                    <button
                      type="button"
                      disabled={submitting}
                      onClick={() => onArchiveToggle('payout', p.payout_id, 'restore')}
                      className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                      style={{ borderColor: 'var(--border-subtle)' }}
                    >
                      Restore
                    </button>
                  ) : !archivedRequestsOnly && p.status === 'Requested' && canRequest && (
                    <button
                      type="button"
                      disabled={submitting}
                      onClick={() => onQueuePayoutApproval(p)}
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
                        onChange={(e) => onPayoutRefChange(p.payout_id, e.target.value)}
                        placeholder="MFS / Bank TRX Ref"
                        className="rounded-lg border px-2.5 py-1 text-xs w-40"
                        style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                      />
                      <button
                        type="button"
                        disabled={submitting}
                        onClick={() => onSettlePayout(p.payout_id)}
                        className="rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white"
                      >
                        Mark Disbursed
                      </button>
                    </>
                  )}
                  {!archivedRequestsOnly &&
                    effectivePermissions.includes('payout.approve') &&
                    ['Requested', 'PendingApproval', 'Approved'].includes(p.status) &&
                    approvals.some(
                      (approval) => approval.entity_id === p.payout_id && approval.status === 'Pending'
                    ) && (
                      <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                        Archive the linked approval first
                      </span>
                    )}
                  {!archivedRequestsOnly &&
                    effectivePermissions.includes('payout.approve') &&
                    ['Requested', 'PendingApproval', 'Approved'].includes(p.status) &&
                    !approvals.some(
                      (approval) => approval.entity_id === p.payout_id && approval.status === 'Pending'
                    ) && (
                      <button
                        type="button"
                        disabled={submitting}
                        onClick={() => onArchiveToggle('payout', p.payout_id, 'archive')}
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
        {refundRequests.length === 0 ? (
          <div
            className="rounded-2xl border p-5 text-xs"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
          >
            No customer refund requests queued.
          </div>
        ) : (
          <div className="space-y-2.5">
            {refundRequests.map((r) => (
              <div
                key={r.refund_id}
                className="rounded-2xl border p-4 flex flex-wrap items-center justify-between gap-3"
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
                      onClick={() => onArchiveToggle('refund', r.refund_id, 'restore')}
                      className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                      style={{ borderColor: 'var(--border-subtle)' }}
                    >
                      Restore
                    </button>
                  ) : null}
                  {!archivedRequestsOnly &&
                    canApproveRefund &&
                    ['Requested', 'Approved', 'Processing'].includes(r.status) &&
                    (approvals.some(
                      (approval) => approval.entity_id === r.refund_id && approval.status === 'Pending'
                    ) ? (
                      <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                        Archive the linked approval first
                      </span>
                    ) : (
                      <button
                        type="button"
                        disabled={submitting}
                        onClick={() => onArchiveToggle('refund', r.refund_id, 'archive')}
                        className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                        style={{ borderColor: 'var(--border-subtle)' }}
                      >
                        Archive
                      </button>
                    ))}
                  {(r.gateway_refund_id || r.refund_trans_id) && (
                    <span className="text-[11px] font-mono-code" style={{ color: 'var(--text-muted)' }}>
                      Ref {r.gateway_refund_id ?? r.refund_trans_id}
                    </span>
                  )}
                  {!archivedRequestsOnly &&
                    (r.status === 'Processing' ||
                      (r.status === 'Requested' &&
                        approvals.some(
                          (approval) => approval.approval_id === r.approval_id && approval.status === 'Approved'
                        ))) &&
                    canApproveRefund && (
                      <button
                        type="button"
                        disabled={submitting}
                        onClick={() => onReconcileRefund(r.refund_id)}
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
                      onClick={() => onQueueRefundApproval(r)}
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
    </>
  );
}