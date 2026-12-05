import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';
import { sendSupportTicketNotificationEmail } from '@/server/services/email';

function extractBearer(req: Request): string {
  const raw = req.headers.get('authorization') || '';
  return raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
}

function getServiceDb() {
  const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
  return createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

const CreateTicketSchema = z.object({
  requesterRole: z.enum(['customer', 'worker', 'business', 'team_leader', 'staff']).default('customer'),
  category: z.string().trim().min(2).max(80),
  priority: z.enum(['Low', 'Medium', 'High', 'Urgent']).default('Medium'),
  subject: z.string().trim().min(4).max(180),
  description: z.string().trim().min(10).max(4000),
  serviceRequestId: z.string().uuid().optional().nullable(),
  projectId: z.string().uuid().optional().nullable(),
  attachmentUrls: z.array(z.string().url().max(500)).max(5).default([]),
});

export async function GET(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const db = getServiceDb();

    const { data: userRow } = await db
      .from('users')
      .select('user_id, status, account_status')
      .eq('user_id', verified.uid)
      .maybeSingle();

    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return NextResponse.json({ error: 'Account inactive or suspended' }, { status: 403 });
    }

    const { data, error } = await db
      .from('support_tickets')
      .select(
        'ticket_id, ticket_number, requester_role, category, priority, subject, description, attachment_urls, status, service_request_id, project_id, escalated_to_admin, first_response_at, resolved_at, closed_at, reopened_count, created_at, updated_at, ticket_messages(message_id, sender_id, sender_role, is_internal_note, body, attachment_urls, created_at)'
      )
      .eq('requester_id', verified.uid)
      .order('created_at', { ascending: false })
      .limit(100);

    if (error) {
      return NextResponse.json({ error: error.message }, { status: 500 });
    }

    const sanitized = (data ?? []).map((ticket) => ({
      ...ticket,
      ticket_messages: Array.isArray(ticket.ticket_messages)
        ? (ticket.ticket_messages as Array<Record<string, unknown>>)
            .filter((m) => m.is_internal_note !== true)
            .sort((a, b) => String(a.created_at).localeCompare(String(b.created_at)))
        : [],
    }));

    return NextResponse.json({ tickets: sanitized });
  } catch {
    return NextResponse.json({ error: 'Unauthorized: invalid or expired session.' }, { status: 401 });
  }
}

export async function POST(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const db = getServiceDb();

    const { data: userRow } = await db
      .from('users')
      .select('user_id, full_name, email, status, account_status')
      .eq('user_id', verified.uid)
      .maybeSingle();

    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return NextResponse.json({ error: 'Account inactive or suspended' }, { status: 403 });
    }

    const input = CreateTicketSchema.parse(await req.json());

    let branchId: string | null = null;
    if (input.serviceRequestId) {
      const { data: sr } = await db
        .from('service_requests')
        .select('branch_id')
        .eq('service_request_id', input.serviceRequestId)
        .maybeSingle();
      branchId = sr?.branch_id ? String(sr.branch_id) : null;
    } else if (input.projectId) {
      const { data: prj } = await db
        .from('projects')
        .select('branch_id')
        .eq('project_id', input.projectId)
        .maybeSingle();
      branchId = prj?.branch_id ? String(prj.branch_id) : null;
    }

    const { data: ticket, error: insErr } = await db
      .from('support_tickets')
      .insert({
        requester_id: verified.uid,
        requester_role: input.requesterRole,
        category: input.category,
        priority: input.priority,
        subject: input.subject,
        description: input.description,
        attachment_urls: input.attachmentUrls,
        branch_id: branchId,
        service_request_id: input.serviceRequestId ?? null,
        project_id: input.projectId ?? null,
      })
      .select('ticket_id, ticket_number, status, priority, category, subject, created_at')
      .single();

    if (insErr || !ticket) {
      return NextResponse.json(
        { error: insErr?.message || 'Unable to create support ticket.' },
        { status: 500 }
      );
    }

    await db.from('ticket_messages').insert({
      ticket_id: ticket.ticket_id,
      sender_id: verified.uid,
      sender_role: input.requesterRole,
      is_internal_note: false,
      body: input.description,
      attachment_urls: input.attachmentUrls,
    });

    if (userRow.email) {
      try {
        await sendSupportTicketNotificationEmail({
          to: String(userRow.email),
          recipientName: String(userRow.full_name || 'SKAVIA User'),
          ticketNumber: String(ticket.ticket_number),
          status: 'OPEN',
          summary: `Your ${input.category} ticket "${input.subject}" has been logged with SKAVIA Support.`,
          idempotencyKey: `ticket-open:${ticket.ticket_id}`,
        });
      } catch {
        // Ticket creation succeeded even if email dispatch fails
      }
    }

    return NextResponse.json({ ticket }, { status: 201 });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid ticket input' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Unauthorized request.' }, { status: 401 });
  }
}
