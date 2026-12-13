/**
 * Centralized SKAVIA Pricing, Commission & Tax Calculator.
 * Performs all monetary arithmetic in integer minor units (poisha = 1/100 BDT)
 * to eliminate IEEE-754 floating-point drift across bookings, team splits,
 * proportional refunds, and net cash-offset payout settlements.
 */

export interface TaxRuleInput {
  ratePercent: number; // e.g., 0.00 to 0.50 (0% when unconfigured)
  appliesTo: 'gross_amount' | 'platform_fee' | 'none';
}

export interface WorkerShareInput {
  workerProfileId: string;
  allocationType: 'PERCENTAGE' | 'FIXED_AMOUNT';
  allocationValue: number;
  isTeamLeader?: boolean;
}

export interface CalculatedWorkerAllocation {
  workerProfileId: string;
  amountBdt: number;
  allocationPercent: number;
}

export interface FinancialBreakdownResult {
  grossAmountBdt: number;
  workerPoolBdt: number;
  platformFeeBdt: number;
  taxAmountBdt: number;
  commissionRate: number;
  taxRate: number;
  workerAllocations: CalculatedWorkerAllocation[];
}

export function toPoisha(amountBdt: number): number {
  if (!Number.isFinite(amountBdt)) {
    throw new Error('Monetary amount must be a finite number.');
  }
  return Math.round(amountBdt * 100);
}

export function fromPoisha(poisha: number): number {
  return Number((poisha / 100).toFixed(2));
}

export function calculateFinancialBreakdown(input: {
  grossAmountBdt: number;
  commissionRate: number;
  taxRule?: TaxRuleInput | null;
  workerShares?: WorkerShareInput[];
}): FinancialBreakdownResult {
  if (!Number.isFinite(input.grossAmountBdt) || input.grossAmountBdt <= 0) {
    throw new Error('Gross amount must be strictly positive.');
  }
  if (!Number.isFinite(input.commissionRate) || input.commissionRate < 0 || input.commissionRate > 0.5) {
    throw new Error('Commission rate must be between 0% and 50%.');
  }

  const grossPoisha = toPoisha(input.grossAmountBdt);
  const feePoisha = Math.round(grossPoisha * input.commissionRate);
  const workerPoolPoisha = grossPoisha - feePoisha;

  let taxPoisha = 0;
  const taxRate = input.taxRule && input.taxRule.appliesTo !== 'none'
    ? Math.max(0, Math.min(0.5, input.taxRule.ratePercent))
    : 0;
  if (taxRate > 0 && input.taxRule) {
    const taxableBase = input.taxRule.appliesTo === 'gross_amount' ? grossPoisha : feePoisha;
    taxPoisha = Math.round(taxableBase * taxRate);
  }

  const workerAllocations: CalculatedWorkerAllocation[] = [];
  const shares = input.workerShares ?? [];
  if (shares.length > 0) {
    const ordered = [...shares].sort((a, b) => Number(Boolean(b.isTeamLeader)) - Number(Boolean(a.isTeamLeader)));
    const hasFixed = ordered.some((s) => s.allocationType === 'FIXED_AMOUNT');
    const denominator = hasFixed
      ? ordered.filter((s) => s.allocationType === 'FIXED_AMOUNT').reduce((sum, s) => sum + Math.max(0, s.allocationValue), 0)
      : ordered.filter((s) => s.allocationType === 'PERCENTAGE').reduce((sum, s) => sum + Math.max(0, s.allocationValue), 0);

    if (denominator > 0) {
      let runningPoisha = 0;
      ordered.forEach((share, idx) => {
        const isLast = idx === ordered.length - 1;
        let allocPoisha: number;
        if (isLast) {
          allocPoisha = Math.max(0, workerPoolPoisha - runningPoisha);
        } else {
          allocPoisha = Math.round(workerPoolPoisha * (Math.max(0, share.allocationValue) / denominator));
        }
        runningPoisha += allocPoisha;
        workerAllocations.push({
          workerProfileId: share.workerProfileId,
          amountBdt: fromPoisha(allocPoisha),
          allocationPercent: workerPoolPoisha > 0
            ? Number(((allocPoisha / workerPoolPoisha) * 100).toFixed(2))
            : 0,
        });
      });
    }
  }

  return {
    grossAmountBdt: fromPoisha(grossPoisha),
    workerPoolBdt: fromPoisha(workerPoolPoisha),
    platformFeeBdt: fromPoisha(feePoisha),
    taxAmountBdt: fromPoisha(taxPoisha),
    commissionRate: Number(input.commissionRate.toFixed(4)),
    taxRate: Number(taxRate.toFixed(4)),
    workerAllocations,
  };
}

export function calculateProportionalRefundSplit(input: {
  originalTotalBdt: number;
  originalWorkerBdt: number;
  refundAmountBdt: number;
  priorRefundTotalBdt?: number;
  priorWorkerShareBdt?: number;
}): { workerShareRefundBdt: number; skaviaShareRefundBdt: number; cumulativeRefundBdt: number } {
  const totalPoisha = toPoisha(input.originalTotalBdt);
  const origWorkerPoisha = toPoisha(input.originalWorkerBdt);
  const refundPoisha = toPoisha(input.refundAmountBdt);
  const priorRefundPoisha = toPoisha(input.priorRefundTotalBdt ?? 0);
  const priorWorkerPoisha = toPoisha(input.priorWorkerShareBdt ?? 0);

  if (refundPoisha <= 0) throw new Error('Refund amount must be positive.');
  const cumulativePoisha = priorRefundPoisha + refundPoisha;
  if (cumulativePoisha > totalPoisha + 1) {
    throw new Error('Cumulative refund exceeds original payment total.');
  }

  const cumulativeWorkerTargetPoisha = Math.round((cumulativePoisha * origWorkerPoisha) / totalPoisha);
  const workerRefundPoisha = Math.max(0, cumulativeWorkerTargetPoisha - priorWorkerPoisha);
  const skaviaRefundPoisha = Math.max(0, refundPoisha - workerRefundPoisha);

  return {
    workerShareRefundBdt: fromPoisha(workerRefundPoisha),
    skaviaShareRefundBdt: fromPoisha(skaviaRefundPoisha),
    cumulativeRefundBdt: fromPoisha(cumulativePoisha),
  };
}

export function calculateNetPayoutWithOffsets(input: {
  requestedGrossBdt: number;
  outstandingCashCommissionBdt: number;
  outstandingRecoveryDueBdt: number;
}): {
  grossAmountBdt: number;
  cashCommissionOffsetBdt: number;
  recoveryOffsetBdt: number;
  netPayableBdt: number;
} {
  const gross = toPoisha(input.requestedGrossBdt);
  const cashDue = Math.max(0, toPoisha(input.outstandingCashCommissionBdt));
  const recDue = Math.max(0, toPoisha(input.outstandingRecoveryDueBdt));

  const recOffset = Math.min(gross, recDue);
  const remainingAfterRec = gross - recOffset;
  const cashOffset = Math.min(remainingAfterRec, cashDue);
  const netPayable = Math.max(0, remainingAfterRec - cashOffset);

  return {
    grossAmountBdt: fromPoisha(gross),
    cashCommissionOffsetBdt: fromPoisha(cashOffset),
    recoveryOffsetBdt: fromPoisha(recOffset),
    netPayableBdt: fromPoisha(netPayable),
  };
}
