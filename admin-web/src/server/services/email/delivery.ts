/** Sends mail through the first provider that works, once per message. */

import { createClient } from '@supabase/supabase-js';
import nodemailer from 'nodemailer';
import { getServerEnvConfig } from '../../config/env';

export interface EmailAttachment {
  filename: string;
  content: Buffer;
  contentType?: string;
}

export interface EmailSendResult {
  status: 'Sent' | 'DeliveryFailed' | 'NotConfigured';
  provider: 'smtp' | 'brevo' | 'resend' | 'none';
  messageId?: string;
  deduplicated?: boolean;
  error?: string;
}

const EMAIL_RE = /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/;

const recipientRateMap = new Map<string, { count: number; resetAt: number }>();

function sanitizeHeaderField(value: string, fieldName: string): string {
  if (/[\r\n]/.test(value)) {
    throw new Error(`Invalid ${fieldName}: control characters are rejected.`);
  }
  return value.trim();
}

function checkRecipientRateLimit(email: string): boolean {
  const now = Date.now();
  const key = email.toLowerCase();
  const entry = recipientRateMap.get(key);
  if (!entry || now >= entry.resetAt) {
    recipientRateMap.set(key, { count: 1, resetAt: now + 3_600_000 });
    return true;
  }
  if (entry.count >= 25) return false;
  entry.count += 1;
  return true;
}

function tryGetServiceClient() {
  try {
    const cfg = getServerEnvConfig();
    if (!cfg.supabaseUrl || !cfg.supabaseServiceRoleKey || cfg.isTestHarness) {
      return null;
    }
    return createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  } catch {
    return null;
  }
}

async function checkEmailIdempotency(idempotencyKey?: string): Promise<EmailSendResult | null> {
  if (!idempotencyKey) return null;
  const db = tryGetServiceClient();
  if (!db) return null;
  try {
    const { data } = await db
      .from('email_delivery_logs')
      .select('provider, provider_message_id, status')
      .eq('idempotency_key', idempotencyKey)
      .maybeSingle();
    if (data && (data.status === 'Sent' || data.status === 'Delivered')) {
      return {
        status: 'Sent',
        provider: (data.provider as EmailSendResult['provider']) || 'none',
        messageId: data.provider_message_id ?? undefined,
        deduplicated: true,
      };
    }
  } catch {
    // Non-blocking if log table not yet migrated in isolated environments
  }
  return null;
}

async function recordEmailDeliveryLog(input: {
  idempotencyKey?: string;
  provider: EmailSendResult['provider'];
  providerMessageId?: string;
  templateKey: string;
  recipientEmail: string;
  status: 'Sent' | 'Failed' | 'NotConfigured' | 'Blocked';
  errorSummary?: string;
}) {
  const db = tryGetServiceClient();
  if (!db) return;
  try {
    const row = {
      idempotency_key: input.idempotencyKey ?? null,
      provider: input.provider,
      provider_message_id: input.providerMessageId ?? null,
      template_key: input.templateKey.slice(0, 80),
      recipient_email: input.recipientEmail.toLowerCase().slice(0, 180),
      status: input.status,
      error_summary: input.errorSummary ? input.errorSummary.slice(0, 500) : null,
      updated_at: new Date().toISOString(),
    };
    if (input.idempotencyKey) {
      await db.from('email_delivery_logs').upsert(row, { onConflict: 'idempotency_key' });
    } else {
      await db.from('email_delivery_logs').insert(row);
    }
  } catch {
    // Non-blocking audit logging
  }
}

async function sendViaSmtp(params: {
  to: string;
  subject: string;
  html: string;
  text: string;
  attachments?: EmailAttachment[];
}): Promise<EmailSendResult> {
  const cfg = getServerEnvConfig();
  if (!cfg.smtp) {
    return { status: 'NotConfigured', provider: 'smtp', error: 'SMTP not configured.' };
  }
  try {
    const transporter = nodemailer.createTransport({
      host: cfg.smtp.host,
      port: cfg.smtp.port,
      secure: cfg.smtp.secure,
      auth: { user: cfg.smtp.user, pass: cfg.smtp.pass },
    });
    const info = await transporter.sendMail({
      from: cfg.smtp.from,
      to: params.to,
      subject: params.subject,
      html: params.html,
      text: params.text,
      attachments: params.attachments?.map((a) => ({ filename: a.filename, content: a.content, contentType: a.contentType || 'application/pdf' })),
    });
    return { status: 'Sent', provider: 'smtp', messageId: info.messageId };
  } catch (err) {
    return {
      status: 'DeliveryFailed',
      provider: 'smtp',
      error: err instanceof Error ? err.message : 'SMTP delivery error',
    };
  }
}

async function sendViaBrevo(params: {
  to: string;
  subject: string;
  html: string;
  text: string;
  attachments?: EmailAttachment[];
}): Promise<EmailSendResult> {
  const cfg = getServerEnvConfig();
  if (!cfg.brevoApiKey) {
    return { status: 'NotConfigured', provider: 'brevo', error: 'BREVO_API_KEY not configured.' };
  }
  try {
    const res = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': cfg.brevoApiKey,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        sender: { name: cfg.brevoFromName, email: cfg.brevoFromEmail },
        to: [{ email: params.to }],
        subject: params.subject,
        htmlContent: params.html,
        textContent: params.text,
        ...(params.attachments?.length ? { attachment: params.attachments.map((a) => ({ name: a.filename, content: a.content.toString('base64') })) } : {}),
      }),
    });
    if (!res.ok) {
      const textBody = await res.text();
      return {
        status: 'DeliveryFailed',
        provider: 'brevo',
        error: `Brevo HTTP ${res.status}: ${textBody.slice(0, 200)}`,
      };
    }
    const payload = (await res.json()) as { messageId?: string };
    return { status: 'Sent', provider: 'brevo', messageId: payload.messageId };
  } catch (err) {
    return {
      status: 'DeliveryFailed',
      provider: 'brevo',
      error: err instanceof Error ? err.message : 'Brevo API request failed',
    };
  }
}

