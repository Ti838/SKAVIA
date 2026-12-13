import { createClient } from '@supabase/supabase-js';
import nodemailer from 'nodemailer';
import { getServerEnvConfig } from '../config/env';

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

function escapeHtml(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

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

export async function sendAdminInvitationEmail(params: {
  to: string;
  fullName: string;
  roleName: string;
  branchNames: string[];
  workspaceNames?: string[];
  defaultWorkspace?: string;
  activationUrl: string;
  expiresAt: string;
  invitedByName: string;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const scopeText =
    params.branchNames.length > 0 ? params.branchNames.join(', ') : 'Global Operational Scope';
  const subject = `Official SKAVIA Internal Admin Invitation (${params.roleName})`;
  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; overflow: hidden;">
      <div style="background: #003399; color: #ffffff; padding: 24px 28px;">
        <h1 style="margin: 0; font-size: 20px;">SKAVIA Operations &amp; Governance</h1>
        <p style="margin: 6px 0 0; font-size: 13px; color: #cbd5e1;">Official Internal Administrator Onboarding</p>
      </div>
      <div style="padding: 28px; color: #0f172a; line-height: 1.6;">
        <p>Hello <strong>${escapeHtml(params.fullName)}</strong>,</p>
        <p><strong>${escapeHtml(params.invitedByName)}</strong> has invited you to activate an internal SKAVIA administrative account.</p>
        <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 14px 16px; margin: 18px 0; font-size: 13px;">
          <div><strong>Assigned Role:</strong> ${escapeHtml(params.roleName)}</div>
          <div><strong>Operational Branch Scope:</strong> ${escapeHtml(scopeText)}</div>
          ${params.workspaceNames?.length ? `<div><strong>Assigned Workspaces:</strong> ${escapeHtml(params.workspaceNames.join(', '))}</div>` : ''}
          ${params.defaultWorkspace ? `<div><strong>Default Workspace:</strong> ${escapeHtml(params.defaultWorkspace)}</div>` : ''}
          <div><strong>Expires At:</strong> ${escapeHtml(new Date(params.expiresAt).toUTCString())}</div>
        </div>
        <p>Complete your secure activation using your official invite link below. This link is single-use and bound to your email address:</p>
        <p style="margin: 24px 0;">
          <a href="${escapeHtml(params.activationUrl)}" style="display: inline-block; background: #003399; color: #ffffff; text-decoration: none; font-weight: 600; padding: 12px 20px; border-radius: 8px;">Activate Admin Account</a>
        </p>
        <p style="font-size: 12px; color: #64748b;">Security notice: SKAVIA will never email you passwords or raw credentials.</p>
      </div>
    </div>
  `;
  const text = [
    `Hello ${params.fullName},`,
    '',
    `You have been invited by ${params.invitedByName} as ${params.roleName}.`,
    `Branch Scope: ${scopeText}`,
    ...(params.workspaceNames?.length ? [`Assigned Workspaces: ${params.workspaceNames.join(', ')}`] : []),
    ...(params.defaultWorkspace ? [`Default Workspace: ${params.defaultWorkspace}`] : []),
    `Expires At: ${new Date(params.expiresAt).toUTCString()}`,
    '',
    `Activate your account using this single-use link:`,
    params.activationUrl,
  ].join('\n');

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'admin_invitation',
    idempotencyKey: params.idempotencyKey,
  });
}

export async function sendStaffInvitationEmail(params: {
  to: string;
  fullName: string;
  departmentName: string;
  designation: string;
  roleName: string;
  activationUrl: string;
  expiresAt: string;
  invitedByName: string;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const subject = `SKAVIA Internal Staff Onboarding Invitation (${params.designation})`;
  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; overflow: hidden;">
      <div style="background: #0f172a; color: #ffffff; padding: 24px 28px;">
        <h1 style="margin: 0; font-size: 20px;">SKAVIA Human Resources &amp; Staff Onboarding</h1>
        <p style="margin: 6px 0 0; font-size: 13px; color: #94a3b8;">Internal Employee Portal Activation</p>
      </div>
      <div style="padding: 28px; color: #0f172a; line-height: 1.6;">
        <p>Hello <strong>${escapeHtml(params.fullName)}</strong>,</p>
        <p><strong>${escapeHtml(params.invitedByName)}</strong> has issued an official SKAVIA Staff Portal onboarding invitation.</p>
        <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 14px 16px; margin: 18px 0; font-size: 13px;">
          <div><strong>Department:</strong> ${escapeHtml(params.departmentName)}</div>
          <div><strong>Designation:</strong> ${escapeHtml(params.designation)}</div>
          <div><strong>Role:</strong> ${escapeHtml(params.roleName)}</div>
          <div><strong>Expires At:</strong> ${escapeHtml(new Date(params.expiresAt).toUTCString())}</div>
        </div>
        <p style="margin: 24px 0;">
          <a href="${escapeHtml(params.activationUrl)}" style="display: inline-block; background: #003399; color: #ffffff; text-decoration: none; font-weight: 600; padding: 12px 20px; border-radius: 8px;">Complete Staff Onboarding</a>
        </p>
      </div>
    </div>
  `;
  const text = `Hello ${params.fullName}, complete SKAVIA Staff Onboarding (${params.departmentName} - ${params.designation}) via this expiring single-use link: ${params.activationUrl}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'staff_invitation',
    idempotencyKey: params.idempotencyKey,
  });
}

export async function sendPaymentReceiptEmail(params: {
  to: string;
  customerName: string;
  receiptNumber: string;
  amountBdt: number;
  currency: string;
  paymentMethod: string;
  gatewayTxId: string;
  paidAtIso: string;
}): Promise<EmailSendResult> {
  const subject = `SKAVIA Official Payment Receipt ${params.receiptNumber}`;
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #cbd5e1; border-radius: 12px; padding: 24px;">
      <h2 style="margin-top: 0; color: #003399;">Official Payment Receipt</h2>
      <p>Hello <strong>${escapeHtml(params.customerName)}</strong>,</p>
      <p>Your verified payment has been recorded.</p>
      <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 14px; font-size: 13px;">
        <div><strong>Receipt Number:</strong> ${escapeHtml(params.receiptNumber)}</div>
        <div><strong>Amount:</strong> ${escapeHtml(params.currency)} ${escapeHtml(params.amountBdt.toFixed(2))}</div>
        <div><strong>Method:</strong> ${escapeHtml(params.paymentMethod)}</div>
        <div><strong>Gateway Ref:</strong> ${escapeHtml(params.gatewayTxId)}</div>
        <div><strong>Paid At:</strong> ${escapeHtml(new Date(params.paidAtIso).toUTCString())}</div>
      </div>
    </div>
  `;
  const text = `SKAVIA Payment Receipt ${params.receiptNumber}: ${params.currency} ${params.amountBdt.toFixed(2)} via ${params.paymentMethod} (Ref: ${params.gatewayTxId}).`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'payment_receipt',
    idempotencyKey: `receipt:${params.receiptNumber}`,
  });
}

