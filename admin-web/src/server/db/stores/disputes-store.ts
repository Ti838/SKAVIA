import type { DisputeItem } from '../repository';
import { mustSucceed } from '../must-succeed';
import { sendDisputeResolutionEmail } from '@/server/services/email';
import { AuthorizationError } from '@/server/auth/rbac';
import { dispatchBestEffortUserEmail, firstJoined, type StoreDbClient } from './base';

/** Disputes and their decisions, including a refund request when one is recommended. */
export class DisputesStore {
  constructor(private readonly db: StoreDbClient) {}

  async listDisputes(filters: {
    branchFilter: string[] | null;
    status?: string;
    disputeId?: string;
  }): Promise<DisputeItem[]> {
    // Ensure Flutter-submitted complaints without a dispute row yet are surfaced for mediation
    if (!filters.disputeId) {
      const { data: unlinkedComplaints } = await this.db
        .from('complaints')
        .select('complaint_id')
        .in('status', ['Open', 'Under Review', 'Pending'])
        .order('created_at', { ascending: false })
        .limit(50);

      if (unlinkedComplaints && unlinkedComplaints.length > 0) {
        const ids = unlinkedComplaints.map((c) => String(c.complaint_id));
        const { data: existingDisputes } = await this.db
          .from('disputes')
          .select('complaint_id')
          .in('complaint_id', ids);
        const existingSet = new Set((existingDisputes ?? []).map((d) => String(d.complaint_id)));
        const missingRows = ids
          .filter((id) => !existingSet.has(id))
          .map((complaint_id) => ({ complaint_id, status: 'Investigating' }));
        if (missingRows.length > 0) {
          await this.db
            .from('disputes')
            .upsert(missingRows, { onConflict: 'complaint_id', ignoreDuplicates: true });
        }
      }
    }

    let q = this.db
      .from('disputes')
      .select(
        'dispute_id, complaint_id, assigned_admin_id, status, resolution, resolved_at, created_at, complaints(branch_id, filed_by, service_request_id, category, description, branches(name), users!complaints_filed_by_fkey(full_name)), dispute_notes(note_id, author_id, note_type, content, created_at)'
      )
      .order('created_at', { ascending: false })
      .limit(100);

    if (filters.status) q = q.eq('status', filters.status);
    if (filters.disputeId) q = q.eq('dispute_id', filters.disputeId);

    const { data, error } = await q;
    if (error) throw new Error(`Failed listing disputes: ${error.message}`);

    const out: DisputeItem[] = [];
    for (const d of data ?? []) {
      const c = firstJoined(d.complaints);
      const bId = c?.branch_id ?? null;
      if (filters.branchFilter && (!bId || !filters.branchFilter.includes(bId))) continue;
      const br = firstJoined(c?.branches);
      const rawComplaint = (c ?? {}) as Record<string, unknown>;
      const joinedFiler = rawComplaint['users!complaints_filed_by_fkey'] ?? rawComplaint.users;
      const u = Array.isArray(joinedFiler) ? joinedFiler[0] : joinedFiler;

      out.push({
        dispute_id: d.dispute_id,
        complaint_id: d.complaint_id,
        branch_id: bId,
        branch_name: br?.name ?? null,
        filed_by: c?.filed_by ?? '',
        filed_by_name: (u as { full_name?: string } | null)?.full_name ?? 'User',
        service_request_id: c?.service_request_id ?? null,
        category: c?.category ?? 'General',
        complaint_description: c?.description ?? '',
        assigned_admin_id: d.assigned_admin_id ?? null,
        status: d.status,
        resolution: d.resolution ?? null,
        resolved_at: d.resolved_at ?? null,
        created_at: d.created_at,
        notes: ((d.dispute_notes ?? []) as Array<Record<string, unknown>>).map((n) => ({
          note_id: String(n.note_id),
          author_id: String(n.author_id),
          note_type: String(n.note_type),
          content: String(n.content),
          created_at: String(n.created_at),
        })),
      });
    }
    return out;
  }

