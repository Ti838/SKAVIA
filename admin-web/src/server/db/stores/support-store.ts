import { sendSupportTicketNotificationEmail } from '@/server/services/email';
import type { ContactInquiryItem, SupportTicketItem } from '../repository';
import { firstJoined, type StoreDbClient } from './base';

export class SupabaseSupportStore {
  constructor(private readonly db: StoreDbClient) {}

  async listSupportTickets(filters: {
    branchFilter: string[] | null;
    status?: string;
    priority?: string;
    requesterRole?: string;
    search?: string;
    archivedOnly?: boolean;
  }): Promise<SupportTicketItem[]> {
    let q = this.db
      .from('support_tickets')
      .select(
        'ticket_id, ticket_number, requester_id, requester_role, category, priority, subject, description, attachment_urls, status, assigned_to, branch_id, service_request_id, project_id, escalated_to_admin, first_response_at, resolved_at, closed_at, reopened_count, archived_at, archived_by, created_at, updated_at, requester:users!support_tickets_requester_id_fkey(full_name, email), assignee:users!support_tickets_assigned_to_fkey(full_name), ticket_messages(message_id, ticket_id, sender_id, sender_role, is_internal_note, body, attachment_urls, created_at)'
      )
      .order('created_at', { ascending: false })
      .limit(200);

    q = filters.archivedOnly
      ? q.not('archived_at', 'is', null)
      : q.is('archived_at', null);
    if (filters.branchFilter && filters.branchFilter.length > 0) {
      q = q.in('branch_id', filters.branchFilter);
    }
    if (filters.status) q = q.eq('status', filters.status);
    if (filters.priority) q = q.eq('priority', filters.priority);
    if (filters.requesterRole) q = q.eq('requester_role', filters.requesterRole);

    const { data, error } = await q;
    if (error) throw new Error(`Failed reading support tickets: ${error.message}`);

    const needle = filters.search?.trim().toLowerCase();
    const items: SupportTicketItem[] = [];
    for (const row of data ?? []) {
      const reqUser = firstJoined(row.requester) as { full_name?: string; email?: string | null } | null;
      const assUser = firstJoined(row.assignee) as { full_name?: string } | null;
      if (needle) {
        const hay = `${row.ticket_number} ${row.subject} ${row.category} ${reqUser?.full_name ?? ''} ${reqUser?.email ?? ''}`.toLowerCase();
        if (!hay.includes(needle)) continue;
      }
      const msgs = Array.isArray(row.ticket_messages)
        ? (row.ticket_messages as Array<Record<string, unknown>>).map((m) => ({
            message_id: String(m.message_id),
            sender_id: String(m.sender_id),
            sender_role: String(m.sender_role),
            is_internal_note: Boolean(m.is_internal_note),
            body: String(m.body ?? ''),
            attachment_urls: Array.isArray(m.attachment_urls)
              ? (m.attachment_urls as string[])
              : [],
            created_at: String(m.created_at),
          }))
        : [];
      msgs.sort((a, b) => a.created_at.localeCompare(b.created_at));

      items.push({
        ticket_id: String(row.ticket_id),
        ticket_number: String(row.ticket_number),
        requester_id: String(row.requester_id),
        requester_name: reqUser?.full_name ?? 'SKAVIA User',
        requester_email: reqUser?.email ?? null,
        requester_role: String(row.requester_role),
        category: String(row.category),
        priority: String(row.priority),
        subject: String(row.subject),
        description: String(row.description),
        attachment_urls: Array.isArray(row.attachment_urls)
          ? (row.attachment_urls as string[])
          : [],
        status: String(row.status),
        assigned_to: row.assigned_to ? String(row.assigned_to) : null,
        assigned_to_name: assUser?.full_name ?? null,
        branch_id: row.branch_id ? String(row.branch_id) : null,
        service_request_id: row.service_request_id ? String(row.service_request_id) : null,
        project_id: row.project_id ? String(row.project_id) : null,
        escalated_to_admin: Boolean(row.escalated_to_admin),
        first_response_at: row.first_response_at ? String(row.first_response_at) : null,
        resolved_at: row.resolved_at ? String(row.resolved_at) : null,
        closed_at: row.closed_at ? String(row.closed_at) : null,
        reopened_count: Number(row.reopened_count ?? 0),
        archived_at: row.archived_at ? String(row.archived_at) : null,
        archived_by: row.archived_by ? String(row.archived_by) : null,
        created_at: String(row.created_at),
        updated_at: String(row.updated_at),
        messages: msgs,
      });
    }
    return items;
  }

