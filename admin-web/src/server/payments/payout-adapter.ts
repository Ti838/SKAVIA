import { getServerEnvConfig } from '@/server/config/env';

export interface PayoutPreparationResult {
  mode: 'manual_settlement' | 'disabled';
  readyForDisbursement: boolean;
  note: string;
}

/**
 * Prepares or validates worker disbursement after dual-control Maker-Checker approval.
 * In `manual_settlement` mode (default without B2C bKash/Nagad payout contract),
 * Finance settles via official MFS merchant portal/bank transfer and records
 * the external transaction reference via `POST /api/admin/finance/payouts/[id]/settle`.
 */
export function prepareWorkerPayoutDisbursement(input: {
  payoutId: string;
  channel: string;
  amount: number;
  destinationMasked: string;
}): PayoutPreparationResult {
  const cfg = getServerEnvConfig();
  if (cfg.payoutDisbursementMode === 'disabled') {
    return {
      mode: 'disabled',
      readyForDisbursement: false,
      note: 'Payout disbursement is paused by server configuration.',
    };
  }

  return {
    mode: 'manual_settlement',
    readyForDisbursement: true,
    note: `Approved ৳${input.amount.toFixed(2)} ${input.channel} payout (${input.destinationMasked}) for disbursement reference entry.`,
  };
}
