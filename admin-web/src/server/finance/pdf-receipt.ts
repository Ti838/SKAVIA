function escapePdfText(value: string): string {
  return value
    .replace(/[^\x20-\x7E]/g, ' ')
    .replaceAll('\\', '\\\\')
    .replaceAll('(', '\\(')
    .replaceAll(')', '\\)');
}

function buildSinglePagePdf(lines: Array<{ text: string; size?: number; bold?: boolean }>): Buffer {
  const ops: string[] = [];
  let y = 760;

  for (const line of lines) {
    const size = line.size ?? 10;
    const font = line.bold ? 'F2' : 'F1';
    ops.push(`BT /${font} ${size} Tf 50 ${y} Td (${escapePdfText(line.text)}) Tj ET`);
    y -= size + 7;
    if (y < 48) break;
  }

  const streamContent = ops.join('\n');
  const streamLen = Buffer.byteLength(streamContent, 'utf8');

  const objects = [
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>\nendobj\n',
    '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n',
    `6 0 obj\n<< /Length ${streamLen} >>\nstream\n${streamContent}\nendstream\nendobj\n`,
  ];

  const chunks: Buffer[] = [Buffer.from('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n', 'binary')];
  const offsets: number[] = [0];
  let cursor = chunks[0]!.length;

  for (const obj of objects) {
    offsets.push(cursor);
    const buf = Buffer.from(obj, 'utf8');
    chunks.push(buf);
    cursor += buf.length;
  }

  const xrefStart = cursor;
  const xrefRows = ['0000000000 65535 f '];
  for (let i = 1; i < offsets.length; i += 1) {
    xrefRows.push(`${String(offsets[i]).padStart(10, '0')} 00000 n `);
  }

  const trailer = [
    `xref`,
    `0 ${offsets.length}`,
    ...xrefRows,
    `trailer`,
    `<< /Size ${offsets.length} /Root 1 0 R >>`,
    `startxref`,
    `${xrefStart}`,
    `%%EOF\n`,
  ].join('\n');

  chunks.push(Buffer.from(trailer, 'utf8'));
  return Buffer.concat(chunks);
}

export function generatePaymentReceiptPdf(receipt: {
  receiptNumber: string;
  invoiceNumber?: string | null;
  customerName: string;
  customerEmail?: string | null;
  serviceRef?: string | null;
  amountBdt: number;
  currency: string;
  paymentMethod: string;
  gatewayTxId: string;
  status: string;
  paidAt: string;
}): Buffer {
  return buildSinglePagePdf([
    { text: 'SKAVIA — OFFICIAL PAYMENT RECEIPT', size: 16, bold: true },
    { text: 'Every Skill. Every Opportunity.', size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: `Receipt Number      : ${receipt.receiptNumber}`, size: 11, bold: true },
    { text: `Linked Invoice      : ${receipt.invoiceNumber || 'N/A'}`, size: 10 },
    { text: `Receipt Status      : ${receipt.status}`, size: 10, bold: true },
    { text: `Payment Timestamp   : ${new Date(receipt.paidAt).toUTCString()}`, size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: `Customer Name       : ${receipt.customerName}`, size: 10 },
    { text: `Customer Email      : ${receipt.customerEmail || 'On file'}`, size: 10 },
    { text: `Order / Project Ref : ${receipt.serviceRef || 'Marketplace Settlement'}`, size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    {
      text: `Verified Amount     : ${receipt.currency || 'BDT'} ${receipt.amountBdt.toFixed(2)}`,
      size: 12,
      bold: true,
    },
    { text: `Payment Method      : ${receipt.paymentMethod}`, size: 10 },
    { text: `Gateway Transaction : ${receipt.gatewayTxId}`, size: 10 },
    { text: `Customer Surcharge  : BDT 0.00 (0%)`, size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: 'Issued exclusively after verified payment confirmation on SKAVIA.', size: 9 },
  ]);
}

export function generateCreditNotePdf(note: {
  creditNoteNumber: string;
  customerName: string;
  paymentId: string;
  refundAmount: number;
  currency: string;
  gatewayRefundId: string | null;
  reason: string | null;
  issuedAt: string;
}): Buffer {
  return buildSinglePagePdf([
    { text: 'SKAVIA — OFFICIAL REFUND CREDIT NOTE', size: 16, bold: true },
    { text: 'Every Skill. Every Opportunity.', size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: `Credit Note Number  : ${note.creditNoteNumber}`, size: 11, bold: true },
    { text: `Issued At           : ${new Date(note.issuedAt).toUTCString()}`, size: 10 },
    { text: `Payment ID          : ${note.paymentId}`, size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: `Customer Name       : ${note.customerName}`, size: 10 },
    {
      text: `Refunded Amount     : ${note.currency || 'BDT'} ${note.refundAmount.toFixed(2)}`,
      size: 12,
      bold: true,
    },
    { text: `Gateway Refund Ref  : ${note.gatewayRefundId || 'Verified'}`, size: 10 },
    { text: `Reason              : ${note.reason || 'Approved refund settlement'}`, size: 10 },
    { text: '--------------------------------------------------------------------------', size: 10 },
    { text: 'Issued strictly upon confirmed SSLCommerz refund execution.', size: 9 },
  ]);
}
