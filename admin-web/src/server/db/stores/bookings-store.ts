import type { BookingListItem, BookingQuoteHistoryItem } from '../repository';
import { mustSucceed } from '../must-succeed';
import { AuthorizationError } from '@/server/auth/rbac';
import { isClosedBooking } from '@/lib/booking-status';
import { sendBookingLifecycleEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, firstJoined, type StoreDbClient } from './base';

/** Bookings as the admin portal lists and changes them. */
export class BookingsStore {
  constructor(private readonly db: StoreDbClient) {}

  async listBookings(filters: {
    branchFilter: string[] | null;
    status?: string;
    bookingId?: string;
  }): Promise<BookingListItem[]> {
    let q = this.db
      .from('service_requests')
      .select(
        'service_request_id, requirement_id, branch_id, client_id, worker_profile_id, status, scheduled_at, agreed_price, service_notes, cancellation_reason, created_at, branches(name), users!service_requests_client_id_fkey(full_name), worker_profiles(branch_id, users(full_name))'
      )
      .order('created_at', { ascending: false })
      .limit(200);

    if (filters.status) {
      if (filters.status === 'Cancelled' || filters.status === 'Canceled') {
        q = q.in('status', ['Cancelled', 'Canceled']);
      } else {
        q = q.eq('status', filters.status);
      }
    }
    if (filters.bookingId) q = q.eq('service_request_id', filters.bookingId);
    if (filters.branchFilter && filters.branchFilter.length > 0 && !filters.bookingId) {
      q = q.in('branch_id', filters.branchFilter);
    }

    const { data, error } = await q;
    if (error) throw new Error(`Failed reading bookings: ${error.message}`);

    const out: BookingListItem[] = [];
    for (const r of data ?? []) {
      const wp = firstJoined(r.worker_profiles);
      const effectiveBranchId = r.branch_id ?? wp?.branch_id ?? null;
      if (filters.branchFilter && (!effectiveBranchId || !filters.branchFilter.includes(effectiveBranchId))) {
        continue;
      }
      const b = firstJoined(r.branches);
      const rawRow = r as Record<string, unknown>;
      const joinedClient = rawRow['users!service_requests_client_id_fkey'] ?? rawRow.users;
      const c = Array.isArray(joinedClient) ? joinedClient[0] : joinedClient;
      const wu = firstJoined(wp?.users);

      out.push({
        service_request_id: r.service_request_id,
        requirement_id: r.requirement_id ?? null,
        branch_id: effectiveBranchId,
        branch_name: b?.name ?? null,
        client_id: r.client_id,
        client_name: (c as { full_name?: string } | null)?.full_name ?? 'Client',
        worker_profile_id: r.worker_profile_id,
        worker_name: wu?.full_name ?? 'Assigned Specialist',
        status: r.status,
        scheduled_at: r.scheduled_at ?? null,
        agreed_price: Number(r.agreed_price ?? 0),
        estimated_price:
          rawRow.estimated_price != null ? Number(rawRow.estimated_price) : null,
        negotiation_status:
          typeof rawRow.negotiation_status === 'string'
            ? rawRow.negotiation_status
            : null,
        agreed_price_accepted_at:
          typeof rawRow.agreed_price_accepted_at === 'string'
            ? rawRow.agreed_price_accepted_at
            : null,
        accepted_quote_id:
          typeof rawRow.accepted_quote_id === 'string'
            ? rawRow.accepted_quote_id
            : null,
        quotes: [],
        service_notes: r.service_notes ?? null,
        cancellation_reason: r.cancellation_reason ?? null,
        created_at: r.created_at,
      });
    }
    if (out.length > 0) {
      const bookingIds = out.map((item) => item.service_request_id);
      const quotesByBooking = new Map<string, BookingQuoteHistoryItem[]>();
      try {
        const [{ data: srExtras }, { data: quoteRows }] = await Promise.all([
          this.db
            .from('service_requests')
            .select('service_request_id, estimated_price, negotiation_status, agreed_price_accepted_at, accepted_quote_id')
            .in('service_request_id', bookingIds),
          this.db
            .from('booking_quotes')
            .select('quote_id, service_request_id, proposer_role, amount_bdt, status, breakdown, terms, created_at')
            .in('service_request_id', bookingIds)
            .order('created_at', { ascending: true }),
        ]);
        const extraMap = new Map<string, Record<string, unknown>>();
        for (const ex of srExtras ?? []) {
          const rec = ex as Record<string, unknown>;
          if (typeof rec.service_request_id === 'string') {
            extraMap.set(rec.service_request_id, rec);
          }
        }
        for (const qRow of quoteRows ?? []) {
          const rec = qRow as Record<string, unknown>;
          const srId = typeof rec.service_request_id === 'string' ? rec.service_request_id : '';
          if (!srId) continue;
          const arr = quotesByBooking.get(srId) ?? [];
          arr.push({
            quote_id: String(rec.quote_id ?? ''),
            proposer_role: String(rec.proposer_role ?? 'Worker'),
            amount_bdt: Number(rec.amount_bdt ?? 0),
            status: String(rec.status ?? 'Pending'),
            breakdown: typeof rec.breakdown === 'string' ? rec.breakdown : null,
            terms: typeof rec.terms === 'string' ? rec.terms : null,
            created_at: String(rec.created_at ?? ''),
          });
          quotesByBooking.set(srId, arr);
        }
        for (const item of out) {
          const ex = extraMap.get(item.service_request_id);
          if (ex) {
            item.estimated_price = ex.estimated_price != null ? Number(ex.estimated_price) : null;
            item.negotiation_status = typeof ex.negotiation_status === 'string' ? ex.negotiation_status : null;
            item.agreed_price_accepted_at = typeof ex.agreed_price_accepted_at === 'string' ? ex.agreed_price_accepted_at : null;
            item.accepted_quote_id = typeof ex.accepted_quote_id === 'string' ? ex.accepted_quote_id : null;
          }
          item.quotes = quotesByBooking.get(item.service_request_id) ?? [];
        }
      } catch {
        // booking_quotes / negotiation columns may not exist prior to migration deployment
      }
    }
    return out;
  }

