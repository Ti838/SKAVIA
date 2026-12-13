import { describe, expect, it } from 'vitest';
import {
  generateCreditNotePdf,
  generateFinancialDocumentPdf,
  generatePaymentReceiptPdf,
  type FinancialPdfDocumentType,
} from '@/server/finance/pdf-receipt';

const ALL_TYPES: FinancialPdfDocumentType[] = [
  'payment_receipt',
  'service_invoice',
  'milestone_invoice',
  'quotation',
  'agreement_summary',
  'refund_credit_note',
  'payout_receipt',
  'expense_voucher',
  'earnings_statement',
  'branch_statement',
];

describe('financial-document-pdf', () => {
  it('renders valid A4 and 80mm thermal PDFs with embedded vector QR across all document types', () => {
    for (const documentType of ALL_TYPES) {
      const buf = generateFinancialDocumentPdf({
        documentNumber: `SKV-TST-2026-000001`,
        documentType,
        status: 'Paid',
        issuedAt: '2026-12-13T12:00:00.000Z',
        currency: 'BDT',
        branchName: 'SKAVIA Technical',
        ownerName: 'Test Party',
        subtotalBdt: 850,
        platformFeeBdt: 150,
        taxBdt: 0,
        totalBdt: 1000,
        verificationUrl: 'https://skavia-bd.vercel.app/verify/SKV-TST-2026-000001',
        layout: 'a4',
      });
      const text = buf.toString('utf8');
      expect(text.startsWith('%PDF-1.4')).toBe(true);
      expect(text.trimEnd().endsWith('%%EOF')).toBe(true);
      expect(text).toContain('MediaBox [0 0 595 842]');
      expect(text).toContain('Tax Reg. Unconfigured');
      expect(text).toContain(' re f');
    }

    const thermal = generateFinancialDocumentPdf({
      documentNumber: 'SKV-RCP-2026-000099',
      documentType: 'payment_receipt',
      status: 'Paid',
      issuedAt: '2026-12-13T12:00:00.000Z',
      ownerName: 'Cash Receipt Customer',
      subtotalBdt: 500,
      totalBdt: 500,
      layout: 'thermal80',
    });
    expect(thermal.toString('utf8')).toContain('MediaBox [0 0 226 640]');
  });

  it('keeps legacy receipt and credit note PDF wrappers working cleanly', () => {
    const rcp = generatePaymentReceiptPdf({
      receiptNumber: 'SKV-RCP-2026-000001',
      invoiceNumber: 'SKV-INV-2026-000001',
      customerName: 'Amina Rahman',
      paymentId: '11111111-1111-4111-8111-111111111111',
      amountBdt: 1500,
      currency: 'BDT',
      paymentMethod: 'bKash',
      gatewayTxId: 'TXN123',
      status: 'Paid',
      paidAt: '2026-12-13T10:00:00.000Z',
    });
    expect(rcp.toString('utf8')).toContain('SKV-RCP-2026-000001');

    const crn = generateCreditNotePdf({
      creditNoteNumber: 'SKV-CRN-2026-000001',
      customerName: 'Amina Rahman',
      paymentId: '11111111-1111-4111-8111-111111111111',
      refundAmount: 500,
      currency: 'BDT',
      gatewayRefundId: 'REF123',
      reason: 'Scope reduced',
      issuedAt: '2026-12-13T11:00:00.000Z',
    });
    expect(crn.toString('utf8')).toContain('SKV-CRN-2026-000001');
  });
});
