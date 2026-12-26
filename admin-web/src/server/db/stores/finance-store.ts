import type {
  FinanceLedgerSnapshot,
  FinanceRequestArchiveFilter,
  FinanceRequestArchiveTarget,
  FinanceRequestArchiveType,
} from '../repository';
import { mustSucceed } from '../must-succeed';
import { prepareWorkerPayoutDisbursement } from '@/server/payments/payout-adapter';
import { executeSslCommerzRefund, querySslCommerzRefundStatus } from '@/server/payments/sslcommerz-refund';
import { sendPayoutDisbursedEmail, sendRefundCreditNoteEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, firstJoined, type StoreDbClient } from './base';

export class SupabaseFinanceStore {
  constructor(private readonly db: StoreDbClient) {}

  private async getPendingApprovalId(
    entityId: string,
    actionType: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL'
  ): Promise<string | null> {
    const { data, error } = await this.db
      .from('maker_checker_approvals')
      .select('approval_id')
      .eq('entity_id', entityId)
      .eq('action_type', actionType)
      .eq('status', 'Pending')
      .is('archived_at', null)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();
    if (error) throw new Error(`Failed reading linked finance approval: ${error.message}`);
    return data?.approval_id ? String(data.approval_id) : null;
  }

  async getFinanceSnapshot(
    branchFilter: string[] | null,
    archiveFilter: FinanceRequestArchiveFilter = 'active'
  ): Promise<FinanceLedgerSnapshot> {
    const paymentsQuery = this.db
      .from('payments')
      .select('payment_id, branch_id, client_id, total_amount, skavia_fee, commission_percent_snapshot, status, paid_at, created_at, users(full_name), transactions(gateway_name, gateway_tx_id), invoices(invoice_number)')
      .order('created_at', { ascending: false })
      .limit(150);
    const approvalsQuery = this.db
      .from('maker_checker_approvals')
      .select(
        'approval_id, action_type, entity_type, entity_id, branch_id, payload, idempotency_key, status, maker_user_id, checker_user_id, maker_reason, checker_notes, archived_at, archived_by, created_at, decided_at'
      )
      .order('created_at', { ascending: false })
      .limit(100);
    if (branchFilter && branchFilter.length > 0) {
      paymentsQuery.in('branch_id', branchFilter);
      approvalsQuery.in('branch_id', branchFilter);
    }

    const [payRes, appRes, rulesRes, earnRes, payoutsRes, refundsRes, reconRes, receiptsRes, notesRes] = await Promise.all([
      paymentsQuery,
      approvalsQuery,
      this.db
        .from('commission_rules')
        .select('rule_id, branch_id, category_id, fee_percent, is_active, effective_from, approved_by')
        .order('created_at', { ascending: false }),
      this.db.from('worker_earnings').select('amount, status, worker_profiles(branch_id)'),
      this.db
        .from('payout_requests')
        .select('payout_id, worker_profile_id, amount, channel, destination_masked, status, approval_id, gateway_payout_ref, archived_at, archived_by, created_at, processed_at, worker_profiles(branch_id, users(full_name))')
        .order('created_at', { ascending: false })
        .limit(100),
      this.db
        .from('refund_requests')
        .select('refund_id, payment_id, dispute_id, refund_amount, approved_refund_amount, refund_trans_id, reason, status, approval_id, gateway_refund_id, archived_at, archived_by, created_at, refunded_at, payments(branch_id)')
        .order('created_at', { ascending: false })
        .limit(100),
      this.db
        .from('reconciliation_runs')
        .select('run_id, period_start, period_end, total_payments, total_worker_earnings, total_skavia_fee, total_refunds, total_payouts, variance_amount, status, notes, created_at')
        .order('created_at', { ascending: false })
        .limit(20),
      this.db
        .from('payment_receipts')
        .select('receipt_id, payment_id, receipt_number, client_id, amount_bdt, currency, payment_method, gateway_tx_id, status, email_delivery_status, paid_at, users(full_name)')
        .order('paid_at', { ascending: false })
        .limit(150),
      this.db
        .from('credit_notes')
        .select('credit_note_id, refund_request_id, payment_id, credit_note_number, client_id, refund_amount, currency, gateway_refund_id, reason, issued_at')
        .order('issued_at', { ascending: false })
        .limit(100),
    ]);

    const payments = (payRes.data ?? [])
      .filter((p) => !branchFilter || (p.branch_id && branchFilter.includes(p.branch_id)))
      .map((p) => {
        const u = firstJoined(p.users);
        const tx = firstJoined(p.transactions);
        const inv = firstJoined(p.invoices);
        return {
          payment_id: p.payment_id,
          branch_id: p.branch_id ?? null,
          client_id: p.client_id,
          client_name: u?.full_name ?? 'Client',
          total_amount: Number(p.total_amount ?? 0),
          skavia_fee: Number(p.skavia_fee ?? 0),
          commission_percent_snapshot: Number(p.commission_percent_snapshot ?? 0.15),
          status: p.status,
          paid_at: p.paid_at ?? null,
          created_at: p.created_at,
          gateway_name: (tx as { gateway_name?: string } | null)?.gateway_name ?? null,
          gateway_tx_id: (tx as { gateway_tx_id?: string } | null)?.gateway_tx_id ?? null,
          invoice_number: (inv as { invoice_number?: string } | null)?.invoice_number ?? null,
        };
      });

    const completedPayments = payments.filter((p) => p.status === 'Completed');
    const allApprovals = (appRes.data ?? []).filter(
      (a) => !branchFilter || !a.branch_id || branchFilter.includes(a.branch_id)
    );
    const filterArchiveState = <T extends { archived_at: string | null }>(rows: T[]) =>
      archiveFilter === 'all'
        ? rows
        : rows.filter((row) => Boolean(row.archived_at) === (archiveFilter === 'archived'));
    const approvals = filterArchiveState(allApprovals);

    const allPayoutRequests = (payoutsRes.data ?? [])
      .filter((r) => {
        if (!branchFilter) return true;
        const wp = firstJoined(r.worker_profiles) as { branch_id?: string | null } | null;
        return Boolean(wp?.branch_id && branchFilter.includes(wp.branch_id));
      })
      .map((r) => {
        const wp = firstJoined(r.worker_profiles) as {
          branch_id?: string | null;
          users?: { full_name?: string } | Array<{ full_name?: string }>;
        } | null;
        const wu = wp?.users ? (Array.isArray(wp.users) ? wp.users[0] : wp.users) : null;
        return {
          payout_id: r.payout_id,
          worker_profile_id: r.worker_profile_id,
          worker_name: wu?.full_name ?? 'Verified Specialist',
          amount: Number(r.amount ?? 0),
          channel: r.channel,
          destination_masked: r.destination_masked,
          status: r.status,
          approval_id: r.approval_id ?? null,
          gateway_payout_ref: r.gateway_payout_ref ?? null,
          branch_id: wp?.branch_id ?? null,
          archived_at: r.archived_at ?? null,
          archived_by: r.archived_by ?? null,
          created_at: r.created_at,
          processed_at: r.processed_at ?? null,
        };
      });
    const payoutRequests = filterArchiveState(allPayoutRequests);

    const allRefundRequests = (refundsRes.data ?? [])
      .filter((r) => {
        if (!branchFilter) return true;
        const pay = firstJoined(r.payments) as { branch_id?: string | null } | null;
        return Boolean(pay?.branch_id && branchFilter.includes(pay.branch_id));
      })
      .map((r) => {
        const payment = firstJoined(r.payments) as { branch_id?: string | null } | null;
        return {
          refund_id: r.refund_id,
          payment_id: r.payment_id,
          dispute_id: r.dispute_id ?? null,
          refund_amount: Number(r.refund_amount ?? 0),
          approved_refund_amount:
            r.approved_refund_amount == null ? null : Number(r.approved_refund_amount),
          refund_trans_id: r.refund_trans_id == null ? null : String(r.refund_trans_id),
          branch_id: payment?.branch_id ?? null,
          reason: r.reason,
          status: r.status,
          approval_id: r.approval_id ?? null,
          gateway_refund_id: r.gateway_refund_id ?? null,
          archived_at: r.archived_at ?? null,
          archived_by: r.archived_by ?? null,
          created_at: r.created_at,
          refunded_at: r.refunded_at ?? null,
        };
      });
    const refundRequests = filterArchiveState(allRefundRequests);

    const earningsFiltered = (earnRes.data ?? []).filter((e) => {
      if (!branchFilter) return true;
      const wp = firstJoined(e.worker_profiles) as { branch_id?: string | null } | null;
      return Boolean(wp?.branch_id && branchFilter.includes(wp.branch_id));
    });

    const pendingPayoutsAmount = allPayoutRequests
      .filter((r) => r.status === 'Requested' || r.status === 'PendingApproval' || r.status === 'Approved')
      .reduce((s, r) => s + r.amount, 0);

    const pendingRefundsAmount = allRefundRequests
      .filter((r) => r.status === 'Requested' || r.status === 'Approved' || r.status === 'Processing')
      .reduce((s, r) => s + (r.approved_refund_amount ?? r.refund_amount), 0);

    return {
      summary: {
        completedPaymentsTotal: completedPayments.reduce((s, p) => s + p.total_amount, 0),
        skaviaFeeTotal: completedPayments.reduce((s, p) => s + p.skavia_fee, 0),
        workerEarningsTotal: earningsFiltered
          .filter((e) => e.status !== 'Reversed')
          .reduce((s, e) => s + Number(e.amount ?? 0), 0),
        pendingApprovalsCount: allApprovals.filter((a) => a.status === 'Pending').length,
        pendingPayoutsAmount,
        pendingRefundsAmount,
      },
      payments,
      approvals: approvals as FinanceLedgerSnapshot['approvals'],
      commissionRules: (rulesRes.data ?? []) as FinanceLedgerSnapshot['commissionRules'],
      payoutRequests,
      refundRequests,
      reconciliationRuns: (reconRes.data ?? []).map((r) => ({
        run_id: r.run_id,
        period_start: r.period_start,
        period_end: r.period_end,
        total_payments: Number(r.total_payments ?? 0),
        total_worker_earnings: Number(r.total_worker_earnings ?? 0),
        total_skavia_fee: Number(r.total_skavia_fee ?? 0),
        total_refunds: Number(r.total_refunds ?? 0),
        total_payouts: Number(r.total_payouts ?? 0),
        variance_amount: Number(r.variance_amount ?? 0),
        status: r.status,
        notes: r.notes ?? null,
        created_at: r.created_at,
      })),
      receipts: (receiptsRes.data ?? []).map((rec) => {
        const ru = firstJoined(rec.users) as { full_name?: string } | null;
        return {
          receipt_id: String(rec.receipt_id),
          payment_id: String(rec.payment_id),
          receipt_number: String(rec.receipt_number),
          client_id: String(rec.client_id),
          client_name: ru?.full_name ?? 'SKAVIA Customer',
          amount_bdt: Number(rec.amount_bdt ?? 0),
          currency: String(rec.currency ?? 'BDT'),
          payment_method: String(rec.payment_method ?? 'SSLCommerz'),
          gateway_tx_id: String(rec.gateway_tx_id ?? ''),
          status: String(rec.status ?? 'Paid'),
          email_delivery_status: rec.email_delivery_status ? String(rec.email_delivery_status) : null,
          paid_at: String(rec.paid_at),
        };
      }),
      creditNotes: (notesRes.data ?? []).map((n) => ({
        credit_note_id: String(n.credit_note_id),
        refund_request_id: String(n.refund_request_id),
        payment_id: String(n.payment_id),
        credit_note_number: String(n.credit_note_number),
        client_id: String(n.client_id),
        refund_amount: Number(n.refund_amount ?? 0),
        currency: String(n.currency ?? 'BDT'),
        gateway_refund_id: n.gateway_refund_id ? String(n.gateway_refund_id) : null,
        reason: n.reason ? String(n.reason) : null,
        issued_at: String(n.issued_at),
      })),
    };
  }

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

