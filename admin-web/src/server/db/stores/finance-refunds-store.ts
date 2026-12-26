import { executeSslCommerzRefund, querySslCommerzRefundStatus } from '@/server/payments/sslcommerz-refund';
import { sendRefundCreditNoteEmail } from '@/server/services/email';
import { type StoreDbClient } from './base';

/** Carries out an approved refund at the payment gateway and settles it. */
export class FinanceRefundsStore {
  constructor(private readonly db: StoreDbClient) {}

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

  async processApprovedRefund(approvalId: string, checkerNotes: string): Promise<string> {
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
}
