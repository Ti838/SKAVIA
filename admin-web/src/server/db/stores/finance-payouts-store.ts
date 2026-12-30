import type { CashCommissionDue } from '@/lib/contracts';
import { sendPayoutDisbursedEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, type StoreDbClient } from './base';

/** A receipt the database refused; the message is safe to show to Finance. */
export class CashCommissionRejectedError extends Error {}

/**
 * Marks an approved payout as sent and takes it off the specialist's balance,
 * and records cash commission a specialist paid to the company by hand.
 */
export class FinancePayoutsStore {
  constructor(private readonly db: StoreDbClient) {}

  async listCashCommissionDues(branchFilter: string[] | null): Promise<CashCommissionDue[]> {
    const { data, error } = await this.db.rpc('list_cash_commission_dues', {
      p_branch_ids: branchFilter,
    });
    if (error) throw new Error(`Failed reading commission dues: ${error.message}`);
    return ((data ?? []) as Array<{
      worker_profile_id: string;
      worker_name: string | null;
      branch_id: string | null;
      outstanding_bdt: number | string;
    }>).map((row) => ({
      worker_profile_id: row.worker_profile_id,
      worker_name: row.worker_name ?? 'Specialist',
      branch_id: row.branch_id,
      outstanding: Number(row.outstanding_bdt),
    }));
  }

  async recordCashCommissionReceipt(input: {
    workerProfileId: string;
    amount: number;
    method: string;
    reference: string;
    actorUserId: string;
  }) {
    const { data, error } = await this.db.rpc('record_cash_commission_receipt', {
      p_worker_profile_id: input.workerProfileId,
      p_amount: input.amount,
      p_method: input.method,
      p_reference: input.reference,
      p_actor_user_id: input.actorUserId,
    });
    // P0001 is a RAISE EXCEPTION from the function: a rule, not a fault.
    if (error?.code === 'P0001') throw new CashCommissionRejectedError(error.message);
    if (error) throw new Error(error.message);
    const receipt = data as {
      already_recorded: boolean;
      ledger_id: string;
      user_id: string | null;
      amount: number | string;
      outstanding: number | string;
    } | null;
    if (!receipt) throw new Error('No result returned; refresh and check the due before recording again.');

    if (!receipt.already_recorded && receipt.user_id) {
      await this.db.from('notifications').insert({
        user_id: receipt.user_id,
        title: 'Commission Payment Received',
        body: `SKAVIA received ৳${Number(receipt.amount).toFixed(2)} cash commission by ${input.method}. Ref: ${input.reference}.`,
        type: 'commission_received',
        reference_id: receipt.ledger_id,
      });
    }

    return {
      ledger_id: receipt.ledger_id,
      already_recorded: receipt.already_recorded,
      amount: Number(receipt.amount),
      outstanding: Number(receipt.outstanding),
    };
  }

  async settlePayoutRequest(input: {
    payoutId: string;
    actorUserId: string;
    gatewayPayoutRef: string;
    notes?: string;
  }) {
    // One database transaction: the payout, the earnings and the commission
    // offset all change together or not at all.
    const { data, error } = await this.db.rpc('settle_payout_request', {
      p_payout_id: input.payoutId,
      p_actor_user_id: input.actorUserId,
      p_gateway_payout_ref: input.gatewayPayoutRef,
    });
    if (error) throw new Error(error.message);
    const payout = data as {
      worker_profile_id: string;
      amount: number | string;
      channel: string | null;
      destination_masked: string | null;
      settled_earnings_count: number;
    } | null;
    if (!payout) throw new Error('Payout settlement returned no result; refresh and check the payout.');

    const { data: wp } = await this.db
      .from('worker_profiles')
      .select('user_id')
      .eq('worker_profile_id', payout.worker_profile_id)
      .maybeSingle();

    if (wp?.user_id) {
      await this.db.from('notifications').insert({
        user_id: wp.user_id,
        title: 'Payout Disbursed',
        body: `৳${Number(payout.amount).toFixed(0)} sent to ${payout.channel} (${payout.destination_masked}). Ref: ${input.gatewayPayoutRef}.`,
        type: 'payout_disbursed',
        reference_id: input.payoutId,
      });

      await dispatchBestEffortUserEmail(this.db, wp.user_id, ({ email, fullName }) =>
        sendPayoutDisbursedEmail({
          to: email,
          workerName: fullName,
          payoutId: input.payoutId,
          amountBdt: Number(payout.amount),
          channel: String(payout.channel || 'Payout'),
          destinationMasked: String(payout.destination_masked || 'Verified account'),
          gatewayPayoutRef: input.gatewayPayoutRef,
        })
      );
    }

    return {
      payout_id: input.payoutId,
      status: 'Disbursed',
      gateway_payout_ref: input.gatewayPayoutRef,
      settled_earnings_count: payout.settled_earnings_count,
    };
  }
}
