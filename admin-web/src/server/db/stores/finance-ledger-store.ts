import type {
  FinanceLedgerSnapshot,
  FinanceRequestArchiveFilter,
  FinanceRequestArchiveTarget,
  FinanceRequestArchiveType,
} from '../repository';
import { firstJoined, type StoreDbClient } from './base';
import { DEFAULT_PLATFORM_FEE } from '@/lib/commission';

/** Reads the money records, archives finished requests and checks that the books balance. */
export class FinanceLedgerStore {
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
          commission_percent_snapshot: Number(p.commission_percent_snapshot ?? DEFAULT_PLATFORM_FEE),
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
