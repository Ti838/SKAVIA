import { getServerEnvConfig } from '@/server/config/env';

export interface PayoutPreparationResult {
  mode: 'manual_settlement' | 'disabled';
  autoPayoutStatus: 'AUTO_PAYOUT_UNCONFIGURED';
  readyForDisbursement: boolean;
  note: string;
}

/**
 * Prepares or validates worker disbursement after dual-control Maker-Checker approval.
 * Automated MFS/Bank B2C payout disbursement is explicitly UNCONFIGURED
 * (`AUTO_PAYOUT_UNCONFIGURED`); Finance settles via official MFS merchant portal
 * or bank transfer and records the external reference via
 * `POST /api/admin/finance/payouts/[id]/settle`.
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
      autoPayoutStatus: 'AUTO_PAYOUT_UNCONFIGURED',
      readyForDisbursement: false,
      note: 'Payout disbursement is paused and automated B2C MFS payouts are UNCONFIGURED.',
    };
  }

  return {
    mode: 'manual_settlement',
    autoPayoutStatus: 'AUTO_PAYOUT_UNCONFIGURED',
    readyForDisbursement: true,
    note: `Approved ৳${input.amount.toFixed(2)} ${input.channel} payout (${input.destinationMasked}) for manual disbursement reference entry (automated MFS B2C API is UNCONFIGURED).`,
  };
}
