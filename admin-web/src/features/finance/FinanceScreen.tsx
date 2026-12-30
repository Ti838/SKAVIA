'use client';

import { CreditCard, RefreshCw, ShieldCheck } from 'lucide-react';
import { formatBdt } from '@/lib/formatters';
import { KpiCard } from '@/components/ui/KpiCard';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { ApprovalQueuePanel } from './components/ApprovalQueuePanel';
import { CashCommissionPanel } from './components/CashCommissionPanel';
import { FinanceAuditRecordsSection } from './components/FinanceAuditRecordsSection';
import { FinancialEcosystemPanel } from './components/FinancialEcosystemPanel';
import { MakerRequestForm } from './components/MakerRequestForm';
import { PayoutRefundQueues } from './components/PayoutRefundQueues';
import { useFinance } from './use-finance';

export default function FinanceScreen() {
  const {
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
  } = useFinance();

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight">Finance</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            Payments, payouts and refunds. One person requests, another approves.
          </p>
        </div>
        {canApprove && (
          <div className="flex flex-wrap items-center gap-2">
            {(['payments', 'receipts', 'refunds', 'payouts', 'credit_notes'] as const).map((ds) => (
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
            ))}
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleRunReconciliation()}
              className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
              style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
            >
              <RefreshCw className="h-3.5 w-3.5" />
              Check the books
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
              label="Paid so far"
              value={formatBdt(finance.summary.completedPaymentsTotal)}
              tone="royal"
              icon={<CreditCard className="h-4 w-4" />}
            />
            <KpiCard
              label="SKAVIA fee"
              value={formatBdt(finance.summary.skaviaFeeTotal)}
              tone="aqua"
            />
            <KpiCard
              label="Payouts / refunds due"
              value={`${formatBdt(finance.summary.pendingPayoutsAmount)} / ${formatBdt(finance.summary.pendingRefundsAmount)}`}
              tone="sky"
            />
            <KpiCard
              label="Waiting for approval"
              value={finance.summary.pendingApprovalsCount}
              subtitle="A second admin has to approve"
              tone="peach"
              icon={<ShieldCheck className="h-4 w-4" />}
            />
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
            {canRequest && (
              <MakerRequestForm
                actionType={actionType}
                onActionTypeChange={setActionType}
                entityId={entityId}
                onEntityIdChange={setEntityId}
                amount={amount}
                onAmountChange={setAmount}
                feePercent={feePercent}
                onFeePercentChange={setFeePercent}
                reason={reason}
                onReasonChange={setReason}
                effectivePermissions={session.effectivePermissions}
                canRequestRefund={canRequestRefund}
                commissionScopeReady={commissionScopeReady}
                branchScoped={session.branchScoped}
                selectedBranchId={selectedBranchId}
                submitting={submitting}
                onSubmit={(e) => void handleSubmitMakerRequest(e)}
              />
            )}

            <ApprovalQueuePanel
              approvals={finance.approvals}
              currentUserId={session.userId}
              isPrimarySuperAdmin={session.isPrimarySuperAdmin}
              effectivePermissions={session.effectivePermissions}
              canRequest={canRequest}
              canApprove={canApprove}
              canArchiveRequests={canArchiveRequests}
              archivedRequestsOnly={archivedRequestsOnly}
              onToggleArchived={() => setArchivedRequestsOnly((v) => !v)}
              checkerNotes={checkerNotes}
              onCheckerNotesChange={setCheckerNotes}
              submitting={submitting}
              onDecision={(id, decision) => void handleCheckerDecision(id, decision)}
              onArchiveToggle={(id, action) => void archiveFinanceRequest('approval', id, action)}
            />
          </div>

          <PayoutRefundQueues
            payoutRequests={finance.payoutRequests}
            refundRequests={finance.refundRequests}
            approvals={finance.approvals}
            effectivePermissions={session.effectivePermissions}
            canRequest={canRequest}
            canApprove={canApprove}
            canRequestRefund={canRequestRefund}
            canApproveRefund={canApproveRefund}
            archivedRequestsOnly={archivedRequestsOnly}
            submitting={submitting}
            payoutRefById={payoutRefById}
            onPayoutRefChange={(payoutId, value) =>
              setPayoutRefById((prev) => ({ ...prev, [payoutId]: value }))
            }
            onQueuePayoutApproval={(p) => void handleQueuePayoutApproval(p)}
            onSettlePayout={(id) => void handleSettleApprovedPayout(id)}
            onQueueRefundApproval={(r) => void handleQueueRefundApproval(r)}
            onReconcileRefund={(id) => void handleReconcileRefund(id)}
            onArchiveToggle={(reqType, id, action) =>
              void archiveFinanceRequest(reqType, id, action)
            }
          />

          {(session.isPrimarySuperAdmin || session.assignedWorkspaces.includes('payments')) &&
            session.effectivePermissions.includes('payment.view') && (
              <CashCommissionPanel
                selectedBranchId={selectedBranchId || null}
                canRecord={session.effectivePermissions.includes('payout.approve')}
              />
            )}

          <FinanceAuditRecordsSection finance={finance} />

          <FinancialEcosystemPanel
            selectedBranchId={selectedBranchId}
            currentUserId={session.userId}
            effectivePermissions={session.effectivePermissions}
          />
        </>
      )}
    </div>
  );
}