  async getFinanceRequestArchiveTarget(
    requestType: FinanceRequestArchiveType,
    entityId: string
  ): Promise<FinanceRequestArchiveTarget | null> {
    if (requestType === 'approval') {
      const { data, error } = await this.db
        .from('maker_checker_approvals')
        .select('approval_id, action_type, status, branch_id, archived_at')
        .eq('approval_id', entityId)
        .maybeSingle();
      if (error) throw new Error(`Failed reading approval archive target: ${error.message}`);
      if (!data) return null;
      return {
        requestType,
        entityId,
        status: String(data.status),
        branchId: data.branch_id ? String(data.branch_id) : null,
        actionType: data.action_type ? String(data.action_type) : null,
        relatedApprovalId: null,
        archivedAt: data.archived_at ? String(data.archived_at) : null,
      };
    }

    if (requestType === 'payout') {
      const { data, error } = await this.db
        .from('payout_requests')
        .select('payout_id, status, approval_id, archived_at, worker_profiles(branch_id)')
        .eq('payout_id', entityId)
        .maybeSingle();
      if (error) throw new Error(`Failed reading payout archive target: ${error.message}`);
      if (!data) return null;
      const worker = firstJoined(data.worker_profiles) as { branch_id?: string | null } | null;
      const activeApprovalId = await this.getPendingApprovalId(entityId, 'PAYOUT_APPROVAL');
      return {
        requestType,
        entityId,
        status: String(data.status),
        branchId: worker?.branch_id ?? null,
        actionType: null,
        relatedApprovalId:
          activeApprovalId ?? (data.approval_id ? String(data.approval_id) : null),
        archivedAt: data.archived_at ? String(data.archived_at) : null,
      };
    }

    const { data, error } = await this.db
      .from('refund_requests')
      .select('refund_id, status, approval_id, archived_at, payments(branch_id)')
      .eq('refund_id', entityId)
      .maybeSingle();
    if (error) throw new Error(`Failed reading refund archive target: ${error.message}`);
    if (!data) return null;
    const payment = firstJoined(data.payments) as { branch_id?: string | null } | null;
    const activeApprovalId = await this.getPendingApprovalId(entityId, 'REFUND_APPROVAL');
    return {
      requestType,
      entityId,
      status: String(data.status),
      branchId: payment?.branch_id ?? null,
      actionType: null,
      relatedApprovalId:
        activeApprovalId ?? (data.approval_id ? String(data.approval_id) : null),
      archivedAt: data.archived_at ? String(data.archived_at) : null,
    };
  }