export async function sendRefundCreditNoteEmail(params: {
  to: string;
  customerName: string;
  creditNoteNumber: string;
  refundAmount: number;
  gatewayRefundId: string;
}): Promise<EmailSendResult> {
  const subject = `SKAVIA Refund Credit Note ${params.creditNoteNumber}`;
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #cbd5e1; border-radius: 12px; padding: 24px;">
      <h2 style="margin-top: 0; color: #059669;">Refund Confirmation &amp; Credit Note</h2>
      <p>Hello <strong>${escapeHtml(params.customerName)}</strong>,</p>
      <p>Your refund has been confirmed by the payment gateway.</p>
      <p><strong>Credit Note:</strong> ${escapeHtml(params.creditNoteNumber)}<br/>
      <strong>Refund Amount:</strong> BDT ${escapeHtml(params.refundAmount.toFixed(2))}<br/>
      <strong>Gateway Reference:</strong> ${escapeHtml(params.gatewayRefundId)}</p>
    </div>
  `;
  const text = `SKAVIA Credit Note ${params.creditNoteNumber}: BDT ${params.refundAmount.toFixed(2)} refunded (Ref: ${params.gatewayRefundId}).`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'refund_credit_note',
    idempotencyKey: `credit_note:${params.creditNoteNumber}`,
  });
}

export async function sendSupportTicketNotificationEmail(params: {
  to: string;
  recipientName: string;
  ticketNumber: string;
  status: string;
  summary: string;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const subject = `[${params.ticketNumber}] SKAVIA Support Update (${params.status})`;
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;">
      <h2 style="margin-top: 0; color: #003399;">Support Ticket ${escapeHtml(params.ticketNumber)}</h2>
      <p>Hello <strong>${escapeHtml(params.recipientName)}</strong>,</p>
      <p><strong>Status:</strong> ${escapeHtml(params.status)}</p>
      <p>${escapeHtml(params.summary)}</p>
    </div>
  `;
  const text = `Ticket ${params.ticketNumber} (${params.status}): ${params.summary}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'support_ticket_update',
    idempotencyKey: params.idempotencyKey,
  });
}

export async function sendRecruitmentUpdateEmail(params: {
  to: string;
  applicantName: string;
  jobTitle: string;
  status: string;
  message: string;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const subject = `SKAVIA Careers Update â€” ${params.jobTitle} (${params.status})`;
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;">
      <h2 style="margin-top: 0; color: #003399;">SKAVIA Recruitment Update</h2>
      <p>Hello <strong>${escapeHtml(params.applicantName)}</strong>,</p>
      <p>Position: <strong>${escapeHtml(params.jobTitle)}</strong><br/>Status: <strong>${escapeHtml(params.status)}</strong></p>
      <p>${escapeHtml(params.message)}</p>
    </div>
  `;
  const text = `${params.jobTitle} (${params.status}): ${params.message}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'recruitment_update',
    idempotencyKey: params.idempotencyKey,
  });
}

export async function sendNewDeviceSecurityAlert(params: {
  to: string;
  fullName: string;
  roleName: string;
  surface: string;
  ipAddress: string;
  userAgent: string;
}): Promise<EmailSendResult> {
  const subject = 'SKAVIA Security Alert: New Device Admin Sign-In Detected';
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #fecaca; border-radius: 10px; padding: 24px;">
      <h2 style="margin-top: 0; color: #b91c1c;">New Device Sign-In Alert</h2>
      <p>Hello ${escapeHtml(params.fullName)},</p>
      <p>A new session was created for your <strong>${escapeHtml(params.roleName)}</strong> account on <strong>${escapeHtml(params.surface)}</strong>.</p>
      <ul style="font-size: 13px; color: #334155;">
        <li><strong>IP Address:</strong> ${escapeHtml(params.ipAddress)}</li>
        <li><strong>Device / Browser:</strong> ${escapeHtml(params.userAgent)}</li>
        <li><strong>Time:</strong> ${escapeHtml(new Date().toUTCString())}</li>
      </ul>
      <p style="font-size: 12px; color: #64748b;">If this was not you, revoke all active sessions immediately from Security Settings or contact the primary Super Admin.</p>
    </div>
  `;
  const text = `New Device Sign-In Alert for ${params.fullName} (${params.roleName}) on ${params.surface}. IP: ${params.ipAddress}, Device: ${params.userAgent}.`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'new_device_security_alert',
  });
}

