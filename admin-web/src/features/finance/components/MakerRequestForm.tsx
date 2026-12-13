'use client';

import type { PermissionKey } from '@/lib/contracts';

interface MakerRequestFormProps {
  actionType: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE';
  onActionTypeChange: (value: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE') => void;
  entityId: string;
  onEntityIdChange: (value: string) => void;
  amount: string;
  onAmountChange: (value: string) => void;
  feePercent: string;
  onFeePercentChange: (value: string) => void;
  reason: string;
  onReasonChange: (value: string) => void;
  effectivePermissions: PermissionKey[];
  canRequestRefund: boolean;
  commissionScopeReady: boolean;
  branchScoped: boolean;
  selectedBranchId: string | null;
  submitting: boolean;
  onSubmit: (e: React.FormEvent) => void;
}

export function MakerRequestForm({
  actionType,
  onActionTypeChange,
  entityId,
  onEntityIdChange,
  amount,
  onAmountChange,
  feePercent,
  onFeePercentChange,
  reason,
  onReasonChange,
  effectivePermissions,
  canRequestRefund,
  commissionScopeReady,
  branchScoped,
  selectedBranchId,
  submitting,
  onSubmit,
}: MakerRequestFormProps) {
  return (
    <form
      onSubmit={onSubmit}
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
          onActionTypeChange(
            e.target.value as 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE'
          )
        }
        className="w-full rounded-lg border px-3 py-2 text-sm"
        style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
      >
        <option value="PAYOUT_APPROVAL" disabled={!effectivePermissions.includes('payout.request')}>
          Specialist Payout Request
        </option>
        <option value="REFUND_APPROVAL" disabled={!canRequestRefund}>
          Customer Refund Request
        </option>
        <option value="COMMISSION_CHANGE" disabled={!effectivePermissions.includes('commission.manage')}>
          Platform Commission Rule Change
        </option>
      </select>

      {actionType !== 'COMMISSION_CHANGE' && (
        <input
          type="text"
          required
          value={entityId}
          onChange={(e) => onEntityIdChange(e.target.value)}
          placeholder={actionType === 'PAYOUT_APPROVAL' ? 'Payout UUID' : 'Payment or Refund UUID'}
          className="w-full rounded-lg border px-3 py-2 text-sm font-mono-code"
          style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
        />
      )}

      {actionType === 'COMMISSION_CHANGE' ? (
        <div className="space-y-2">
          <label className="block text-xs font-medium" htmlFor="commission-fee-percent">
            Platform fee (%)
          </label>
          <input
            id="commission-fee-percent"
            type="number"
            step="0.1"
            min="0"
            max="50"
            required
            value={feePercent}
            onChange={(e) => onFeePercentChange(e.target.value)}
            placeholder="15"
            className="w-full rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          />
          <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
            Scope: {selectedBranchId ? 'selected branch' : branchScoped ? 'select an assigned branch' : 'global platform default'}. Specialist share is the remaining percentage. New rules require a second admin; existing booking rates stay as recorded.
          </p>
        </div>
      ) : (
        <input
          type="number"
          min="1"
          required
          value={amount}
          onChange={(e) => onAmountChange(e.target.value)}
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
        onChange={(e) => onReasonChange(e.target.value)}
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
  );
}