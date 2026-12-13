import QRCode from 'qrcode';

export type FinancialPdfDocumentType =
  | 'payment_receipt'
  | 'service_invoice'
  | 'milestone_invoice'
  | 'quotation'
  | 'agreement_summary'
  | 'refund_credit_note'
  | 'payout_receipt'
  | 'expense_voucher'
  | 'earnings_statement'
  | 'branch_statement';

export interface FinancialPdfLineItem {
  description: string;
  quantity?: number;
  unitPriceBdt?: number;
  lineTotalBdt: number;
}

export interface FinancialDocumentPdfInput {
  documentNumber: string;
  documentType: FinancialPdfDocumentType;
  status: string;
  issuedAt: string;
  currency?: string;
  title?: string;
  branchName?: string | null;
  ownerName: string;
  counterpartyName?: string | null;
  paymentMethod?: string | null;
  externalRef?: string | null;
  subtotalBdt: number;
  platformFeeBdt?: number;
  taxBdt?: number;
  discountBdt?: number;
  totalBdt: number;
  notes?: string | null;
  verificationUrl?: string | null;
  lineItems?: FinancialPdfLineItem[];
  layout?: 'a4' | 'thermal80';
}

const DOC_TYPE_TITLES: Record<FinancialPdfDocumentType, string> = {
  payment_receipt: 'OFFICIAL PAYMENT RECEIPT',
  service_invoice: 'OFFICIAL SERVICE INVOICE',
  milestone_invoice: 'PROJECT MILESTONE INVOICE',
  quotation: 'SERVICE QUOTATION / ESTIMATE',
  agreement_summary: 'ESCROW AGREEMENT SUMMARY',
  refund_credit_note: 'OFFICIAL REFUND CREDIT NOTE',
  payout_receipt: 'SPECIALIST PAYOUT VOUCHER',
  expense_voucher: 'OPERATIONAL EXPENSE VOUCHER',
  earnings_statement: 'WORKER EARNINGS STATEMENT',
  branch_statement: 'BRANCH FINANCIAL STATEMENT',
};

function sanitizePdfAscii(value: string): string {
  return value
    .replaceAll('\u09F3', 'BDT ')
    .replace(/[\r\n]+/g, ' ')
    .replace(/[^\x20-\x7E]/g, ' ')
    .replace(/\\/g, '\\\\')
    .replace(/\(/g, '\\(')
    .replace(/\)/g, '\\)');
}

function wrapText(text: string, maxChars: number): string[] {
  const clean = text.trim();
  if (!clean) return [''];
  const words = clean.split(/\s+/);
  const lines: string[] = [];
  let current = '';
  for (const word of words) {
    if (!current) {
      current = word.slice(0, maxChars);
    } else if (current.length + 1 + word.length <= maxChars) {
      current = `${current} ${word}`;
    } else {
      lines.push(current);
      current = word.slice(0, maxChars);
    }
  }
  if (current) lines.push(current);
  return lines;
}

function buildQrPdfCommands(url: string, originX: number, originY: number, boxSize: number): string[] {
  try {
    const qr = QRCode.create(url, { errorCorrectionLevel: 'M' });
    const count = qr.modules.size;
    if (!count || count <= 0) return [];
    const cell = boxSize / count;
    const cmds: string[] = ['q', '0.06 0.09 0.16 rg'];
    for (let r = 0; r < count; r += 1) {
      for (let c = 0; c < count; c += 1) {
        if (qr.modules.get(r, c)) {
          const x = originX + c * cell;
          const y = originY + (count - 1 - r) * cell;
          cmds.push(`${x.toFixed(2)} ${y.toFixed(2)} ${cell.toFixed(2)} ${cell.toFixed(2)} re f`);
        }
      }
    }
    cmds.push('Q');
    return cmds;
  } catch {
    return [];
  }
}

