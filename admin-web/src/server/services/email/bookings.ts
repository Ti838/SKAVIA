import { type EmailSendResult, sendTransactionalEmail } from './delivery';
import { escapeHtml, buildBrandedServiceHtml } from './layout';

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
      <h2 style="margin-top: 0; color: #0134AB;">Support Ticket ${escapeHtml(params.ticketNumber)}</h2>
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
        : '#0134AB';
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
