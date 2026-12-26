import type {
  BookingListItem,
  BookingQuoteHistoryItem,
  DisputeItem,
  ProjectSummaryItem,
  ServiceTaxonomyItem,
} from '../repository';
import { mustSucceed } from '../must-succeed';
import { sendBookingLifecycleEmail, sendDisputeResolutionEmail } from '@/server/services/email';
import { dispatchBestEffortUserEmail, firstJoined, type StoreDbClient } from './base';

export class SupabaseOperationsDispatchStore {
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
      action: 'assign_worker' | 'reschedule' | 'cancel' | 'complete';
      workerProfileId?: string;
      scheduledAt?: string;
      reason: string;
      actorUserId: string;
    }
  ): Promise<BookingListItem> {
    const now = new Date().toISOString();
    const { data: existingSr, error: existingErr } = await this.db
      .from('service_requests')
      .select('service_request_id, status, payment_status, escrow_status')
      .eq('service_request_id', bookingId)
      .maybeSingle();
    if (existingErr || !existingSr) throw new Error('Booking not found');

    const update: Record<string, unknown> = { updated_at: now };
    if (patch.action === 'assign_worker') {
      if (!patch.workerProfileId) throw new Error('workerProfileId is required');
      update.worker_profile_id = patch.workerProfileId;
      update.status = 'Accepted';
    } else if (patch.action === 'reschedule') {
      if (!patch.scheduledAt) throw new Error('scheduledAt is required');
      update.scheduled_at = patch.scheduledAt;
    } else if (patch.action === 'cancel') {
      if (existingSr.status === 'Completed') {
        throw new Error('Completed bookings cannot be cancelled; open a dispute or refund instead.');
      }
      update.status = 'Cancelled';
      update.cancellation_reason = patch.reason;
      update.cancelled_by = patch.actorUserId;
    } else if (patch.action === 'complete') {
      update.status = 'Completed';
      update.completed_at = now;
      if (existingSr.payment_status === 'EscrowHeld') {
        update.escrow_status = 'Released';
        update.payment_status = 'Released';
      } else if (existingSr.payment_status === 'CashPending') {
        update.payment_status = 'Paid';
      }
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

  async listProjects(
    branchFilter: string[] | null,
    projectId?: string
  ): Promise<ProjectSummaryItem[]> {
    let q = this.db
      .from('projects')
      .select(
        'project_id, client_id, branch_id, title, description, status, deadline, total_budget, created_at, users(full_name), branches(name), teams(team_id, name, status, team_members(team_member_id, worker_profile_id, role_in_team, is_team_leader, allocation_type, allocation_value, worker_profiles(users(full_name)))), tasks(task_id, title, status, priority, deadline)'
      )
      .order('created_at', { ascending: false })
      .limit(100);

    if (branchFilter) q = q.in('branch_id', branchFilter);
    if (projectId) q = q.eq('project_id', projectId);
    const { data, error } = await q;
    if (error) throw new Error(`Failed reading projects: ${error.message}`);

    return (data ?? []).map((p) => {
      const u = firstJoined(p.users);
      const b = firstJoined(p.branches);
      return {
        project_id: p.project_id,
        client_id: p.client_id,
        client_name: u?.full_name ?? 'Enterprise Client',
        branch_id: p.branch_id ?? null,
        branch_name: b?.name ?? null,
        title: p.title,
        description: p.description ?? null,
        status: p.status,
        deadline: p.deadline ?? null,
        total_budget: Number(p.total_budget ?? 0),
        teams: ((p.teams ?? []) as Array<Record<string, unknown>>).map((t) => ({
          team_id: String(t.team_id),
          name: String(t.name),
          status: String(t.status),
          members: ((t.team_members as Array<Record<string, unknown>>) ?? []).map((m) => {
            const wp = Array.isArray(m.worker_profiles) ? m.worker_profiles[0] : m.worker_profiles;
            const wu =
              wp && Array.isArray((wp as Record<string, unknown>).users)
                ? ((wp as Record<string, unknown>).users as Array<{ full_name?: string }>)[0]
                : (wp as { users?: { full_name?: string } } | null)?.users;
            return {
              team_member_id: String(m.team_member_id),
              worker_profile_id: String(m.worker_profile_id),
              worker_name: wu?.full_name ?? 'Specialist',
              role_in_team: String(m.role_in_team),
              is_team_leader: Boolean(m.is_team_leader),
              allocation_type:
                m.allocation_type === 'FIXED_AMOUNT' ? 'FIXED_AMOUNT' : 'PERCENTAGE',
              allocation_value: Number(m.allocation_value ?? 0),
            };
          }),
        })),
        tasks: ((p.tasks ?? []) as Array<Record<string, unknown>>).map((tk) => ({
          task_id: String(tk.task_id),
          title: String(tk.title),
          status: String(tk.status),
          priority: String(tk.priority),
          deadline: tk.deadline ? String(tk.deadline) : null,
        })),
      };
    });
  }

  async assembleProjectTeam(input: {
    projectId: string;
    teamName: string;
    actorUserId?: string;
    expectedPoolBdt?: number;
    members: Array<{
      workerProfileId: string;
      roleInTeam: string;
      isTeamLeader: boolean;
      allocationType?: 'PERCENTAGE' | 'FIXED_AMOUNT';
      allocationValue?: number;
    }>;
    initialTasks: Array<{
      title: string;
      description?: string;
      priority: 'Low' | 'Medium' | 'High';
      deadline?: string;
      assignedWorkerProfileId?: string;
    }>;
  }): Promise<ProjectSummaryItem> {
    const { data: team, error: teamErr } = await this.db
      .from('teams')
      .insert({ project_id: input.projectId, name: input.teamName, status: 'Active' })
      .select('team_id')
      .single();
    if (teamErr || !team) throw new Error(`Failed creating team: ${teamErr?.message ?? 'unknown'}`);

    const memberRows = input.members.map((m) => ({
      team_id: team.team_id,
      worker_profile_id: m.workerProfileId,
      role_in_team: m.roleInTeam,
      is_team_leader: m.isTeamLeader,
      allocation_type: m.allocationType ?? 'PERCENTAGE',
      allocation_value: Number(m.allocationValue ?? 0),
    }));

    const { data: insertedMembers, error: memErr } = await this.db
      .from('team_members')
      .insert(memberRows)
      .select('team_member_id, worker_profile_id');
    if (memErr) throw new Error(`Failed adding team members: ${memErr.message}`);

    const memberMap = new Map<string, string>();
    for (const row of insertedMembers ?? []) {
      memberMap.set(row.worker_profile_id, row.team_member_id);
    }

    if (input.actorUserId && insertedMembers && insertedMembers.length > 0) {
      const rpcAllocations = input.members.map((m) => ({
        worker_profile_id: m.workerProfileId,
        allocation_type: m.allocationType ?? 'PERCENTAGE',
        allocation_value: Number(m.allocationValue ?? 0),
      }));
      const { error: allocErr } = await this.db.rpc('set_team_member_allocations', {
        p_team_id: team.team_id,
        p_allocations: rpcAllocations,
        p_actor_user_id: input.actorUserId,
        p_expected_pool_bdt: input.expectedPoolBdt ?? null,
      });
      if (allocErr) {
        throw new Error(`Failed verifying worker pool allocations: ${allocErr.message}`);
      }
    }

    if (input.initialTasks.length > 0) {
      const taskRows = input.initialTasks.map((t) => ({
        project_id: input.projectId,
        assigned_team_member_id: t.assignedWorkerProfileId
          ? memberMap.get(t.assignedWorkerProfileId) ?? null
          : null,
        title: t.title,
        description: t.description ?? null,
        priority: t.priority,
        deadline: t.deadline ?? null,
        status: 'Assigned',
      }));
      const { error: taskErr } = await this.db.from('tasks').insert(taskRows);
      if (taskErr) throw new Error(`Failed inserting project tasks: ${taskErr.message}`);
    }

    await mustSucceed(this.db
      .from('projects')
      .update({ status: 'Team Formed', updated_at: new Date().toISOString() })
      .eq('project_id', input.projectId), 'The team was saved, but the project status was not updated');

    const projects = await this.listProjects(null, input.projectId);
    const updated = projects[0];
    if (!updated) throw new Error('Project not found after team assembly');
    return updated;
  }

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

  async getServiceTaxonomy(): Promise<ServiceTaxonomyItem> {
    const [cats, svcs, sks] = await Promise.all([
      this.db
        .from('categories')
        .select('category_id, branch_id, name, slug, icon_name, is_active, branches(name)')
        .order('name'),
      this.db
        .from('services')
        .select('service_id, category_id, name, description, base_price, is_published, is_price_public')
        .order('name'),
      this.db.from('skills').select('skill_id, category_id, service_id, name').order('name'),
    ]);

    return {
      categories: (cats.data ?? []).map((c) => {
        const b = firstJoined(c.branches);
        return {
          category_id: c.category_id,
          branch_id: c.branch_id ?? null,
          branch_name: b?.name ?? null,
          name: c.name,
          slug: c.slug,
          icon_name: c.icon_name,
          is_active: Boolean(c.is_active),
        };
      }),
      services: (svcs.data ?? []).map((s) => ({
        service_id: s.service_id,
        category_id: s.category_id,
        name: s.name,
        description: s.description ?? null,
        base_price: Number(s.base_price ?? 0),
        is_published: Boolean(s.is_published),
        is_price_public: Boolean(s.is_price_public),
      })),
      skills: (sks.data ?? []).map((k) => ({
        skill_id: k.skill_id,
        category_id: k.category_id ?? null,
        service_id: k.service_id ?? null,
        name: k.name,
      })),
    };
  }

  async mutateServiceTaxonomy(input: Record<string, unknown>): Promise<void> {
    const type = input.type as string;
    const action = input.action as string;

    if (type === 'category') {
      if (action === 'create') {
        const { error } = await this.db.from('categories').insert({
          branch_id: input.branchId ?? null,
          name: input.name,
          slug: input.slug,
          icon_name: input.iconName ?? 'build',
          description: input.description ?? null,
          is_active: true,
        });
        if (error) throw new Error(error.message);
      } else if (action === 'toggle' && input.id) {
        const { error } = await this.db
          .from('categories')
          .update({ is_active: Boolean(input.isActive) })
          .eq('category_id', input.id);
        if (error) throw new Error(error.message);
      } else if (action === 'update' && input.id) {
        const { error } = await this.db
          .from('categories')
          .update({
            name: input.name,
            description: input.description,
            branch_id: input.branchId,
          })
          .eq('category_id', input.id);
        if (error) throw new Error(error.message);
      }
    } else if (type === 'service') {
      if (action === 'create') {
        const { error } = await this.db.from('services').insert({
          category_id: input.categoryId,
          name: input.name,
          description: input.description ?? null,
          base_price: input.basePrice ?? 0,
          is_published: Boolean(input.isPublished),
          is_price_public: Boolean(input.isPricePublic),
        });
        if (error) throw new Error(error.message);
      } else if (action === 'update' && input.id) {
        const changes: Record<string, unknown> = {
          name: input.name,
          description: input.description,
        };
        if (input.basePrice !== undefined) changes.base_price = input.basePrice;
        if (input.isPricePublic !== undefined) changes.is_price_public = input.isPricePublic;
        const { error } = await this.db
          .from('services')
          .update(changes)
          .eq('service_id', input.id);
        if (error) throw new Error(error.message);
      } else if (action === 'toggle' && input.id) {
        const { error } = await this.db
          .from('services')
          .update({ is_published: Boolean(input.isPublished) })
          .eq('service_id', input.id);
        if (error) throw new Error(error.message);
      }
    } else if (type === 'skill' && action === 'create') {
      const { error } = await this.db.from('skills').insert({
        category_id: input.categoryId ?? null,
        name: input.name,
        description: input.description ?? null,
      });
      if (error) throw new Error(error.message);
    }
  }
}