  async mutateSupportTicket(input: {
    ticketId: string;
    actorUserId: string;
    status?: 'OPEN' | 'ASSIGNED' | 'IN_PROGRESS' | 'WAITING_FOR_USER' | 'RESOLVED' | 'CLOSED';
    priority?: 'Low' | 'Medium' | 'High' | 'Urgent';
    assignedTo?: string | null;
    escalate?: boolean;
    replyBody?: string;
    isInternalNote?: boolean;
    archive?: boolean;
  }): Promise<SupportTicketItem> {
    const { data: existing, error: readErr } = await this.db
      .from('support_tickets')
      .select(
        'ticket_id, ticket_number, requester_id, status, assigned_to, first_response_at, reopened_count, archived_at, users!support_tickets_requester_id_fkey(email, full_name)'
      )
      .eq('ticket_id', input.ticketId)
      .maybeSingle();

    if (readErr || !existing) {
      throw new Error('Support ticket not found.');
    }

    const now = new Date().toISOString();
    const update: Record<string, unknown> = { updated_at: now };

    if (input.archive !== undefined) {
      if (input.archive && (!['RESOLVED', 'CLOSED'].includes(existing.status) || existing.archived_at)) {
        throw new Error('Only unarchived resolved or closed support tickets can be archived.');
      }
      if (!input.archive && !existing.archived_at) {
        throw new Error('Support ticket is not archived.');
      }
      update.archived_at = input.archive ? now : null;
      update.archived_by = input.archive ? input.actorUserId : null;
    }

    if (input.assignedTo !== undefined) {
      update.assigned_to = input.assignedTo;
      if (input.assignedTo && existing.status === 'OPEN' && !input.status) {
        update.status = 'ASSIGNED';
      }
    }
    if (input.priority) update.priority = input.priority;
    if (input.escalate !== undefined) update.escalated_to_admin = input.escalate;

    const nextStatus =
      input.status ??
      (input.replyBody && !input.isInternalNote && existing.status === 'OPEN'
        ? 'WAITING_FOR_USER'
        : undefined);

    if (nextStatus) {
      update.status = nextStatus;
      if (nextStatus === 'RESOLVED') update.resolved_at = now;
      if (nextStatus === 'CLOSED') update.closed_at = now;
      if (nextStatus === 'OPEN') {
        update.reopened_count = Number(existing.reopened_count ?? 0) + 1;
        update.resolved_at = null;
        update.closed_at = null;
      }
    }

    if (input.replyBody && !input.isInternalNote && !existing.first_response_at) {
      update.first_response_at = now;
    }

    let updateQuery = this.db
      .from('support_tickets')
      .update(update)
      .eq('ticket_id', input.ticketId);
    if (input.archive !== undefined) {
      updateQuery = updateQuery.eq('status', existing.status);
      updateQuery = input.archive
        ? updateQuery.is('archived_at', null)
        : updateQuery.not('archived_at', 'is', null);
    }
    const { data: updatedRows, error: upErr } = await updateQuery
      .select('ticket_id')
      .limit(1);
    if (upErr) throw new Error(`Failed updating support ticket: ${upErr.message}`);
    if (input.archive !== undefined && !updatedRows?.length) {
      throw new Error('Support ticket changed before the archive action completed.');
    }

    if (input.replyBody?.trim()) {
      const { error: msgErr } = await this.db.from('ticket_messages').insert({
        ticket_id: input.ticketId,
        sender_id: input.actorUserId,
        sender_role: 'support',
        is_internal_note: Boolean(input.isInternalNote),
        body: input.replyBody.trim(),
        attachment_urls: [],
      });
      if (msgErr) throw new Error(`Failed recording ticket reply: ${msgErr.message}`);
    }

    if (!input.isInternalNote && (input.replyBody?.trim() || nextStatus)) {
      const summary = input.replyBody?.trim()
        ? input.replyBody.trim().slice(0, 240)
        : `Ticket status updated to ${nextStatus ?? existing.status}.`;
      await this.db.from('notifications').insert({
        user_id: existing.requester_id,
        title: `Support Ticket ${existing.ticket_number}`,
        body: summary,
        type: 'support_ticket_update',
        reference_id: existing.ticket_id,
      });

      const reqUser = firstJoined(existing.users) as { email?: string | null; full_name?: string | null } | null;
      if (reqUser?.email) {
        try {
          await sendSupportTicketNotificationEmail({
            to: reqUser.email,
            recipientName: reqUser.full_name || 'SKAVIA User',
            ticketNumber: String(existing.ticket_number),
            status: String(nextStatus ?? existing.status),
            summary,
          });
        } catch {
          // Non-blocking after DB update
        }
      }
    }

    const refreshed = await this.listSupportTickets({
      branchFilter: null,
      archivedOnly: input.archive === true,
    });
    const match = refreshed.find((t) => t.ticket_id === input.ticketId);
    if (!match) throw new Error('Support ticket not found after update.');
    return match;
  }

  async listContactInquiries(filters: {
    branchFilter?: string[] | null;
    status?: string;
  }): Promise<ContactInquiryItem[]> {
    const branchCodes = await this.resolveBranchCodes(filters.branchFilter);
    if (branchCodes?.length === 0) return [];

    let q = this.db
      .from('contact_inquiries')
      .select('inquiry_id, name, contact, inquiry_type, branch_code, message, status, created_at')
      .order('created_at', { ascending: false })
      .limit(200);
    if (filters.status) q = q.eq('status', filters.status);
    if (branchCodes) q = q.in('branch_code', branchCodes);

    const { data, error } = await q;
    if (error) throw new Error(`Failed reading contact inquiries: ${error.message}`);

    return (data ?? []) as ContactInquiryItem[];
  }

  async updateContactInquiryStatus(
    inquiryId: string,
    status: string,
    branchFilter?: string[] | null
  ): Promise<ContactInquiryItem | null> {
    const branchCodes = await this.resolveBranchCodes(branchFilter);
    if (branchCodes?.length === 0) return null;

    let q = this.db
      .from('contact_inquiries')
      .update({ status })
      .eq('inquiry_id', inquiryId);
    if (branchCodes) q = q.in('branch_code', branchCodes);

    const { data, error } = await q
      .select('inquiry_id, name, contact, inquiry_type, branch_code, message, status, created_at')
      .maybeSingle();
    if (error) throw new Error(`Failed updating contact inquiry: ${error.message}`);
    return data ? (data as ContactInquiryItem) : null;
  }

  private async resolveBranchCodes(
    branchFilter?: string[] | null
  ): Promise<string[] | null> {
    if (branchFilter == null) return null;
    if (branchFilter.length === 0) return [];

    const { data, error } = await this.db
      .from('branches')
      .select('code')
      .in('branch_id', branchFilter);
    if (error) throw new Error(`Failed resolving inquiry branch scope: ${error.message}`);
    return (data ?? []).map((branch) => String(branch.code));
  }
}