export async function sendUserOtpEmail(params: {
  to: string;
  fullName?: string;
  otp: string;
  targetPhone?: string;
}): Promise<EmailSendResult> {
  const recipientName = params.fullName?.trim() || 'SKAVIA Member';
  const subject = `Your SKAVIA Verification Code: ${params.otp}`;
  const phoneLine = params.targetPhone
    ? `<p style="margin: 0 0 12px; font-size: 13px; color: #475569;">Requested for phone number: <strong>${escapeHtml(params.targetPhone)}</strong></p>`
    : '';
  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; overflow: hidden;">
      <div style="background: #003399; color: #ffffff; padding: 20px 24px;">
        <h1 style="margin: 0; font-size: 18px;">SKAVIA Verification</h1>
        <p style="margin: 4px 0 0; font-size: 12px; color: #cbd5e1;">One-Time Passcode (OTP)</p>
      </div>
      <div style="padding: 24px; color: #0f172a; line-height: 1.6;">
        <p style="margin-top: 0;">Hello <strong>${escapeHtml(recipientName)}</strong>,</p>
        ${phoneLine}
        <p>Use the 6-digit verification code below to complete your sign-in:</p>
        <div style="background: #f8fafc; border: 1px solid #cbd5e1; border-radius: 10px; padding: 16px; margin: 18px 0; text-align: center;">
          <span style="font-size: 30px; font-weight: 800; letter-spacing: 6px; color: #003399;">${escapeHtml(params.otp)}</span>
        </div>
        <p style="font-size: 13px; color: #475569;">This code expires in <strong>5 minutes</strong>. Never share this code with anyone.</p>
      </div>
    </div>
  `;
  const text = [
    `Hello ${recipientName},`,
    '',
    params.targetPhone ? `Phone: ${params.targetPhone}` : '',
    `Your 6-digit SKAVIA verification code is: ${params.otp}`,
    '',
    'This code expires in 5 minutes. Never share it with anyone.',
    'â€” SKAVIA Security Team',
  ]
    .filter(Boolean)
    .join('\n');

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'user_otp',
  });
}

function buildBrandedServiceHtml(params: {
  accentHex?: string;
  eyebrow: string;
  heading: string;
  recipientName: string;
  lead: string;
  rows: Array<{ label: string; value: string }>;
  footerNote?: string;
}): string {
  const accent = params.accentHex ?? '#003399';
  const rowsHtml = params.rows
    .map(
      (r) =>
        `<div><strong>${escapeHtml(r.label)}:</strong> ${escapeHtml(r.value)}</div>`
    )
    .join('\n          ');
  const footer = params.footerNote
    ? `<p style="font-size: 12px; color: #64748b; margin-top: 18px;">${escapeHtml(params.footerNote)}</p>`
    : '';
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 580px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; overflow: hidden;">
      <div style="background: ${escapeHtml(accent)}; color: #ffffff; padding: 20px 24px;">
        <p style="margin: 0; font-size: 11px; letter-spacing: 0.08em; text-transform: uppercase; opacity: 0.88;">${escapeHtml(params.eyebrow)}</p>
        <h1 style="margin: 6px 0 0; font-size: 19px;">${escapeHtml(params.heading)}</h1>
      </div>
      <div style="padding: 24px; color: #0f172a; line-height: 1.6;">
        <p style="margin-top: 0;">Hello <strong>${escapeHtml(params.recipientName)}</strong>,</p>
        <p>${escapeHtml(params.lead)}</p>
        <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 14px 16px; margin: 16px 0; font-size: 13px;">
          ${rowsHtml}
        </div>
        ${footer}
      </div>
    </div>
  `;
}

