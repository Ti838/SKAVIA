import type { FinanceLedgerSnapshot } from '../repository';
import { mustSucceed } from '../must-succeed';
import { prepareWorkerPayoutDisbursement } from '@/server/payments/payout-adapter';
import { type StoreDbClient } from './base';
import type { FinanceRefundsStore } from './finance-refunds-store';
import { DEFAULT_PLATFORM_FEE } from '@/lib/commission';

/** One admin requests, another decides; an approval then takes effect. */
export class FinanceApprovalsStore {
  constructor(
    private readonly db: StoreDbClient,
    private readonly refunds: FinanceRefundsStore
  ) {}

  async getApprovalRequestById(
    approvalId: string
  ): Promise<FinanceLedgerSnapshot['approvals'][number] | null> {
    const { data, error } = await this.db
      .from('maker_checker_approvals')
      .select(
        'approval_id, action_type, entity_type, entity_id, branch_id, payload, idempotency_key, status, maker_user_id, checker_user_id, maker_reason, checker_notes, archived_at, archived_by, created_at, decided_at'
      )
      .eq('approval_id', approvalId)
      .maybeSingle();

    if (error || !data) return null;
    return data as FinanceLedgerSnapshot['approvals'][number];
  }

  async createApprovalRequest(input: {
    actionType: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE' | 'SYSTEM_CONFIG';
    entityType: string;
    entityId: string;
    branchId: string | null;
    payload: Record<string, unknown>;
    idempotencyKey: string;
    makerUserId: string;
    makerReason: string;
  }) {
    const { data: existingDup } = await this.db
      .from('maker_checker_approvals')
      .select('approval_id, status')
      .eq('idempotency_key', input.idempotencyKey)
      .maybeSingle();

    if (existingDup) return existingDup;

    let effectiveEntityId = input.entityId;
    if (input.actionType === 'PAYOUT_APPROVAL') {
      const { data: payoutRow } = await this.db
        .from('payout_requests')
        .select('payout_id, status, amount')
        .eq('payout_id', input.entityId)
        .maybeSingle();
      if (!payoutRow) {
        throw new Error('Target payout_request was not found.');
      }
      if (payoutRow.status === 'Disbursed' || payoutRow.status === 'Rejected') {
        throw new Error(`Payout request is already ${payoutRow.status}.`);
      }
    } else if (input.actionType === 'REFUND_APPROVAL') {
      const { data: refundRow } = await this.db
        .from('refund_requests')
        .select('refund_id, status, approval_id')
        .eq('refund_id', input.entityId)
        .maybeSingle();

      if (!refundRow) {
        // Also support creating a refund_request directly from a target payment_id
        const { data: payRow } = await this.db
          .from('payments')
          .select('payment_id, total_amount, refunded_amount, refund_status, status')
          .eq('payment_id', input.entityId)
          .maybeSingle();
        if (!payRow) {
          throw new Error('Target refund_request or payment was not found.');
        }
        if (payRow.status !== 'Completed' && payRow.status !== 'EscrowHeld') {
          throw new Error(
            `Only Completed or EscrowHeld payments can be refunded (current status: ${payRow.status}).`
          );
        }
        const remainingRefundable = Math.max(
          0,
          Number((Number(payRow.total_amount) - Number(payRow.refunded_amount ?? 0)).toFixed(2))
        );
        const refundAmt = Number(input.payload.amount ?? remainingRefundable);
        if (payRow.refund_status === 'Refunded' || remainingRefundable <= 0.009) {
          throw new Error('This payment has already been fully refunded.');
        }
        if (refundAmt <= 0 || refundAmt > remainingRefundable) {
          throw new Error('Refund amount exceeds the remaining refundable payment balance.');
        }
        const { data: insertedRefund, error: refInsErr } = await this.db
          .from('refund_requests')
          .insert({
            payment_id: payRow.payment_id,
            refund_amount: refundAmt,
            reason: input.makerReason,
            status: 'Requested',
            idempotency_key: `refund-${input.idempotencyKey}`,
            requested_by: input.makerUserId,
          })
          .select('refund_id')
          .single();
        if (refInsErr || !insertedRefund) {
          throw new Error(refInsErr?.message ?? 'Failed creating refund_request record');
        }
        effectiveEntityId = insertedRefund.refund_id;
      } else if (refundRow.status !== 'Requested') {
        throw new Error(`Refund request is ${refundRow.status}. Create a new refund request before another gateway attempt.`);
      } else if (refundRow.status === 'Requested' && refundRow.approval_id) {
        throw new Error('This refund request is already linked to a Maker-Checker approval.');
      }
    }

    const { data, error } = await this.db
      .from('maker_checker_approvals')
      .insert({
        action_type: input.actionType,
        entity_type: input.entityType,
        entity_id: effectiveEntityId,
        branch_id: input.branchId,
        payload: input.payload,
        idempotency_key: input.idempotencyKey,
        status: 'Pending',
        maker_user_id: input.makerUserId,
        maker_reason: input.makerReason,
      })
      .select('approval_id, status')
      .single();

    if (error || !data) throw new Error(error?.message ?? 'Failed creating approval request');

    if (input.actionType === 'PAYOUT_APPROVAL') {
      await mustSucceed(this.db
        .from('payout_requests')
        .update({ approval_id: data.approval_id, status: 'PendingApproval' })
        .eq('payout_id', effectiveEntityId)
        .in('status', ['Requested', 'PendingApproval']), 'Could not link the payout to its approval');
    } else if (input.actionType === 'REFUND_APPROVAL') {
      await mustSucceed(this.db
        .from('refund_requests')
        .update({ approval_id: data.approval_id })
        .eq('refund_id', effectiveEntityId), 'Could not link the refund to its approval');
    }

    return data;
  }