export function buildPdfDocument(streams: string[], width = 595, height = 842): Buffer {
  const objects: string[] = [
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    `2 0 obj\n<< /Type /Pages /Kids [${streams.map((_, idx) => `${4 + idx * 2} 0 R`).join(' ')}] /Count ${streams.length} >>\nendobj\n`,
    '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
  ];

  let nextObj = 4;
  // Font bold object sits at obj 4, pages start at 5 if multi-page; simpler: put Bold at 4 and pages from 5.
  objects[1] = `2 0 obj\n<< /Type /Pages /Kids [${streams.map((_, idx) => `${5 + idx * 2} 0 R`).join(' ')}] /Count ${streams.length} >>\nendobj\n`;
  objects.push('4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n');
  nextObj = 5;

  for (const stream of streams) {
    const pageObj = nextObj;
    const contentObj = nextObj + 1;
    nextObj += 2;
    objects.push(
      `${pageObj} 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${width} ${height}] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${contentObj} 0 R >>\nendobj\n`
    );
    const len = Buffer.byteLength(stream, 'utf8');
    objects.push(`${contentObj} 0 obj\n<< /Length ${len} >>\nstream\n${stream}\nendstream\nendobj\n`);
  }

  let body = '%PDF-1.4\n';
  const offsets: number[] = [0];
  for (const obj of objects) {
    offsets.push(Buffer.byteLength(body, 'utf8'));
    body += obj;
  }
  const xrefStart = Buffer.byteLength(body, 'utf8');
  body += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  for (let i = 1; i < offsets.length; i += 1) {
    body += `${String(offsets[i]).padStart(10, '0')} 00000 n \n`;
  }
  body += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefStart}\n%%EOF\n`;
  return Buffer.from(body, 'utf8');
}

export function generateFinancialDocumentPdf(input: FinancialDocumentPdfInput): Buffer {
  const isThermal = input.layout === 'thermal80';
  const width = isThermal ? 226 : 595;
  const height = isThermal ? 640 : 842;
  const margin = isThermal ? 14 : 44;
  const maxChars = isThermal ? 34 : 84;
  const cur = input.currency || 'BDT';
  const docTitle = input.title || DOC_TYPE_TITLES[input.documentType] || 'FINANCIAL DOCUMENT';
  const cmds: string[] = [];

  // Dark SKAVIA header band
  const bandHeight = isThermal ? 48 : 66;
  cmds.push('q', '0.07 0.11 0.19 rg', `0 ${height - bandHeight} ${width} ${bandHeight} re f`, 'Q');
  cmds.push(
    'BT',
    '1 1 1 rg',
    `/F2 ${isThermal ? 12 : 16} Tf ${margin} ${height - (isThermal ? 20 : 28)} Td (${sanitizePdfAscii('SKAVIA')}) Tj`,
    `/F1 ${isThermal ? 7 : 9} Tf 0 ${isThermal ? -12 : -15} Td (${sanitizePdfAscii(docTitle)}) Tj`,
    'ET'
  );

  let y = height - bandHeight - (isThermal ? 18 : 26);
  const drawText = (text: string, size: number, bold = false, x = margin) => {
    cmds.push(
      'BT',
      '0.07 0.10 0.16 rg',
      `/${bold ? 'F2' : 'F1'} ${size} Tf ${x} ${y} Td (${sanitizePdfAscii(text)}) Tj`,
      'ET'
    );
    y -= size + (isThermal ? 4 : 6);
  };
  const drawRule = () => {
    cmds.push('q', '0.85 0.88 0.92 RG', '0.75 w', `${margin} ${y + 3} m ${width - margin} ${y + 3} l S`, 'Q');
    y -= isThermal ? 8 : 12;
  };

  drawText(`Document No: ${input.documentNumber}`, isThermal ? 9 : 12, true);
  drawText(`Status: ${input.status}   |   Issued: ${new Date(input.issuedAt).toISOString().slice(0, 19).replace('T', ' ')} UTC`, isThermal ? 7.5 : 9.5);
  if (input.branchName) drawText(`Branch Scope: ${input.branchName}`, isThermal ? 7.5 : 9.5);
  drawRule();

  drawText(`Primary Party: ${input.ownerName}`, isThermal ? 8 : 10, true);
  if (input.counterpartyName) drawText(`Counterparty: ${input.counterpartyName}`, isThermal ? 7.5 : 9.5);
  if (input.paymentMethod) drawText(`Payment Rail: ${input.paymentMethod}`, isThermal ? 7.5 : 9.5);
  if (input.externalRef) drawText(`Reference: ${input.externalRef}`, isThermal ? 7.5 : 9.5);
  drawRule();

  const items = input.lineItems && input.lineItems.length > 0
    ? input.lineItems
    : [{ description: docTitle, quantity: 1, unitPriceBdt: input.totalBdt, lineTotalBdt: input.totalBdt }];

  drawText('Line Items', isThermal ? 8.5 : 10.5, true);
  for (const item of items.slice(0, 14)) {
    const qtyLabel = item.quantity !== undefined ? ` x${item.quantity}` : '';
    for (const wrapped of wrapText(`${item.description}${qtyLabel}`, maxChars - 16)) {
      drawText(`${wrapped}`, isThermal ? 7.5 : 9.5);
    }
    drawText(`Amount: ${cur} ${item.lineTotalBdt.toFixed(2)}`, isThermal ? 7.5 : 9.5, true);
  }
  drawRule();

  drawText(`Subtotal             : ${cur} ${input.subtotalBdt.toFixed(2)}`, isThermal ? 8 : 10);
  if ((input.platformFeeBdt ?? 0) > 0) {
    drawText(`SKAVIA Platform Fee  : ${cur} ${(input.platformFeeBdt ?? 0).toFixed(2)}`, isThermal ? 8 : 10);
  }
  if ((input.discountBdt ?? 0) > 0) {
    drawText(`Discount / Offset    : -${cur} ${(input.discountBdt ?? 0).toFixed(2)}`, isThermal ? 8 : 10);
  }
  const taxVal = input.taxBdt ?? 0;
  drawText(`VAT / Tax            : ${cur} ${taxVal.toFixed(2)}${taxVal === 0 ? ' (Tax Reg. Unconfigured)' : ''}`, isThermal ? 7.5 : 9.5);
  drawText(`Total Verified       : ${cur} ${input.totalBdt.toFixed(2)}`, isThermal ? 10 : 12.5, true);

  if (input.notes) {
    drawRule();
    for (const line of wrapText(`Notes: ${input.notes}`, maxChars).slice(0, 4)) {
      drawText(line, isThermal ? 7 : 9);
    }
  }

  if (input.verificationUrl && y > 96) {
    const qrSize = isThermal ? 64 : 74;
    const qrX = width - margin - qrSize;
    const qrY = 28;
    cmds.push(...buildQrPdfCommands(input.verificationUrl, qrX, qrY, qrSize));
    cmds.push(
      'BT',
      '0.35 0.40 0.48 rg',
      `/F1 ${isThermal ? 6.5 : 8} Tf ${margin} ${qrY + 28} Td (${sanitizePdfAscii('Scan QR or open link to verify authenticity (non-PII):')}) Tj`,
      `0 -12 Td (${sanitizePdfAscii(input.verificationUrl.slice(0, 74))}) Tj`,
      'ET'
    );
  } else {
    cmds.push(
      'BT',
      '0.35 0.40 0.48 rg',
      `/F1 8 Tf ${margin} 28 Td (${sanitizePdfAscii('Issued by SKAVIA authoritative ledger. Keep for official financial records.')}) Tj`,
      'ET'
    );
  }

  return buildPdfDocument([cmds.join('\n')], width, height);
}

export function generatePaymentReceiptPdf(receipt: {
  receiptNumber: string;
  invoiceNumber?: string | null;
  customerName: string;
  customerEmail?: string | null;
  serviceRef?: string | null;
  paymentId?: string;
  amountBdt: number;
  currency: string;
  paymentMethod: string;
  gatewayTxId: string;
  status: string;
  paidAt: string;
}): Buffer {
  const descRef = receipt.serviceRef || (receipt.paymentId ? receipt.paymentId.slice(0, 8) : receipt.receiptNumber);
  return generateFinancialDocumentPdf({
    documentNumber: receipt.receiptNumber,
    documentType: 'payment_receipt',
    status: receipt.status,
    issuedAt: receipt.paidAt,
    currency: receipt.currency || 'BDT',
    ownerName: receipt.customerName,
    counterpartyName: receipt.customerEmail || undefined,
    paymentMethod: receipt.paymentMethod,
    externalRef: `${receipt.invoiceNumber ? `Invoice ${receipt.invoiceNumber} | ` : ''}Tx ${receipt.gatewayTxId}`,
    subtotalBdt: receipt.amountBdt,
    taxBdt: 0,
    totalBdt: receipt.amountBdt,
    verificationUrl: `https://skavia-bd.vercel.app/verify/${encodeURIComponent(receipt.receiptNumber)}`,
    lineItems: [
      {
        description: `Verified Escrow Payment (${descRef})`,
        quantity: 1,
        unitPriceBdt: receipt.amountBdt,
        lineTotalBdt: receipt.amountBdt,
      },
    ],
  });
}

export function generateCreditNotePdf(note: {
  creditNoteNumber: string;
  customerName: string;
  customerEmail?: string | null;
  paymentId: string;
  refundAmount: number;
  currency: string;
  gatewayRefundId: string | null;
  reason: string | null;
  issuedAt: string;
}): Buffer {
  return generateFinancialDocumentPdf({
    documentNumber: note.creditNoteNumber,
    documentType: 'refund_credit_note',
    status: 'Issued',
    issuedAt: note.issuedAt,
    currency: note.currency || 'BDT',
    ownerName: note.customerName,
    paymentMethod: 'SSLCommerz Refund',
    externalRef: note.gatewayRefundId || note.paymentId.slice(0, 8),
    subtotalBdt: note.refundAmount,
    taxBdt: 0,
    totalBdt: note.refundAmount,
    notes: note.reason || 'Approved refund settlement',
    verificationUrl: `https://skavia-bd.vercel.app/verify/${encodeURIComponent(note.creditNoteNumber)}`,
    lineItems: [
      {
        description: `Approved Proportional Refund (Payment ${note.paymentId.slice(0, 8)})`,
        quantity: 1,
        unitPriceBdt: note.refundAmount,
        lineTotalBdt: note.refundAmount,
      },
    ],
  });
}


