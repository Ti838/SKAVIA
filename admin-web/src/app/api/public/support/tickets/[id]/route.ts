import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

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

const TicketReplySchema = z.object({
  action: z.enum(['reply', 'reopen']).default('reply'),
  body: z.string().trim().min(2).max(4000),
  attachmentUrls: z.array(z.string().url().max(500)).max(5).default([]),
});

export async function POST(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const db = getServiceDb();
    const input = TicketReplySchema.parse(await req.json());

    const { data: ticket } = await db
      .from('support_tickets')
      .select('ticket_id, requester_id, requester_role, status, reopened_count, archived_at')
      .eq('ticket_id', id)
      .maybeSingle();

    if (!ticket || ticket.requester_id !== verified.uid) {
      return NextResponse.json({ error: 'Support ticket not found' }, { status: 404 });
    }
    if (ticket.archived_at) {
      return NextResponse.json(
        { error: 'This ticket is archived. Contact support to restore it before replying.' },
        { status: 409 }
      );
    }

    const now = new Date().toISOString();

    if (input.action === 'reopen') {
      if (ticket.status !== 'RESOLVED' && ticket.status !== 'CLOSED') {
        return NextResponse.json(
          { error: 'Only RESOLVED or CLOSED tickets can be reopened.' },
          { status: 409 }
        );
      }
      const { error: upErr } = await db
        .from('support_tickets')
        .update({
          status: 'OPEN',
          resolved_at: null,
          closed_at: null,
          reopened_count: Number(ticket.reopened_count ?? 0) + 1,
          updated_at: now,
        })
        .eq('ticket_id', id);
      if (upErr) return NextResponse.json({ error: upErr.message }, { status: 500 });
    } else if (ticket.status === 'WAITING_FOR_USER') {
      await db
        .from('support_tickets')
        .update({ status: 'IN_PROGRESS', updated_at: now })
        .eq('ticket_id', id);
    }

    const { data: message, error: msgErr } = await db
      .from('ticket_messages')
      .insert({
        ticket_id: id,
        sender_id: verified.uid,
        sender_role: ticket.requester_role,
        is_internal_note: false,
        body: input.body,
        attachment_urls: input.attachmentUrls,
      })
      .select('message_id, sender_id, sender_role, body, attachment_urls, created_at')
      .single();

    if (msgErr || !message) {
      return NextResponse.json({ error: msgErr?.message || 'Unable to send reply' }, { status: 500 });
    }

    return NextResponse.json({
      message,
      ticketStatus:
        input.action === 'reopen'
          ? 'OPEN'
          : ticket.status === 'WAITING_FOR_USER'
            ? 'IN_PROGRESS'
            : ticket.status,
    });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid reply' }, { status: 400 });
    }
    return NextResponse.json({ error: 'Unauthorized request.' }, { status: 401 });
  }
}