  async decideApprovalRequest(input: {
    approvalId: string;
    checkerUserId: string;
    decision: 'Approved' | 'Rejected';
    checkerNotes: string;
  }) {
    const { data: existing, error: fetchErr } = await this.db
      .from('maker_checker_approvals')
      .select('approval_id, status, maker_user_id, action_type, entity_id, branch_id, payload')
      .eq('approval_id', input.approvalId)
      .single();

    if (fetchErr || !existing) throw new Error('Approval request not found');
    if (existing.status !== 'Pending') {
      throw new Error(`Approval already finalized as ${existing.status}`);
    }
    if (existing.maker_user_id === input.checkerUserId) {
      throw new Error('Maker-Checker violation: requester cannot approve own request');
    }

    const now = new Date().toISOString();
    const { error: updErr } = await this.db
      .from('maker_checker_approvals')
      .update({
        status: input.decision,
        checker_user_id: input.checkerUserId,
        checker_notes: input.checkerNotes,
        decided_at: now,
        executed_at: input.decision === 'Approved' ? now : null,
      })
      .eq('approval_id', input.approvalId)
      .eq('status', 'Pending');

    if (updErr) throw new Error(updErr.message);

    let executionDetail: string | undefined;

    if (input.decision === 'Rejected') {
      if (existing.action_type === 'REFUND_APPROVAL') {
        await mustSucceed(this.db
          .from('refund_requests')
          .update({ status: 'Rejected' })
          .or(`approval_id.eq.${input.approvalId},refund_id.eq.${existing.entity_id}`), 'The refund was not marked as rejected');
      } else if (existing.action_type === 'PAYOUT_APPROVAL') {
        await mustSucceed(this.db
          .from('payout_requests')
          .update({ status: 'Rejected' })
          .or(`approval_id.eq.${input.approvalId},payout_id.eq.${existing.entity_id}`), 'The payout was not marked as rejected');
      }
      return { approval_id: input.approvalId, status: input.decision };
    }

    if (existing.action_type === 'COMMISSION_CHANGE') {
      const payload = existing.payload as Record<string, unknown>;
      const feePercent = Number(payload?.fee_percent ?? payload?.feePercent ?? DEFAULT_PLATFORM_FEE);

      // Deactivate previous active rules in the matching branch scope
      const deactQuery = this.db
        .from('commission_rules')
        .update({ is_active: false })
        .eq('is_active', true)
        .is('category_id', null);
      if (existing.branch_id) {
        await mustSucceed(deactQuery.eq('branch_id', existing.branch_id), 'Could not replace the old commission rate');
      } else {
        await mustSucceed(deactQuery.is('branch_id', null), 'Could not replace the old commission rate');
      }

      await mustSucceed(this.db.from('commission_rules').insert({
        branch_id: existing.branch_id,
        fee_percent: feePercent,
        is_active: true,
        effective_from: now,
        approved_by: input.checkerUserId,
        approval_id: input.approvalId,
      }), 'Could not save the new commission rate');
      executionDetail = `Activated commission rate ${(feePercent * 100).toFixed(1)}%.`;
    } else if (existing.action_type === 'PAYOUT_APPROVAL') {
      const { data: payoutRow } = await this.db
        .from('payout_requests')
        .select('payout_id, amount, channel, destination_masked')
        .or(`approval_id.eq.${input.approvalId},payout_id.eq.${existing.entity_id}`)
        .limit(1)
        .maybeSingle();

      if (payoutRow) {
        await mustSucceed(this.db
          .from('payout_requests')
          .update({ status: 'Approved', approval_id: input.approvalId })
          .eq('payout_id', payoutRow.payout_id), 'The payout was not marked as approved');

        const prep = prepareWorkerPayoutDisbursement({
          payoutId: payoutRow.payout_id,
          channel: payoutRow.channel,
          amount: Number(payoutRow.amount ?? 0),
          destinationMasked: payoutRow.destination_masked,
        });
        executionDetail = prep.note;
      }
    } else if (existing.action_type === 'REFUND_APPROVAL') {
      executionDetail = await this.refunds.processApprovedRefund(input.approvalId, input.checkerNotes);
    }

    return { approval_id: input.approvalId, status: input.decision, executionDetail };
  }
}
