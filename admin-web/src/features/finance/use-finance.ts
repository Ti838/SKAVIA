'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { PermissionKey } from '@/lib/contracts';
import { formatBdt } from '@/lib/formatters';
import type { FinanceLedgerDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';

/** What FinanceScreen knows and does; the screen itself only lays it out. */
export function useFinance() {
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
          entityId: actionType === 'COMMISSION_CHANGE' ? 'commission-rule-change' : entityId.trim(),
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
      setError(err instanceof AdminApiError ? err.message : 'Could not send the request.');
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
          reason:
            refund.reason && refund.reason.trim().length >= 8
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

  return {
    session,
    selectedBranchId,
    finance,
    actionType,
    setActionType,
    entityId,
    setEntityId,
    amount,
    setAmount,
    feePercent,
    setFeePercent,
    reason,
    setReason,
    checkerNotes,
    setCheckerNotes,
    payoutRefById,
    setPayoutRefById,
    archivedRequestsOnly,
    setArchivedRequestsOnly,
    loading,
    submitting,
    error,
    statusMessage,
    canRequest,
    canApprove,
    canRequestRefund,
    canApproveRefund,
    canArchiveRequests,
    commissionScopeReady,
    loadFinance,
    handleSubmitMakerRequest,
    handleQueuePayoutApproval,
    handleQueueRefundApproval,
    handleSettleApprovedPayout,
    handleReconcileRefund,
    handleCheckerDecision,
    handleRunReconciliation,
    archiveFinanceRequest,
  };
}
