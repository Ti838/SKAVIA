export interface FinanceLedgerSnapshot {
  summary: {
    completedPaymentsTotal: number;
    skaviaFeeTotal: number;
    workerEarningsTotal: number;
    pendingApprovalsCount: number;
    pendingPayoutsAmount: number;
    pendingRefundsAmount: number;
  };
  payments: Array<{
    payment_id: string;
    branch_id: string | null;
    client_id: string;
    client_name: string;
    total_amount: number;
    skavia_fee: number;
    commission_percent_snapshot: number;
    status: string;
    paid_at: string | null;
    created_at: string;
    gateway_name: string | null;
    gateway_tx_id: string | null;
    invoice_number: string | null;
  }>;
  approvals: Array<{
    approval_id: string;
    action_type: string;
    entity_type: string;
    entity_id: string;
    branch_id: string | null;
    payload: Record<string, unknown>;
    idempotency_key: string;
    status: string;
    maker_user_id: string;
    checker_user_id: string | null;
    maker_reason: string;
    checker_notes: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    decided_at: string | null;
  }>;
  commissionRules: Array<{
    rule_id: string;
    branch_id: string | null;
    category_id: string | null;
    fee_percent: number;
    is_active: boolean;
    effective_from: string;
    approved_by: string | null;
  }>;
  payoutRequests: Array<{
    payout_id: string;
    worker_profile_id: string;
    worker_name: string;
    amount: number;
    channel: string;
    destination_masked: string;
    status: string;
    approval_id: string | null;
    gateway_payout_ref: string | null;
    branch_id: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    processed_at: string | null;
  }>;
  refundRequests: Array<{
    refund_id: string;
    payment_id: string;
    dispute_id: string | null;
    refund_amount: number;
    approved_refund_amount: number | null;
    refund_trans_id: string | null;
    branch_id: string | null;
    reason: string;
    status: string;
    approval_id: string | null;
    gateway_refund_id: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    refunded_at: string | null;
  }>;
  reconciliationRuns: Array<{
    run_id: string;
    period_start: string;
    period_end: string;
    total_payments: number;
    total_worker_earnings: number;
    total_skavia_fee: number;
    total_refunds: number;
    total_payouts: number;
    variance_amount: number;
    status: string;
    notes: string | null;
    created_at: string;
  }>;
  receipts: Array<{
    receipt_id: string;
    payment_id: string;
    receipt_number: string;
    client_id: string;
    client_name: string;
    amount_bdt: number;
    currency: string;
    payment_method: string;
    gateway_tx_id: string;
    status: string;
    email_delivery_status: string | null;
    paid_at: string;
  }>;
  creditNotes: Array<{
    credit_note_id: string;
    refund_request_id: string;
    payment_id: string;
    credit_note_number: string;
    client_id: string;
    refund_amount: number;
    currency: string;
    gateway_refund_id: string | null;
    reason: string | null;
    issued_at: string;
  }>;
}

export type FinanceRequestArchiveType = 'approval' | 'payout' | 'refund';

export type FinanceRequestArchiveFilter = 'active' | 'archived' | 'all';

export interface FinanceRequestArchiveTarget {
  requestType: FinanceRequestArchiveType;
  entityId: string;
  status: string;
  branchId: string | null;
  actionType: string | null;
  relatedApprovalId: string | null;
  archivedAt: string | null;
}