async function sendViaResend(params: {
  to: string;
  subject: string;
  html: string;
  text: string;
  attachments?: EmailAttachment[];
}): Promise<EmailSendResult> {
  const cfg = getServerEnvConfig();
  if (!cfg.resendApiKey) {
    return { status: 'NotConfigured', provider: 'resend', error: 'RESEND_API_KEY not configured.' };
  }
  try {
    const res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${cfg.resendApiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: cfg.resendFrom,
        to: [params.to],
        subject: params.subject,
        html: params.html,
        text: params.text,
        ...(params.attachments?.length ? { attachments: params.attachments.map((a) => ({ filename: a.filename, content: a.content.toString('base64') })) } : {}),
      }),
    });

    if (!res.ok) {
      const textBody = await res.text();
      return {
        status: 'DeliveryFailed',
        provider: 'resend',
        error: `Resend HTTP ${res.status}: ${textBody.slice(0, 200)}`,
      };
    }
    const payload = (await res.json()) as { id?: string };
    return { status: 'Sent', provider: 'resend', messageId: payload.id };
  } catch (err) {
    return {
      status: 'DeliveryFailed',
      provider: 'resend',
      error: err instanceof Error ? err.message : 'Resend API request failed',
    };
  }
}

export async function sendTransactionalEmail(params: {
  to: string;
  subject: string;
  html: string;
  text: string;
  templateKey?: string;
  idempotencyKey?: string;
  attachments?: EmailAttachment[];
}): Promise<EmailSendResult> {
  const safeTo = sanitizeHeaderField(params.to, 'recipient');
  const safeSubject = sanitizeHeaderField(params.subject, 'subject');
  const templateKey = params.templateKey || 'generic_transactional';

  if (!EMAIL_RE.test(safeTo)) {
    await recordEmailDeliveryLog({
      idempotencyKey: params.idempotencyKey,
      provider: 'none',
      templateKey,
      recipientEmail: safeTo,
      status: 'Blocked',
      errorSummary: 'Invalid recipient email address',
    });
    return { status: 'DeliveryFailed', provider: 'none', error: 'Invalid recipient email address.' };
  }

  const deduped = await checkEmailIdempotency(params.idempotencyKey);
  if (deduped) return deduped;

  if (!checkRecipientRateLimit(safeTo)) {
    await recordEmailDeliveryLog({
      idempotencyKey: params.idempotencyKey,
      provider: 'none',
      templateKey,
      recipientEmail: safeTo,
      status: 'Blocked',
      errorSummary: 'Per-recipient hourly rate limit exceeded',
    });
    return {
      status: 'DeliveryFailed',
      provider: 'none',
      error: 'Email rate limit exceeded for recipient.',
    };
  }

  const cfg = getServerEnvConfig();
  const configuredProviders = cfg.emailProviderPriority.filter((p) => {
    if (p === 'smtp') return Boolean(cfg.smtp);
    if (p === 'brevo') return Boolean(cfg.brevoApiKey);
    if (p === 'resend') return Boolean(cfg.resendApiKey);
    return false;
  });

  if (configuredProviders.length === 0) {
    await recordEmailDeliveryLog({
      idempotencyKey: params.idempotencyKey,
      provider: 'none',
      templateKey,
      recipientEmail: safeTo,
      status: 'NotConfigured',
      errorSummary: 'EMAIL_PROVIDER_NOT_CONFIGURED: No BREVO_API_KEY, RESEND_API_KEY, or SMTP_* set.',
    });
    return {
      status: 'NotConfigured',
      provider: 'none',
      error: 'EMAIL_PROVIDER_NOT_CONFIGURED: Configure BREVO_API_KEY, RESEND_API_KEY, or SMTP_* on server.',
    };
  }

  let lastResult: EmailSendResult = { status: 'DeliveryFailed', provider: 'none' };
  for (const provider of configuredProviders) {
    const attempt =
      provider === 'smtp'
        ? await sendViaSmtp({ to: safeTo, subject: safeSubject, html: params.html, text: params.text, attachments: params.attachments })
        : provider === 'brevo'
          ? await sendViaBrevo({ to: safeTo, subject: safeSubject, html: params.html, text: params.text, attachments: params.attachments })
          : await sendViaResend({ to: safeTo, subject: safeSubject, html: params.html, text: params.text, attachments: params.attachments });

    if (attempt.status === 'Sent') {
      await recordEmailDeliveryLog({
        idempotencyKey: params.idempotencyKey,
        provider: attempt.provider,
        providerMessageId: attempt.messageId,
        templateKey,
        recipientEmail: safeTo,
        status: 'Sent',
      });
      return attempt;
    }
    lastResult = attempt;
  }

  await recordEmailDeliveryLog({
    idempotencyKey: params.idempotencyKey,
    provider: lastResult.provider,
    templateKey,
    recipientEmail: safeTo,
    status: 'Failed',
    errorSummary: lastResult.error,
  });
  return lastResult;
}