  async archiveFinanceRequest(input: {
    requestType: FinanceRequestArchiveType;
    entityId: string;
    actorUserId: string;
    archived: boolean;
    expectedStatus: string;
  }): Promise<boolean> {
    const config =
      input.requestType === 'approval'
        ? { table: 'maker_checker_approvals', key: 'approval_id' }
        : input.requestType === 'payout'
          ? { table: 'payout_requests', key: 'payout_id' }
          : { table: 'refund_requests', key: 'refund_id' };

    if (input.archived) {
      const eligibleStatuses =
        input.requestType === 'approval'
          ? ['Pending']
          : input.requestType === 'payout'
            ? ['Requested', 'PendingApproval', 'Approved']
            : ['Requested', 'Approved', 'Processing'];
      if (!eligibleStatuses.includes(input.expectedStatus)) return false;
    }

    let query = this.db
      .from(config.table)
      .update({
        archived_at: input.archived ? new Date().toISOString() : null,
        archived_by: input.archived ? input.actorUserId : null,
      })
      .eq(config.key, input.entityId)
      .eq('status', input.expectedStatus);
    query = input.archived
      ? query.is('archived_at', null)
      : query.not('archived_at', 'is', null);
    const { data, error } = await query.select(config.key).maybeSingle();
    if (error) throw new Error(`Failed updating finance request archive: ${error.message}`);
    return Boolean(data);
  }