  async updateBooking(
    bookingId: string,
    patch: {
      action: 'assign_worker' | 'reschedule' | 'cancel';
      workerProfileId?: string;
      scheduledAt?: string;
      reason: string;
      actorUserId: string;
    }
  ): Promise<BookingListItem> {
    const now = new Date().toISOString();
    const { data: existingSr, error: existingErr } = await this.db
      .from('service_requests')
      .select('service_request_id, status, payment_status, escrow_status, worker_profile_id')
      .eq('service_request_id', bookingId)
      .maybeSingle();
    if (existingErr || !existingSr) throw new Error('Booking not found');

    if (patch.action !== 'cancel' && isClosedBooking(existingSr.status)) {
      throw new AuthorizationError('BOOKING_CLOSED', `A ${existingSr.status} booking cannot be changed.`, 409);
    }

    const update: Record<string, unknown> = { updated_at: now };
    if (patch.action === 'assign_worker') {
      if (!patch.workerProfileId) throw new Error('workerProfileId is required');
      update.worker_profile_id = patch.workerProfileId;
      // A new specialist never skips the price or payment step.
      if (existingSr.status === 'In Progress') update.status = 'Accepted';
    } else if (patch.action === 'reschedule') {
      if (!patch.scheduledAt) throw new Error('scheduledAt is required');
      update.scheduled_at = patch.scheduledAt;
    } else if (patch.action === 'cancel') {
      if (existingSr.status === 'Completed') {
        throw new AuthorizationError('BOOKING_CLOSED', 'Completed bookings cannot be cancelled; open a dispute or refund instead.', 409);
      }
      update.status = 'Cancelled';
      update.cancellation_reason = patch.reason;
      update.cancelled_by = patch.actorUserId;
    }

    const { error } = await this.db
      .from('service_requests')
      .update(update)
      .eq('service_request_id', bookingId);
    if (error) throw new Error(error.message);

    if (patch.action === 'cancel' && existingSr.payment_status === 'EscrowHeld') {
      const { data: paidRow } = await this.db
        .from('payments')
        .select('payment_id, total_amount')
        .eq('service_request_id', bookingId)
        .eq('status', 'Completed')
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      if (paidRow && Number(paidRow.total_amount ?? 0) > 0) {
        const { data: existingRefund } = await this.db
          .from('refund_requests')
          .select('refund_id')
          .eq('idempotency_key', `cancel-sr-${bookingId}`)
          .maybeSingle();
        if (!existingRefund) {
          await mustSucceed(this.db.from('refund_requests').insert({
            payment_id: paidRow.payment_id,
            refund_amount: Number(paidRow.total_amount),
            reason: patch.reason || 'Booking cancelled by platform administrator',
            status: 'Requested',
            idempotency_key: `cancel-sr-${bookingId}`,
            requested_by: patch.actorUserId,
          }), 'The booking was cancelled, but the refund request was not created');
        }
      }
    }

    const list = await this.listBookings({ branchFilter: null, bookingId });
    const found = list[0];
    if (!found) throw new Error('Booking not found');

    const notifyTargets: Array<string | null | undefined> = [found.client_id];
    if (found.worker_profile_id) {
      const { data: wpRow } = await this.db
        .from('worker_profiles')
        .select('user_id')
        .eq('worker_profile_id', found.worker_profile_id)
        .maybeSingle();
      if (wpRow?.user_id && wpRow.user_id !== found.client_id) {
        notifyTargets.push(wpRow.user_id);
      }
    }
    // The specialist who loses a reassigned booking is told as well.
    const appTargets = [...notifyTargets];
    if (patch.action === 'assign_worker' && existingSr.worker_profile_id) {
      const { data: previous } = await this.db
        .from('worker_profiles')
        .select('user_id')
        .eq('worker_profile_id', existingSr.worker_profile_id)
        .maybeSingle();
      if (previous?.user_id && !appTargets.includes(previous.user_id)) appTargets.push(previous.user_id);
    }
    const [title, body] = {
      cancel: ['Booking Cancelled', `SKAVIA cancelled this booking: ${patch.reason}`],
      reschedule: ['Booking Time Changed', 'SKAVIA changed the time of this booking. Open it to see the new time.'],
      assign_worker: ['Specialist Changed', 'SKAVIA changed the specialist on this booking.'],
    }[patch.action];
    // The change is already saved, so a failed notice must not fail the action.
    const { error: noticeErr } = await this.db.from('notifications').insert(
      appTargets
        .filter((uid): uid is string => Boolean(uid))
        .map((uid) => ({
          user_id: uid,
          title,
          body,
          type: 'booking_update',
          reference_id: bookingId,
        }))
    );
    if (noticeErr) console.warn('[bookings] in-app notice failed:', noticeErr.message);

    await Promise.all(
      notifyTargets.map((uid) =>
        dispatchBestEffortUserEmail(this.db, uid, ({ email, fullName }) =>
          sendBookingLifecycleEmail({
            to: email,
            recipientName: fullName,
            bookingId,
            action: patch.action,
            status: found.status,
            branchName: found.branch_name,
            workerName: found.worker_name,
            scheduledAt: found.scheduled_at,
            reason: patch.reason,
          })
        )
      )
    );

    return found;
  }
}
