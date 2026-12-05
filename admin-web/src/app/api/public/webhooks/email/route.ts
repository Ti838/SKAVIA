import crypto from 'node:crypto';
import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { getServerEnvConfig } from '@/server/config/env';

function timingSafeEqualString(a: string, b: string): boolean {
  const ab = Buffer.from(a, 'utf8');
  const bb = Buffer.from(b, 'utf8');
  if (ab.length !== bb.length) return false;
  return crypto.timingSafeEqual(ab, bb);
}

function verifyResendSvixSignature(
  rawBody: string,
  headers: Headers,
  secret: string
): boolean {
  const svixId = headers.get('svix-id');
  const svixTs = headers.get('svix-timestamp');
  const svixSig = headers.get('svix-signature');
  if (!svixId || !svixTs || !svixSig) return false;

  const tsNum = Number(svixTs);
  if (!Number.isFinite(tsNum) || Math.abs(Math.floor(Date.now() / 1000) - tsNum) > 300) {
    return false;
  }

  const secretBytes = secret.startsWith('whsec_')
    ? Buffer.from(secret.slice(6), 'base64')
    : Buffer.from(secret, 'utf8');
  const expected = crypto
    .createHmac('sha256', secretBytes)
    .update(`${svixId}.${svixTs}.${rawBody}`, 'utf8')
    .digest('base64');

  const signatures = svixSig
    .split(/\s+/)
    .map((part) => part.split(',')[1] || '')
    .filter(Boolean);
  return signatures.some((sig) => timingSafeEqualString(sig, expected));
}

function verifyBrevoSignature(rawBody: string, headers: Headers, secret: string): boolean {
  const hmacHeader = headers.get('x-brevo-signature') || headers.get('x-sib-signature') || '';
  if (hmacHeader) {
    const expectedHex = crypto.createHmac('sha256', secret).update(rawBody, 'utf8').digest('hex');
    if (timingSafeEqualString(hmacHeader.toLowerCase(), expectedHex.toLowerCase())) {
      return true;
    }
  }
  const tokenHeader = headers.get('x-skavia-webhook-secret') || '';
  return Boolean(tokenHeader && timingSafeEqualString(tokenHeader, secret));
}

export async function POST(req: Request) {
  const cfg = getServerEnvConfig();
  const rawBody = await req.text();

  const isResendRequest = Boolean(req.headers.get('svix-id'));
  const provider: 'resend' | 'brevo' = isResendRequest ? 'resend' : 'brevo';

  if (provider === 'resend') {
    if (!cfg.resendWebhookSecret || !verifyResendSvixSignature(rawBody, req.headers, cfg.resendWebhookSecret)) {
      return NextResponse.json({ error: 'Invalid or unconfigured Resend webhook signature.' }, { status: 401 });
    }
  } else {
    if (!cfg.brevoWebhookSecret || !verifyBrevoSignature(rawBody, req.headers, cfg.brevoWebhookSecret)) {
      return NextResponse.json({ error: 'Invalid or unconfigured Brevo webhook signature.' }, { status: 401 });
    }
  }

  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    return NextResponse.json({ error: 'Invalid JSON payload.' }, { status: 400 });
  }

  const eventType = String(payload.type || payload.event || 'unknown').slice(0, 80);
  const dataObj = (payload.data as Record<string, unknown> | undefined) || payload;
  const messageId = String(
    dataObj.email_id || dataObj['message-id'] || payload['message-id'] || ''
  ).trim();
  const eventKey =
    req.headers.get('svix-id') ||
    `${provider}:${messageId || 'nomsg'}:${eventType}:${String(payload.ts || payload.date || '')}`;

  const mappedStatus =
    eventType.includes('delivered')
      ? 'Delivered'
      : eventType.includes('bounce')
        ? 'Bounced'
        : eventType.includes('complained') || eventType.includes('blocked') || eventType.includes('error')
          ? 'Failed'
          : null;

  if (!cfg.supabaseUrl || !cfg.supabaseServiceRoleKey) {
    return NextResponse.json({ accepted: true, persisted: false });
  }

  const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  await db.from('webhook_events').upsert(
    {
      provider,
      event_key: eventKey.slice(0, 160),
      event_type: eventType,
      payload,
      signature_verified: true,
      processing_status: 'Processed',
      processed_at: new Date().toISOString(),
    },
    { onConflict: 'provider,event_key' }
  );

  if (mappedStatus && messageId) {
    await db
      .from('email_delivery_logs')
      .update({ status: mappedStatus, updated_at: new Date().toISOString() })
      .eq('provider_message_id', messageId);
  }

  return NextResponse.json({ accepted: true, provider, eventType });
}
