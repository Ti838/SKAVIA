import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { z } from 'zod';
import { extractClientIp } from '@/server/audit/logger';
import { getServerEnvConfig, ServerConfigError } from '@/server/config/env';
import { sendSupportTicketNotificationEmail } from '@/server/services/email';

const WINDOW_MS = 15 * 60 * 1000;
const MAX_IP_SUBMISSIONS_PER_WINDOW = 5;
const MAX_CONTACT_SUBMISSIONS_PER_WINDOW = 3;
const recentIpHits = new Map<string, number[]>();

function isIpRateLimited(ip: string, nowMs = Date.now()): boolean {
  if (!ip || ip === 'unknown') return false;
  if (recentIpHits.size > 5000) {
    for (const [k, hits] of recentIpHits.entries()) {
      const fresh = hits.filter((ts) => nowMs - ts < WINDOW_MS);
      if (fresh.length === 0) recentIpHits.delete(k);
      else recentIpHits.set(k, fresh);
    }
  }
  const hits = (recentIpHits.get(ip) ?? []).filter((ts) => nowMs - ts < WINDOW_MS);
  if (hits.length >= MAX_IP_SUBMISSIONS_PER_WINDOW) {
    recentIpHits.set(ip, hits);
    return true;
  }
  hits.push(nowMs);
  recentIpHits.set(ip, hits);
  return false;
}

const ContactInquirySchema = z.object({
  name: z.string().trim().min(2).max(150),
  contact: z.string().trim().min(5).max(150),
  inquiryType: z.enum(['general', 'corporate', 'specialist', 'escalation']).default('general'),
  branch: z.enum(['HOME', 'TECH', 'BIZ', 'CONS', 'DIGI', 'AGRI', 'LOGI', 'EVNT']).default('HOME'),
  message: z.string().trim().min(10).max(2000),
});

export async function POST(req: Request) {
  try {
    const clientIp = extractClientIp(req);
    if (isIpRateLimited(clientIp)) {
      return NextResponse.json(
        {
          success: false,
          error: 'Too many inquiries submitted from this network. Please wait 15 minutes and try again.',
        },
        { status: 429 }
      );
    }

    const body = await req.json().catch(() => ({}));
    const input = ContactInquirySchema.parse(body);

    const cfg = getServerEnvConfig();
    const supabase = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const cutoffIso = new Date(Date.now() - WINDOW_MS).toISOString();
    const { count: recentContactCount } = await supabase
      .from('contact_inquiries')
      .select('inquiry_id', { count: 'exact', head: true })
      .eq('contact', input.contact)
      .gte('created_at', cutoffIso);

    if ((recentContactCount ?? 0) >= MAX_CONTACT_SUBMISSIONS_PER_WINDOW) {
      return NextResponse.json(
        {
          success: false,
          error: 'Too many recent inquiries for this contact. Our Operations Desk will reply shortly.',
        },
        { status: 429 }
      );
    }

    const { data, error } = await supabase
      .from('contact_inquiries')
      .insert({
        name: input.name,
        contact: input.contact,
        inquiry_type: input.inquiryType,
        branch_code: input.branch,
        message: input.message,
      })
      .select('inquiry_id, created_at')
      .single();

    if (error || !data) {
      return NextResponse.json(
        {
          success: false,
          error: error?.message || 'Unable to store your inquiry in the database.',
        },
        { status: 503 }
      );
    }

    if (input.contact.includes('@')) {
      try {
        await sendSupportTicketNotificationEmail({
          to: input.contact.trim(),
          recipientName: input.name,
          ticketNumber: `INQ-${String(data.inquiry_id).slice(0, 8).toUpperCase()}`,
          status: 'RECEIVED',
          summary: `We received your ${input.inquiryType} inquiry for branch ${input.branch}. Our Operations Desk will reply to this email address.`,
          idempotencyKey: `contact-ack:${data.inquiry_id}`,
        });
      } catch {
        // Inquiry stored cleanly even if email provider is offline
      }
    }

    return NextResponse.json(
      {
        success: true,
        inquiryId: data.inquiry_id,
        createdAt: data.created_at,
        message: 'SKAVIA Operations Desk received your inquiry.',
      },
      { status: 201 }
    );
  } catch (err: unknown) {
    if (err instanceof ServerConfigError) {
      return NextResponse.json(
        { success: false, error: 'Database connection not configured on server.' },
        { status: err.statusCode }
      );
    }
    if (err instanceof z.ZodError) {
      return NextResponse.json(
        { success: false, error: err.issues[0]?.message || 'Invalid inquiry input.' },
        { status: 400 }
      );
    }
    const msg = err instanceof Error ? err.message : 'Unable to send inquiry.';
    return NextResponse.json({ success: false, error: msg }, { status: 500 });
  }
}
