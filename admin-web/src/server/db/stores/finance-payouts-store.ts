import { sendPayoutDisbursedEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, type StoreDbClient } from './base';

/** Marks an approved payout as sent and takes it off the specialist's balance. */
export class FinancePayoutsStore {
  constructor(private readonly db: StoreDbClient) {}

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
