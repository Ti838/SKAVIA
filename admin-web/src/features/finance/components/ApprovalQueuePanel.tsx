'use client';

import { CheckCircle2, XCircle } from 'lucide-react';
import type { PermissionKey } from '@/lib/contracts';
import { formatDateTime } from '@/lib/formatters';
import type { FinanceLedgerDto } from '@/lib/types';
import { StatusBadge } from '@/components/ui/StatusBadge';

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

interface ApprovalQueuePanelProps {
  approvals: FinanceLedgerDto['approvals'];
  currentUserId: string;
  effectivePermissions: PermissionKey[];
  canRequest: boolean;
  canApprove: boolean;
  canArchiveRequests: boolean;
  archivedRequestsOnly: boolean;
  onToggleArchived: () => void;
  checkerNotes: string;
  onCheckerNotesChange: (value: string) => void;
  submitting: boolean;
  onDecision: (approvalId: string, decision: 'Approved' | 'Rejected') => void;
  onArchiveToggle: (entityId: string, action: 'archive' | 'restore') => void;
}

export function ApprovalQueuePanel({
  approvals,
  currentUserId,
  effectivePermissions,
  canRequest,
  canApprove,
  canArchiveRequests,
  archivedRequestsOnly,
  onToggleArchived,
  checkerNotes,
  onCheckerNotesChange,
  submitting,
  onDecision,
  onArchiveToggle,
}: ApprovalQueuePanelProps) {
  return (
    <div className={`${canRequest ? 'lg:col-span-7' : 'lg:col-span-12'} space-y-3`}>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-base font-semibold">
          Dual-Control Approvals Queue{archivedRequestsOnly ? ' — Archived' : ''}
        </h2>
        {canArchiveRequests && (
          <button
            type="button"
            disabled={submitting}
            onClick={onToggleArchived}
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
            onChange={(e) => onCheckerNotesChange(e.target.value)}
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
        {approvals.length === 0 ? (
          <div
            className="rounded-xl border p-6 text-xs"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
          >
            No maker-checker approvals queued yet.
          </div>
        ) : (
          approvals.map((app) => {
            const isSelfMaker = app.maker_user_id === currentUserId;
            const archivePermission = approvalArchivePermission(app.action_type);
            const canArchiveApproval =
              archivePermission !== null && effectivePermissions.includes(archivePermission);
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
                        onClick={() => onArchiveToggle(app.approval_id, 'restore')}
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
                          onClick={() => onDecision(app.approval_id, 'Rejected')}
                          className="inline-flex items-center gap-1 rounded-lg bg-red-600 px-3 py-1 text-white font-semibold"
                        >
                          <XCircle className="h-3.5 w-3.5" />
                          Reject
                        </button>
                        <button
                          type="button"
                          disabled={submitting}
                          onClick={() => onDecision(app.approval_id, 'Approved')}
                          className="inline-flex items-center gap-1 rounded-lg bg-emerald-600 px-3 py-1 text-white font-semibold"
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          Approve &amp; Execute
                        </button>
                      </div>
                    )
                  )}
                  {!archivedRequestsOnly && app.status === 'Pending' && canArchiveApproval && (
                    <button
                      type="button"
                      disabled={submitting}
                      onClick={() => onArchiveToggle(app.approval_id, 'archive')}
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
  );
}