  async getRefundAuthorizationTarget(refundId: string) {
    const { data, error } = await this.db
      .from('refund_requests')
      .select('refund_id, payments(branch_id)')
      .eq('refund_id', refundId)
      .maybeSingle();
    if (error) throw new Error(error.message);
    if (!data) return null;
    const payment = firstJoined(data.payments) as { branch_id?: string | null } | null;
    return { branchId: payment?.branch_id ?? null };
  }

  async getPaymentAuthorizationTarget(paymentId: string) {
    const { data, error } = await this.db
      .from('payments')
      .select('payment_id, branch_id')
      .eq('payment_id', paymentId)
      .maybeSingle();
    if (error) throw new Error(error.message);
    if (!data) return null;
    return { branchId: data.branch_id ?? null };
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
      const feePercent = Number(payload?.fee_percent ?? payload?.feePercent ?? 0.15);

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
      executionDetail = await this.processApprovedRefund(input.approvalId, input.checkerNotes);
    }

    return { approval_id: input.approvalId, status: input.decision, executionDetail };
  }

  async reconcileApprovedRefund(refundId: string): Promise<string> {
    const { data: refund, error } = await this.db
      .from('refund_requests')
      .select('refund_id, status, approval_id, archived_at')
      .eq('refund_id', refundId)
      .maybeSingle();
    if (error || !refund) throw new Error(error?.message ?? 'Refund request not found.');
    if (refund.archived_at) {
      throw new Error('Restore the archived refund request before gateway reconciliation.');
    }
    if (refund.status === 'Refunded') return 'Refund is already settled.';
    if ((refund.status !== 'Processing' && refund.status !== 'Requested') || !refund.approval_id) {
      throw new Error('Only a linked, approved refund that needs gateway reconciliation can be retried.');
    }
    const { data: approval } = await this.db
      .from('maker_checker_approvals')
      .select('checker_notes')
      .eq('approval_id', refund.approval_id)
      .maybeSingle();
    return this.processApprovedRefund(refund.approval_id, String(approval?.checker_notes ?? ''));
  }

  private async processApprovedRefund(approvalId: string, checkerNotes: string): Promise<string> {
    const { data, error } = await this.db.rpc('prepare_approved_refund', { p_approval_id: approvalId });
    if (error) throw new Error(error.message);
    const prepared = data as Record<string, unknown> | null;
    if (!prepared?.success) {
      throw new Error(String(prepared?.error ?? 'Approved refund could not be prepared.'));
    }
    if (prepared.already_settled) return 'Refund is already settled.';

    const refundId = String(prepared.refund_id);
    const refundAmount = Number(prepared.refund_amount);
    const refundTransId = String(prepared.refund_trans_id);
    const bankTranId = String(prepared.bank_tran_id);
    let gatewayRefundId = String(prepared.gateway_refund_id ?? '').trim();
    let gatewayPayload: Record<string, unknown> | null = null;

    if (!gatewayRefundId) {
      const initiated = await executeSslCommerzRefund({
        bankTranId,
        refundAmount,
        refundRemarks: checkerNotes || String(prepared.reason ?? 'Approved refund'),
        refeId: refundId,
        refundTransId,
      });
      if (!initiated.success) {
        // A network error is ambiguous: preserve Processing so the same idempotent gateway
        // transaction can be reconciled instead of accidentally initiating a second refund.
        const definitiveFailure =
          initiated.apiConnect === 'INVALID_REQUEST' ||
          initiated.apiConnect === 'NOT_CONFIGURED' ||
          (initiated.apiConnect === 'DONE' &&
            ['failed', 'rejected'].includes(initiated.gatewayStatus));
        if (definitiveFailure) {
          await this.markRefundGatewayFailure(refundId, approvalId, initiated.errorReason);
          throw new Error(initiated.errorReason ?? 'SSLCommerz rejected the refund.');
        }
        return `Gateway response is uncertain; refund remains Processing for safe reconciliation (${refundTransId}).`;
      }
      gatewayPayload = initiated.raw;
      if (initiated.refundRefId) {
        gatewayRefundId = initiated.refundRefId;
        const { error: saveRefError } = await this.db
          .from('refund_requests')
          .update({ gateway_refund_id: gatewayRefundId, status: 'Processing' })
          .eq('refund_id', refundId)
          .eq('status', 'Processing');
        if (saveRefError) throw new Error(saveRefError.message);
      }
    }

    if (!gatewayRefundId) {
      return `Gateway accepted the request without a reference; refund remains Processing (${refundTransId}).`;
    }

    const gatewayStatus = await querySslCommerzRefundStatus(gatewayRefundId);
    gatewayPayload = gatewayStatus.raw ?? gatewayPayload;
    if (!gatewayStatus.success) {
      return `Gateway status could not be confirmed; refund remains Processing (${gatewayRefundId}).`;
    }
    if (['failed', 'rejected'].includes(gatewayStatus.gatewayStatus)) {
      await this.markRefundGatewayFailure(
        refundId,
        approvalId,
        gatewayStatus.errorReason ?? `Gateway status: ${gatewayStatus.gatewayStatus}`
      );
      throw new Error(gatewayStatus.errorReason ?? `SSLCommerz refund ended with status ${gatewayStatus.gatewayStatus}.`);
    }
    if (gatewayStatus.gatewayStatus === 'cancelled') {
      return `SSLCommerz reports this refund as cancelled. No financial settlement was applied; finance review is required (${gatewayRefundId}).`;
    }
    if (gatewayStatus.gatewayStatus !== 'refunded') {
      return `SSLCommerz refund is ${gatewayStatus.gatewayStatus}; financial settlement will wait for gateway status refunded.`;
    }

    const { data: settledData, error: settleError } = await this.db.rpc('settle_approved_refund', {
      p_refund_id: refundId,
      p_gateway_refund_id: gatewayRefundId,
      p_gateway_payload: gatewayPayload ?? {},
    });
    if (settleError) throw new Error(settleError.message);
    const settled = settledData as Record<string, unknown> | null;
    if (!settled?.success) throw new Error(String(settled?.error ?? 'Confirmed refund could not be settled.'));

    if (!settled.already_settled) {
      try {
        const { data: clientUser } = await this.db
          .from('users')
          .select('email, full_name')
          .eq('user_id', String(prepared.client_id))
          .maybeSingle();
        if (clientUser?.email && settled.credit_note_number) {
          await sendRefundCreditNoteEmail({
            to: String(clientUser.email),
            customerName: String(clientUser.full_name || 'SKAVIA Customer'),
            creditNoteNumber: String(settled.credit_note_number),
            refundAmount: Number(settled.actual_refund_amount),
            gatewayRefundId,
          });
        }
      } catch {
        // Database settlement is committed; delivery failure can be retried separately.
      }
    }

    return `SSLCommerz refund settled: BDT ${Number(settled.actual_refund_amount).toFixed(2)}; SKAVIA BDT ${Number(settled.skavia_share_refund).toFixed(2)}, worker BDT ${Number(settled.worker_share_refund).toFixed(2)}, recoverable BDT ${Number(settled.worker_recovery_due ?? 0).toFixed(2)}.`;
  }

  private async markRefundGatewayFailure(refundId: string, approvalId: string, reason: string | null) {
    const { error: refundError } = await this.db
      .from('refund_requests')
      .update({ status: 'Failed' })
      .eq('refund_id', refundId)
      .eq('status', 'Processing');
    if (refundError) throw new Error(refundError.message);
    const { error: approvalError } = await this.db
      .from('maker_checker_approvals')
      .update({ status: 'Failed', checker_notes: `${reason ?? 'Gateway refund failed.'}` })
      .eq('approval_id', approvalId)
      .eq('status', 'Approved');
    if (approvalError) throw new Error(approvalError.message);
  }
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
          amt * Number(entry.commission_percent_snapshot ?? 0.15);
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
              : 0.15,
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

  async runReconciliation(
    actorUserId: string,
    options?: { periodStart?: string; periodEnd?: string; branchFilter?: string[] | null }
  ) {
    const periodEnd = options?.periodEnd ?? new Date().toISOString();
    const periodStart =
      options?.periodStart ?? new Date(new Date(periodEnd).getTime() - 30 * 86400 * 1000).toISOString();

    const [{ data: payments }, { data: invoices }, { data: refunds }, { data: payouts }, { data: earnings }] = await Promise.all([
      this.db
        .from('payments')
        .select('payment_id, branch_id, total_amount, skavia_fee, status, created_at')
        .in('status', ['Completed', 'Refunded'])
        .gte('created_at', periodStart)
        .lte('created_at', periodEnd),
      this.db
        .from('invoices')
        .select('payment_id, worker_amount, skavia_fee, total_amount, issued_at')
        .gte('issued_at', periodStart)
        .lte('issued_at', periodEnd),
      this.db
        .from('refund_requests')
        .select('refund_amount, approved_refund_amount, status, refunded_at, payments(branch_id)')
        .eq('status', 'Refunded')
        .gte('refunded_at', periodStart)
        .lte('refunded_at', periodEnd),
      this.db
        .from('payout_requests')
        .select('amount, status, processed_at, worker_profiles(branch_id)')
        .eq('status', 'Disbursed')
        .gte('processed_at', periodStart)
        .lte('processed_at', periodEnd),
      this.db
        .from('worker_earnings')
        .select('amount, status, created_at, worker_profiles(branch_id)')
        .gte('created_at', periodStart)
        .lte('created_at', periodEnd),
    ]);

    const branchFilter = options?.branchFilter ?? null;
    const scopedPayments = (payments ?? []).filter(
      (p) => !branchFilter || (p.branch_id && branchFilter.includes(p.branch_id))
    );
    const scopedPaymentIds = new Set(scopedPayments.map((p) => p.payment_id));
    const scopedInvoices = (invoices ?? []).filter(
      (i) => !branchFilter || scopedPaymentIds.has(i.payment_id)
    );
    const scopedRefunds = (refunds ?? []).filter((r) => {
      if (!branchFilter) return true;
      const pay = firstJoined(r.payments) as { branch_id?: string | null } | null;
      return Boolean(pay?.branch_id && branchFilter.includes(pay.branch_id));
    });
    const scopedPayouts = (payouts ?? []).filter((p) => {
      if (!branchFilter) return true;
      const wp = firstJoined(p.worker_profiles) as { branch_id?: string | null } | null;
      return Boolean(wp?.branch_id && branchFilter.includes(wp.branch_id));
    });
    const scopedEarnings = (earnings ?? []).filter((e) => {
      if (!branchFilter) return true;
      const wp = firstJoined(e.worker_profiles) as { branch_id?: string | null } | null;
      return Boolean(wp?.branch_id && branchFilter.includes(wp.branch_id));
    });

    const grossSettled = scopedPayments.reduce(
      (s, p) => s + Number(p.total_amount ?? 0),
      0
    );
    const totalRefunds = scopedRefunds.reduce(
      (s, r) => s + Number(r.approved_refund_amount ?? r.refund_amount ?? 0),
      0
    );
    const totalPayments = Number(Math.max(0, grossSettled - totalRefunds).toFixed(2));
    const totalSkaviaFee = scopedPayments
      .filter((p) => p.status === 'Completed')
      .reduce((s, p) => s + Number(p.skavia_fee ?? 0), 0);
    const totalPayouts = scopedPayouts.reduce((s, r) => s + Number(r.amount ?? 0), 0);
    const totalWorkerEarnings = scopedEarnings.reduce((s, e) => s + Number(e.amount ?? 0), 0);
    const totalInvoices = scopedInvoices.reduce((s, i) => s + Number(i.total_amount ?? 0), 0);
    const variance = Number(Math.abs(grossSettled - totalInvoices).toFixed(2));
    const status = variance <= 0.01 ? 'Matched' : 'VarianceDetected';

    const { data, error } = await this.db
      .from('reconciliation_runs')
      .insert({
        period_start: periodStart,
        period_end: periodEnd,
        total_payments: totalPayments,
        total_worker_earnings: totalWorkerEarnings,
        total_skavia_fee: totalSkaviaFee,
        total_refunds: totalRefunds,
        total_payouts: totalPayouts,
        variance_amount: variance,
        status,
        run_by: actorUserId,
        notes:
          status === 'Matched'
            ? `Matched across ${scopedPayments.length} settled payments (net collected ৳${totalPayments.toFixed(2)}).`
            : `Variance ৳${variance.toFixed(2)} detected between gross settled payments and invoices in window.`,
      })
      .select('run_id, status, variance_amount')
      .single();

    if (error || !data) throw new Error(error?.message ?? 'Failed recording reconciliation run');
    return { run_id: data.run_id, status: data.status, variance_amount: Number(data.variance_amount) };
  }
}
