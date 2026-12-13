/** Canonical SKAVIA Financial & Database Constants aligned with Migration 20261213000001. */

export const CHART_OF_ACCOUNTS = [
  { code: '1010', name: 'Gateway Clearing Receivable (SSLCommerz / MFS)', type: 'Asset', normalBalance: 'Debit' },
  { code: '1020', name: 'Platform Operating Cash & Bank', type: 'Asset', normalBalance: 'Debit' },
  { code: '1030', name: 'Worker Cash Commission & Recovery Receivable', type: 'Asset', normalBalance: 'Debit' },
  { code: '2010', name: 'Customer Escrow Liability', type: 'Liability', normalBalance: 'Credit' },
  { code: '2020', name: 'Worker Earnings Payable', type: 'Liability', normalBalance: 'Credit' },
  { code: '2030', name: 'Tax & VAT Payable', type: 'Liability', normalBalance: 'Credit' },
  { code: '2040', name: 'Pending Refunds Payable', type: 'Liability', normalBalance: 'Credit' },
  { code: '4010', name: 'Platform Commission Revenue', type: 'Revenue', normalBalance: 'Credit' },
  { code: '4020', name: 'Adjustment & Miscellaneous Fee Revenue', type: 'Revenue', normalBalance: 'Credit' },
  { code: '5010', name: 'Payment Gateway Charges Expense', type: 'Expense', normalBalance: 'Debit' },
  { code: '5020', name: 'Operating & Administrative Expenses', type: 'Expense', normalBalance: 'Debit' },
  { code: '5030', name: 'Refund Absorption & Write-off Expense', type: 'Expense', normalBalance: 'Debit' },
] as const;

export const FINANCIAL_DOCUMENT_TYPES = [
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
] as const;

export type FinancialDocumentType = (typeof FINANCIAL_DOCUMENT_TYPES)[number];

export const FINANCIAL_DOCUMENT_PREFIXES: Record<FinancialDocumentType, string> = {
  payment_receipt: 'SKV-RCP',
  service_invoice: 'SKV-INV',
  milestone_invoice: 'SKV-MIL',
  quotation: 'SKV-QTN',
  agreement_summary: 'SKV-AGR',
  refund_credit_note: 'SKV-CRN',
  payout_receipt: 'SKV-PAY',
  expense_voucher: 'SKV-EXP',
  earnings_statement: 'SKV-ERN',
  branch_statement: 'SKV-BRS',
};

export const EXPENSE_CATEGORIES = [
  'Operations',
  'Support',
  'GatewayFee',
  'Marketing',
  'Infrastructure',
  'StaffPayroll',
  'RefundAbsorption',
  'OfficeSupplies',
  'Other',
] as const;

export type ExpenseCategory = (typeof EXPENSE_CATEGORIES)[number];
