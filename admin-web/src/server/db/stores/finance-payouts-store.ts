import { mustSucceed } from '../must-succeed';
import { sendPayoutDisbursedEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, type StoreDbClient } from './base';
import { DEFAULT_PLATFORM_FEE } from '@/lib/commission';

/** Marks an approved payout as sent and takes it off the specialist's balance. */
export class FinancePayoutsStore {
  constructor(private readonly db: StoreDbClient) {}

  async settlePayoutRequest(input: {
    payoutId: string;
    actorUserId: string;
    gatewayPayoutRef: string;
    notes?: string;
  }) {
    const { data: payout, error: pErr } = await this.db
      .from('payout_requests')
      .select('payout_id, worker_profile_id, amount, channel, destination_masked, status, archived_at')
      .eq('payout_id', input.payoutId)
      .single();

    if (pErr || !payout) throw new Error('Payout request not found.');
    if (payout.archived_at) {
      throw new Error('Restore the archived payout request before settlement.');
    }
    if (payout.status !== 'Approved') {
      throw new Error(`Payout must be Approved by Maker-Checker before settlement (current: ${payout.status}).`);
    }

    const now = new Date().toISOString();
    // Read the balance first: once the payout is marked as sent it has to come off.
    const { data: availRows, error: availErr } = await this.db
      .from('worker_earnings')
      .select('earning_id, payment_id, amount')
      .eq('worker_profile_id', payout.worker_profile_id)
      .eq('status', 'Available')
      .order('created_at', { ascending: true });
    if (availErr) throw new Error(`Could not read the specialist's balance: ${availErr.message}`);

    const { data: updatedPayout, error: updErr } = await this.db
      .from('payout_requests')
      .update({
        status: 'Disbursed',
        gateway_payout_ref: input.gatewayPayoutRef,
        processed_at: now,
      })
      .eq('payout_id', input.payoutId)
      .eq('status', 'Approved')
      .is('archived_at', null)
      .select('payout_id')
      .maybeSingle();

    if (updErr) throw new Error(updErr.message);
    if (!updatedPayout) throw new Error('Payout changed before settlement; refresh and try again.');

    // FIFO transition of Available worker_earnings up to payout.amount
    let remaining = Number(payout.amount);
    let settledCount = 0;
    for (const row of availRows ?? []) {
      if (remaining <= 0.009) break;
      const rowAmt = Number(row.amount ?? 0);
      if (rowAmt <= remaining + 0.009) {
        await mustSucceed(this.db
          .from('worker_earnings')
          .update({ status: 'Withdrawn', payout_id: input.payoutId })
          .eq('earning_id', row.earning_id), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
        remaining -= rowAmt;
        settledCount++;
      } else {
        // Partial deduction from an earning row: keep remainder Available & split withdrawn record
        const leftover = Number((rowAmt - remaining).toFixed(2));
        await mustSucceed(this.db
          .from('worker_earnings')
          .update({ amount: leftover })
          .eq('earning_id', row.earning_id), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
        await mustSucceed(this.db.from('worker_earnings').insert({
          worker_profile_id: payout.worker_profile_id,
          payment_id: row.payment_id,
          amount: Number(remaining.toFixed(2)),
          status: 'Withdrawn',
          payout_id: input.payoutId,
          created_at: now,
        }), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
        remaining = 0;
        settledCount++;
      }
    }

    // Consume outstanding Cash-job commission due via immutable EARNINGS_OFFSET_APPLIED
    const { data: ledgerRows, error: ledgerErr } = await this.db
      .from('worker_commission_ledger')
      .select('entry_type, amount_bdt, commission_percent_snapshot')
      .eq('worker_profile_id', payout.worker_profile_id);

    if (ledgerErr) throw new Error(`The payout is marked as sent, but commission owed could not be read: ${ledgerErr.message}`);

    let dueTotal = 0;
    let offsetTotal = 0;
    let dueRateWeightedTotal = 0;
    for (const entry of ledgerRows ?? []) {
      const amt = Number(entry.amount_bdt ?? 0);
      if (entry.entry_type === 'CASH_COMMISSION_DUE') {
        dueTotal += amt;
        dueRateWeightedTotal +=
          amt * Number(entry.commission_percent_snapshot ?? DEFAULT_PLATFORM_FEE);
      }
      if (entry.entry_type === 'EARNINGS_OFFSET_APPLIED') offsetTotal += amt;
    }
    let outstandingCommissionDue = Math.max(0, Number((dueTotal - offsetTotal).toFixed(2)));
    let appliedCommissionOffset = 0;

    if (outstandingCommissionDue > 0.009) {
      const { data: postAvailRows } = await this.db
        .from('worker_earnings')
        .select('earning_id, payment_id, amount')
        .eq('worker_profile_id', payout.worker_profile_id)
        .eq('status', 'Available')
        .order('created_at', { ascending: true });

      for (const row of postAvailRows ?? []) {
        if (outstandingCommissionDue <= 0.009) break;
        const rowAmt = Number(row.amount ?? 0);
        if (rowAmt <= outstandingCommissionDue + 0.009) {
          await mustSucceed(this.db
            .from('worker_earnings')
            .update({ status: 'Withdrawn', payout_id: input.payoutId })
            .eq('earning_id', row.earning_id), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
          outstandingCommissionDue -= rowAmt;
          appliedCommissionOffset += rowAmt;
        } else {
          const leftover = Number((rowAmt - outstandingCommissionDue).toFixed(2));
          await mustSucceed(this.db
            .from('worker_earnings')
            .update({ amount: leftover })
            .eq('earning_id', row.earning_id), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
          await mustSucceed(this.db.from('worker_earnings').insert({
            worker_profile_id: payout.worker_profile_id,
            payment_id: row.payment_id,
            amount: Number(outstandingCommissionDue.toFixed(2)),
            status: 'Withdrawn',
            payout_id: input.payoutId,
            created_at: now,
          }), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
          appliedCommissionOffset += outstandingCommissionDue;
          outstandingCommissionDue = 0;
        }
      }

      if (appliedCommissionOffset > 0.009) {
        await mustSucceed(this.db.from('worker_commission_ledger').insert({
          worker_profile_id: payout.worker_profile_id,
          payout_id: input.payoutId,
          entry_type: 'EARNINGS_OFFSET_APPLIED',
          amount_bdt: Number(appliedCommissionOffset.toFixed(2)),
          commission_percent_snapshot:
            dueTotal > 0
              ? Number((dueRateWeightedTotal / dueTotal).toFixed(4))
              : DEFAULT_PLATFORM_FEE,
          notes: `Automatic Cash-commission offset applied during payout ${input.payoutId}`,
          created_by: input.actorUserId,
          created_at: now,
        }), 'The payout is marked as sent, but the balance was not updated. Check it before paying this specialist again');
      }
    }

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
      settled_earnings_count: settledCount,
    };
  }
}
