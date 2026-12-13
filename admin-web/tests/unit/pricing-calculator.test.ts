import { describe, expect, it } from 'vitest';
import {
  calculateFinancialBreakdown,
  calculateNetPayoutWithOffsets,
  calculateProportionalRefundSplit,
} from '@/server/finance/pricing-calculator';

describe('pricing-calculator', () => {
  it('computes 15/85/0 split and reconciles multi-worker team residual to exact poisha', () => {
    const res = calculateFinancialBreakdown({
      grossAmountBdt: 1000,
      commissionRate: 0.15,
      taxRule: { ratePercent: 0, appliesTo: 'none' },
      workerShares: [
        { workerProfileId: 'w1', allocationType: 'PERCENTAGE', allocationValue: 33.33, isTeamLeader: true },
        { workerProfileId: 'w2', allocationType: 'PERCENTAGE', allocationValue: 33.33 },
        { workerProfileId: 'w3', allocationType: 'PERCENTAGE', allocationValue: 33.34 },
      ],
    });
    expect(res.platformFeeBdt).toBe(150);
    expect(res.workerPoolBdt).toBe(850);
    expect(res.taxAmountBdt).toBe(0);
    const allocSum = res.workerAllocations.reduce((s, a) => s + a.amountBdt, 0);
    expect(Number(allocSum.toFixed(2))).toBe(850);
  });

  it('splits partial and final cumulative refunds proportionally against original payment pool', () => {
    const first = calculateProportionalRefundSplit({
      originalTotalBdt: 1000,
      originalWorkerBdt: 850,
      refundAmountBdt: 400,
    });
    expect(first.workerShareRefundBdt).toBe(340);
    expect(first.skaviaShareRefundBdt).toBe(60);

    const second = calculateProportionalRefundSplit({
      originalTotalBdt: 1000,
      originalWorkerBdt: 850,
      refundAmountBdt: 600,
      priorRefundTotalBdt: 400,
      priorWorkerShareBdt: 340,
    });
    expect(second.workerShareRefundBdt).toBe(510);
    expect(second.skaviaShareRefundBdt).toBe(90);
    expect(second.cumulativeRefundBdt).toBe(1000);
  });

  it('applies refund recovery and cash commission offsets strictly before net payout', () => {
    const payout = calculateNetPayoutWithOffsets({
      requestedGrossBdt: 2500,
      outstandingCashCommissionBdt: 450,
      outstandingRecoveryDueBdt: 300,
    });
    expect(payout.recoveryOffsetBdt).toBe(300);
    expect(payout.cashCommissionOffsetBdt).toBe(450);
    expect(payout.netPayableBdt).toBe(1750);
  });
});
