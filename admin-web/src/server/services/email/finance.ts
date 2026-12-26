import { type EmailSendResult, sendTransactionalEmail } from './delivery';
import { escapeHtml, buildBrandedServiceHtml } from './layout';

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
      <h2 style="margin-top: 0; color: #0134AB;">Official Payment Receipt</h2>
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
  const subject = `SKAVIA Payout Disbursed — BDT ${params.amountBdt.toFixed(2)}`;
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