export async function sendBookingLifecycleEmail(params: {
  to: string;
  recipientName: string;
  bookingId: string;
  action: 'assign_worker' | 'reschedule' | 'cancel' | 'complete';
  status: string;
  branchName?: string | null;
  workerName?: string | null;
  scheduledAt?: string | null;
  reason?: string;
}): Promise<EmailSendResult> {
  const titleMap: Record<typeof params.action, string> = {
    assign_worker: 'Specialist Assigned to Your Booking',
    reschedule: 'Booking Schedule Updated',
    cancel: 'Booking Cancelled',
    complete: 'Service Completed',
  };
  const accentHex =
    params.action === 'complete'
      ? '#059669'
      : params.action === 'cancel'
        ? '#b91c1c'
        : '#003399';
  const heading = titleMap[params.action];
  const shortRef = params.bookingId.slice(0, 8).toUpperCase();
  const rows: Array<{ label: string; value: string }> = [
    { label: 'Booking Reference', value: shortRef },
    { label: 'Current Status', value: params.status },
  ];
  if (params.branchName) rows.push({ label: 'Branch', value: params.branchName });
  if (params.workerName) rows.push({ label: 'Assigned Specialist', value: params.workerName });
  if (params.scheduledAt) {
    rows.push({ label: 'Scheduled Time', value: new Date(params.scheduledAt).toUTCString() });
  }
  if (params.reason) rows.push({ label: 'Operations Note', value: params.reason });

  const subject = `[SKAVIA #${shortRef}] ${heading}`;
  const html = buildBrandedServiceHtml({
    accentHex,
    eyebrow: 'SKAVIA Service Operations',
    heading,
    recipientName: params.recipientName,
    lead: `Your SKAVIA service booking (${shortRef}) has an operational status update.`,
    rows,
    footerNote: 'Open the SKAVIA mobile app to view full booking progress, chat, and receipts.',
  });
  const text = `SKAVIA Booking #${shortRef}: ${heading} (${params.status}). ${params.reason ?? ''}`.trim();

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: `booking_${params.action}`,
  });
}

