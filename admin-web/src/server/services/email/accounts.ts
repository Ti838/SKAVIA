import { type EmailSendResult, sendTransactionalEmail } from './delivery';
import { escapeHtml } from './layout';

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
      <div style="background: #0134AB; color: #ffffff; padding: 24px 28px;">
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
          <a href="${escapeHtml(params.activationUrl)}" style="display: inline-block; background: #0134AB; color: #ffffff; text-decoration: none; font-weight: 600; padding: 12px 20px; border-radius: 8px;">Activate Admin Account</a>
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
          <a href="${escapeHtml(params.activationUrl)}" style="display: inline-block; background: #0134AB; color: #ffffff; text-decoration: none; font-weight: 600; padding: 12px 20px; border-radius: 8px;">Complete Staff Onboarding</a>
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

export async function sendRecruitmentUpdateEmail(params: {
  to: string;
  applicantName: string;
  jobTitle: string;
  status: string;
  message: string;
  idempotencyKey?: string;
}): Promise<EmailSendResult> {
  const subject = `SKAVIA Careers Update — ${params.jobTitle} (${params.status})`;
  const html = `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;">
      <h2 style="margin-top: 0; color: #0134AB;">SKAVIA Recruitment Update</h2>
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
      <div style="background: #0134AB; color: #ffffff; padding: 20px 24px;">
        <h1 style="margin: 0; font-size: 18px;">SKAVIA Verification</h1>
        <p style="margin: 4px 0 0; font-size: 12px; color: #cbd5e1;">One-Time Passcode (OTP)</p>
      </div>
      <div style="padding: 24px; color: #0f172a; line-height: 1.6;">
        <p style="margin-top: 0;">Hello <strong>${escapeHtml(recipientName)}</strong>,</p>
        ${phoneLine}
        <p>Use the 6-digit verification code below to complete your sign-in:</p>
        <div style="background: #f8fafc; border: 1px solid #cbd5e1; border-radius: 10px; padding: 16px; margin: 18px 0; text-align: center;">
          <span style="font-size: 30px; font-weight: 800; letter-spacing: 6px; color: #0134AB;">${escapeHtml(params.otp)}</span>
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
    '— SKAVIA Security Team',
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