  async resolveDispute(input: {
    disputeId: string;
    adminUserId: string;
    status: 'Resolved' | 'Dismissed';
    resolution: string;
    noteType: 'Internal' | 'Decision' | 'RefundRecommendation';
    recommendedRefundAmount?: number;
  }): Promise<DisputeItem> {
    const { data: disputeRow, error: fetchErr } = await this.db
      .from('disputes')
      .select('dispute_id, complaint_id, complaints(complaint_id, service_request_id, branch_id, filed_by)')
      .eq('dispute_id', input.disputeId)
      .single();
    if (fetchErr || !disputeRow) throw new Error(fetchErr?.message ?? 'Dispute not found');

    // A refund goes back through a recorded online payment. Cash has none, so say
    // so before the dispute is closed instead of closing it with no refund.
    if (input.noteType === 'RefundRecommendation' && input.recommendedRefundAmount) {
      const srId = (firstJoined(disputeRow.complaints) as { service_request_id?: string | null } | null)
        ?.service_request_id;
      const { data: online } = srId
        ? await this.db
            .from('payments')
            .select('payment_id')
            .eq('service_request_id', srId)
            .in('status', ['Completed', 'EscrowHeld'])
            .or('gateway_name.is.null,gateway_name.neq."Cash on Completion"')
            .limit(1)
            .maybeSingle()
        : { data: null };
      if (!online) {
        throw new AuthorizationError(
          'NO_ONLINE_PAYMENT',
          'This booking has no online payment, so no refund can be created (cash bookings are settled directly). Choose a Decision note instead.',
          409
        );
      }
    }

    const now = new Date().toISOString();
    const { error } = await this.db
      .from('disputes')
      .update({
        status: input.status,
        resolution: input.resolution,
        assigned_admin_id: input.adminUserId,
        resolved_at: now,
      })
      .eq('dispute_id', input.disputeId);
    if (error) throw new Error(error.message);

    // Synchronize parent complaint status
    if (disputeRow.complaint_id) {
      await mustSucceed(this.db
        .from('complaints')
        .update({ status: input.status })
        .eq('complaint_id', disputeRow.complaint_id), 'The dispute was decided, but the complaint was not updated');
    }

    await mustSucceed(this.db.from('dispute_notes').insert({
      dispute_id: input.disputeId,
      author_id: input.adminUserId,
      note_type: input.noteType,
      content: input.resolution,
    }), 'The dispute was decided, but the note was not saved');

    if (
      input.noteType === 'RefundRecommendation' &&
      input.recommendedRefundAmount &&
      input.recommendedRefundAmount > 0
    ) {
      const complaint = firstJoined(disputeRow.complaints) as {
        service_request_id?: string | null;
        branch_id?: string | null;
      } | null;
      const srId = complaint?.service_request_id ?? null;
      if (srId) {
        const { data: paymentRow } = await this.db
          .from('payments')
          .select('payment_id, total_amount, branch_id')
          .eq('service_request_id', srId)
          .in('status', ['Completed', 'EscrowHeld'])
          .or('gateway_name.is.null,gateway_name.neq."Cash on Completion"')
          .order('created_at', { ascending: false })
          .limit(1)
          .maybeSingle();

        if (paymentRow) {
          const refundAmt = Math.min(input.recommendedRefundAmount, Number(paymentRow.total_amount ?? 0));
          if (refundAmt > 0) {
            const { data: refundRow, error: refundErr } = await this.db
              .from('refund_requests')
              .insert({
                payment_id: paymentRow.payment_id,
                dispute_id: input.disputeId,
                refund_amount: refundAmt,
                reason: input.resolution,
                status: 'Requested',
                idempotency_key: `dispute-refund-${input.disputeId}`,
                requested_by: input.adminUserId,
              })
              .select('refund_id')
              .single();

            if (refundErr) throw new Error(`The dispute was decided, but the refund request was not created: ${refundErr.message}`);

            if (refundRow) {
              const { data: appRow, error: approvalErr } = await this.db
                .from('maker_checker_approvals')
                .insert({
                  action_type: 'REFUND_APPROVAL',
                  entity_type: 'refund_request',
                  entity_id: refundRow.refund_id,
                  branch_id: paymentRow.branch_id ?? complaint?.branch_id ?? null,
                  payload: {
                    amount: refundAmt,
                    payment_id: paymentRow.payment_id,
                    dispute_id: input.disputeId,
                  },
                  idempotency_key: `mc-dispute-refund-${input.disputeId}`,
                  status: 'Pending',
                  maker_user_id: input.adminUserId,
                  maker_reason: `Dispute ${input.disputeId}: ${input.resolution}`,
                })
                .select('approval_id')
                .single();

              if (approvalErr) throw new Error(`The refund request was created, but not sent for approval: ${approvalErr.message}`);

              if (appRow) {
                await mustSucceed(this.db
                  .from('refund_requests')
                  .update({ approval_id: appRow.approval_id })
                  .eq('refund_id', refundRow.refund_id), 'The refund was not linked to its approval');
              }
            }
          }
        }
      }
    }

    const list = await this.listDisputes({ branchFilter: null, disputeId: input.disputeId });
    const found = list[0];
    if (!found) throw new Error('Dispute not found after update');

    const complaintMeta = firstJoined(disputeRow.complaints) as { filed_by?: string | null } | undefined;
    await dispatchBestEffortUserEmail(this.db, complaintMeta?.filed_by, ({ email, fullName }) =>
      sendDisputeResolutionEmail({
        to: email,
        recipientName: fullName,
        disputeId: input.disputeId,
        status: input.status,
        resolution: input.resolution,
        recommendedRefundAmount: input.recommendedRefundAmount,
      })
    );

    return found;
  }
}