export async function sendKycDecisionEmail(params: {
  to: string;
  workerName: string;
  verificationId: string;
  decision: 'Approved' | 'Rejected';
  documentType: string;
  reviewNotes: string;
}): Promise<EmailSendResult> {
  const approved = params.decision === 'Approved';
  const heading = approved
    ? 'Identity Verification Approved'
    : 'Identity Verification Requires Attention';
  const subject = `SKAVIA KYC Verification ${params.decision}`;
  const html = buildBrandedServiceHtml({
    accentHex: approved ? '#059669' : '#b91c1c',
    eyebrow: 'SKAVIA Trust & Safety',
    heading,
    recipientName: params.workerName,
    lead: approved
      ? 'Your specialist verification has been approved. You can now receive verified service assignments.'
      : 'Your verification submission could not be approved as submitted. Review the reviewer notes below.',
    rows: [
      { label: 'Decision', value: params.decision },
      { label: 'Document Type', value: params.documentType },
      { label: 'Reviewer Notes', value: params.reviewNotes },
    ],
    footerNote: 'Log into your SKAVIA specialist profile to view your verification badge or resubmit documents.',
  });
  const text = `SKAVIA KYC ${params.decision} (${params.documentType}): ${params.reviewNotes}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'kyc_decision',
    idempotencyKey: `kyc:${params.verificationId}:${params.decision}`,
  });
}

export async function sendDisputeResolutionEmail(params: {
  to: string;
  recipientName: string;
  disputeId: string;
  status: 'Resolved' | 'Dismissed';
  resolution: string;
  recommendedRefundAmount?: number;
}): Promise<EmailSendResult> {
  const shortRef = params.disputeId.slice(0, 8).toUpperCase();
  const rows: Array<{ label: string; value: string }> = [
    { label: 'Dispute Case', value: shortRef },
    { label: 'Outcome', value: params.status },
    { label: 'Resolution Summary', value: params.resolution },
  ];
  if (params.recommendedRefundAmount && params.recommendedRefundAmount > 0) {
    rows.push({
      label: 'Recommended Refund',
      value: `BDT ${params.recommendedRefundAmount.toFixed(2)} (subject to finance approval)`,
    });
  }

  const subject = `[Dispute #${shortRef}] SKAVIA Dispute ${params.status}`;
  const html = buildBrandedServiceHtml({
    accentHex: params.status === 'Resolved' ? '#059669' : '#475569',
    eyebrow: 'SKAVIA Dispute Resolution',
    heading: `Dispute Case ${params.status}`,
    recipientName: params.recipientName,
    lead: 'An administrator has recorded a formal decision on your SKAVIA dispute case.',
    rows,
    footerNote: 'Any approved refund is settled back to your original payment channel after finance maker-checker verification.',
  });
  const text = `SKAVIA Dispute #${shortRef} (${params.status}): ${params.resolution}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'dispute_resolution',
    idempotencyKey: `dispute:${params.disputeId}:${params.status}`,
  });
}

export async function sendPayoutDisbursedEmail(params: {
  to: string;
  workerName: string;
  payoutId: string;
  amountBdt: number;
  channel: string;
  destinationMasked: string;
  gatewayPayoutRef: string;
}): Promise<EmailSendResult> {
  const shortRef = params.payoutId.slice(0, 8).toUpperCase();
  const subject = `SKAVIA Payout Disbursed â€” BDT ${params.amountBdt.toFixed(2)}`;
  const html = buildBrandedServiceHtml({
    accentHex: '#059669',
    eyebrow: 'SKAVIA Specialist Earnings',
    heading: 'Payout Disbursed',
    recipientName: params.workerName,
    lead: 'Your approved withdrawal request has been disbursed.',
    rows: [
      { label: 'Payout Reference', value: shortRef },
      { label: 'Amount', value: `BDT ${params.amountBdt.toFixed(2)}` },
      { label: 'Channel', value: params.channel },
      { label: 'Destination', value: params.destinationMasked },
      { label: 'Settlement Reference', value: params.gatewayPayoutRef },
    ],
    footerNote: 'View your full earnings and payout history inside the SKAVIA specialist wallet.',
  });
  const text = `SKAVIA Payout Disbursed: BDT ${params.amountBdt.toFixed(2)} via ${params.channel} (${params.destinationMasked}). Ref: ${params.gatewayPayoutRef}.`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'payout_disbursed',
    idempotencyKey: `payout_disbursed:${params.payoutId}`,
  });
}

export async function sendFinancialDocumentEmail(params: {
  to: string;
  recipientName: string;
  documentNumber: string;
  documentTitle: string;
  totalBdt: number;
  currency?: string;
  verificationUrl?: string | null;
  pdfBuffer?: Buffer;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const cur = params.currency || 'BDT';
  const subject = `SKAVIA ${params.documentTitle} (${params.documentNumber})`;
  const html = buildBrandedServiceHtml({
    accentHex: '#0f172a',
    eyebrow: 'SKAVIA Official Financial Document',
    heading: params.documentTitle,
    recipientName: params.recipientName,
    lead: 'Please find your verified SKAVIA financial document details below and the official PDF attached.',
    rows: [
      { label: 'Document Number', value: params.documentNumber },
      { label: 'Total Verified Amount', value: `${cur} ${params.totalBdt.toFixed(2)}` },
      ...(params.verificationUrl ? [{ label: 'Verification URL', value: params.verificationUrl }] : []),
    ],
    footerNote: 'You can independently verify document authenticity anytime using the QR code or verification link.',
  });
  const text = `SKAVIA ${params.documentTitle} (${params.documentNumber}) — Total: ${cur} ${params.totalBdt.toFixed(2)}.${params.verificationUrl ? ` Verify: ${params.verificationUrl}` : ''}`;

  return sendTransactionalEmail({
    to: params.to,
    subject,
    html,
    text,
    templateKey: 'financial_document',
    idempotencyKey: params.idempotencyKey,
    attachments: params.pdfBuffer
      ? [{ filename: `${params.documentNumber}.pdf`, content: params.pdfBuffer, contentType: 'application/pdf' }]
      : undefined,
  });
}
