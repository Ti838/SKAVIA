'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  CheckCircle2,
  Copy,
  Download,
  ExternalLink,
  FileText,
  Mail,
  Plus,
  Printer,
  Receipt,
  Scale,
} from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { PermissionKey } from '@/lib/contracts';
import { formatBdt, formatDateTime } from '@/lib/formatters';

interface AccountingOverview {
  trialBalance: Array<{
    account_code: string;
    account_name: string;
    account_type: string;
    normal_balance: string;
    debit_bdt: number;
    credit_bdt: number;
    net_balance_bdt: number;
  }>;
  totalDebitsBdt: number;
  totalCreditsBdt: number;
  isBalanced: boolean;
  profitAndLoss: {
    commissionRevenueBdt: number;
    adjustmentRevenueBdt: number;
    totalRevenueBdt: number;
    gatewayFeeExpenseBdt: number;
    operatingExpenseBdt: number;
    refundAbsorptionExpenseBdt: number;
    totalExpensesBdt: number;
    netOperatingSurplusBdt: number;
  };
  balanceSheet: {
    totalAssetsBdt: number;
    totalLiabilitiesBdt: number;
    netRetainedSurplusBdt: number;
    balancedDeltaBdt: number;
  };
  recentJournalEntries: Array<{
    journal_entry_id: string;
    entry_number: string;
    entry_date: string;
    source_type: string;
    description: string;
    total_debit_bdt: number;
    total_credit_bdt: number;
  }>;
  taxConfigurations: Array<{
    tax_config_id: string;
    tax_code: string;
    tax_name: string;
    rate_percent: number;
    applies_to: string;
    tax_registration_number: string | null;
    is_active: boolean;
  }>;
}

interface ExpenseRow {
  expense_id: string;
  expense_number: string;
  branch_id: string | null;
  category: string;
  vendor_name: string;
  description: string;
  amount_bdt: number;
  tax_bdt: number;
  total_bdt: number;
  payment_method: string;
  external_reference: string | null;
  status: string;
  submitted_by: string;
  incurred_at: string;
}

interface FinancialDocumentRow {
  document_id: string;
  document_number: string;
  document_type: string;
  status: string;
  total_bdt: number;
  currency: string;
  issued_at: string;
  payload_snapshot: Record<string, unknown>;
}

export function FinancialEcosystemPanel({
  selectedBranchId,
  currentUserId,
  effectivePermissions,
}: {
  selectedBranchId: string | null;
  currentUserId: string;
  effectivePermissions: readonly PermissionKey[];
}) {
  const [activeTab, setActiveTab] = useState<'documents' | 'expenses' | 'accounting'>('documents');
  const [accounting, setAccounting] = useState<AccountingOverview | null>(null);
  const [expenses, setExpenses] = useState<ExpenseRow[]>([]);
  const [documents, setDocuments] = useState<FinancialDocumentRow[]>([]);
  const [docTypeFilter, setDocTypeFilter] = useState<string>('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  // Expense form
  const [expCategory, setExpCategory] = useState('Operations');
  const [expVendor, setExpVendor] = useState('');
  const [expDesc, setExpDesc] = useState('');
  const [expAmount, setExpAmount] = useState('');
  const [expMethod, setExpMethod] = useState('BankTransfer');
  const [expRefById, setExpRefById] = useState<Record<string, string>>({});

  // Custom document issue form
  const [newDocType, setNewDocType] = useState<'quotation' | 'agreement_summary' | 'earnings_statement' | 'branch_statement'>('quotation');
  const [newDocOwner, setNewDocOwner] = useState('');
  const [newDocItemDesc, setNewDocItemDesc] = useState('');
  const [newDocAmount, setNewDocAmount] = useState('');

  // Email document modal state
  const [emailDocId, setEmailDocId] = useState<string | null>(null);
  const [emailTo, setEmailTo] = useState('');
  const [emailName, setEmailName] = useState('');

  const canSubmitExpense = effectivePermissions.includes('payout.request');
  const canApproveExpense = effectivePermissions.includes('payout.approve');
  const canIssueDoc = effectivePermissions.includes('report.view');

  const loadAll = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
      const docQs = new URLSearchParams();
      if (selectedBranchId) docQs.set('branchId', selectedBranchId);
      if (docTypeFilter) docQs.set('documentType', docTypeFilter);
      const docQueryStr = docQs.toString() ? `?${docQs.toString()}` : '';

      const [accRes, expRes, docRes] = await Promise.all([
        apiFetch<{ accounting: AccountingOverview }>(`/api/admin/finance/accounting${qs}`),
        apiFetch<{ expenses: ExpenseRow[] }>(`/api/admin/finance/expenses${qs}`),
        apiFetch<{ documents: FinancialDocumentRow[] }>(`/api/admin/finance/documents${docQueryStr}`),
      ]);
      setAccounting(accRes.accounting);
      setExpenses(expRes.expenses);
      setDocuments(docRes.documents);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading accounting and financial documents.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, docTypeFilter]);

  useEffect(() => {
    void loadAll();
  }, [loadAll]);

  async function handleSubmitExpense(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      await apiFetch('/api/admin/finance/expenses', {
        method: 'POST',
        body: JSON.stringify({
          branchId: selectedBranchId || null,
          category: expCategory,
          vendorName: expVendor.trim(),
          description: expDesc.trim(),
          amountBdt: Number(expAmount),
          paymentMethod: expMethod,
          idempotencyKey: `exp-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
        }),
      });
      setExpVendor('');
      setExpDesc('');
      setExpAmount('');
      setNotice('Expense submitted for Maker-Checker approval.');
      await loadAll();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed submitting expense.');
    } finally {
      setBusy(false);
    }
  }

  async function handleExpenseAction(expenseId: string, action: 'approve' | 'reject' | 'mark_paid') {
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      await apiFetch(`/api/admin/finance/expenses/${expenseId}/action`, {
        method: 'POST',
        body: JSON.stringify({
          action,
          externalReference: expRefById[expenseId]?.trim() || undefined,
          notes: action === 'reject' ? 'Rejected during finance review' : undefined,
        }),
      });
      setNotice(`Expense ${action.replace('_', ' ')} recorded.`);
      await loadAll();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Expense transition failed.');
    } finally {
      setBusy(false);
    }
  }

  async function handleIssueDocument(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const amt = Number(newDocAmount);
      const res = await apiFetch<{ document: FinancialDocumentRow }>('/api/admin/finance/documents', {
        method: 'POST',
        body: JSON.stringify({
          documentType: newDocType,
          branchId: selectedBranchId || null,
          ownerName: newDocOwner.trim(),
          subtotalBdt: amt,
          totalBdt: amt,
          lineItems: [{ description: newDocItemDesc.trim(), quantity: 1, unitPriceBdt: amt, lineTotalBdt: amt }],
        }),
      });
      setNewDocOwner('');
      setNewDocItemDesc('');
      setNewDocAmount('');
      setNotice(`Issued official document ${res.document.document_number}.`);
      await loadAll();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed issuing financial document.');
    } finally {
      setBusy(false);
    }
  }

  async function handleSendEmailDoc(e: React.FormEvent) {
    e.preventDefault();
    if (!emailDocId) return;
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      await apiFetch(`/api/admin/finance/documents/${emailDocId}`, {
        method: 'POST',
        body: JSON.stringify({ action: 'email', recipientEmail: emailTo.trim(), recipientName: emailName.trim() }),
      });
      setEmailDocId(null);
      setEmailTo('');
      setEmailName('');
      setNotice('Official PDF document queued for email delivery.');
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed sending document email.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <section
      className="rounded-2xl border p-5 space-y-4"
      style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
    >
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="text-base font-semibold flex items-center gap-2">
            <Scale className="h-4 w-4" />
            Financial Ecosystem, Ledger &amp; Document Center
          </h2>
          <p className="text-xs mt-0.5" style={{ color: 'var(--text-secondary)' }}>
            Double-entry general ledger, branch-scoped expenses, and QR-verified A4/Thermal SKAVIA documents.
          </p>
        </div>

        <div className="flex flex-wrap gap-1.5">
          {([
            ['documents', 'Documents Center', FileText],
            ['expenses', 'Expense Lifecycle', Receipt],
            ['accounting', 'General Ledger & P&L', Scale],
          ] as const).map(([key, label, Icon]) => (
            <button
              key={key}
              type="button"
              onClick={() => setActiveTab(key)}
              className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold transition"
              style={{
                borderColor: activeTab === key ? 'var(--brand-primary)' : 'var(--border-subtle)',
                backgroundColor: activeTab === key ? 'var(--brand-primary)' : 'transparent',
                color: activeTab === key ? 'var(--on-brand-primary)' : 'var(--text-primary)',
              }}
            >
              <Icon className="h-3.5 w-3.5" />
              {label}
            </button>
          ))}
        </div>
      </div>

      {error && (
        <div className="rounded-lg border px-3 py-2 text-xs" style={{ borderColor: 'var(--border-danger)', color: 'var(--text-danger)' }}>
          {error}
        </div>
      )}
      {notice && (
        <div className="rounded-lg border px-3 py-2 text-xs text-emerald-700 bg-emerald-50 border-emerald-200">
          {notice}
        </div>
      )}

      {loading ? (
        <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Loading general ledger and documents...</p>
      ) : activeTab === 'documents' ? (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <select
              value={docTypeFilter}
              onChange={(e) => setDocTypeFilter(e.target.value)}
              className="rounded-lg border px-3 py-1.5 text-xs"
              style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
            >
              <option value="">All Document Types</option>
              <option value="payment_receipt">Payment Receipts (SKV-RCP)</option>
              <option value="service_invoice">Service Invoices (SKV-INV)</option>
              <option value="milestone_invoice">Milestone Invoices (SKV-MIL)</option>
              <option value="refund_credit_note">Credit Notes (SKV-CRN)</option>
              <option value="payout_receipt">Payout Vouchers (SKV-PAY)</option>
              <option value="expense_voucher">Expense Vouchers (SKV-EXP)</option>
              <option value="quotation">Quotations (SKV-QTN)</option>
              <option value="agreement_summary">Agreement Summaries (SKV-AGR)</option>
              <option value="earnings_statement">Earnings Statements (SKV-ERN)</option>
              <option value="branch_statement">Branch Statements (SKV-BRS)</option>
            </select>
          </div>

          {canIssueDoc && (
            <form onSubmit={(e) => void handleIssueDocument(e)} className="grid grid-cols-1 md:grid-cols-5 gap-2 rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <select
                value={newDocType}
                onChange={(e) => setNewDocType(e.target.value as typeof newDocType)}
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              >
                <option value="quotation">Quotation (SKV-QTN)</option>
                <option value="agreement_summary">Agreement Summary (SKV-AGR)</option>
                <option value="earnings_statement">Earnings Statement (SKV-ERN)</option>
                <option value="branch_statement">Branch Statement (SKV-BRS)</option>
              </select>
              <input
                value={newDocOwner}
                onChange={(e) => setNewDocOwner(e.target.value)}
                required
                placeholder="Party / Client Name"
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              />
              <input
                value={newDocItemDesc}
                onChange={(e) => setNewDocItemDesc(e.target.value)}
                required
                placeholder="Line item description"
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              />
              <input
                type="number"
                step="0.01"
                min="1"
                value={newDocAmount}
                onChange={(e) => setNewDocAmount(e.target.value)}
                required
                placeholder="Amount (BDT)"
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              />
              <button
                type="submit"
                disabled={busy}
                className="inline-flex items-center justify-center gap-1 rounded-lg px-3 py-1.5 text-xs font-semibold text-white"
                style={{ backgroundColor: 'var(--brand-primary)' }}
              >
                <Plus className="h-3.5 w-3.5" />
                Issue Document
              </button>
            </form>
          )}

          {emailDocId && (
            <form onSubmit={(e) => void handleSendEmailDoc(e)} className="grid grid-cols-1 md:grid-cols-4 gap-2 rounded-lg border p-3 bg-[var(--bg-surface-subtle)]" style={{ borderColor: 'var(--border-subtle)' }}>
              <input
                type="email"
                required
                value={emailTo}
                onChange={(e) => setEmailTo(e.target.value)}
                placeholder="Recipient email"
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              />
              <input
                required
                value={emailName}
                onChange={(e) => setEmailName(e.target.value)}
                placeholder="Recipient full name"
                className="rounded-lg border px-2.5 py-1.5 text-xs"
                style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
              />
              <button type="submit" disabled={busy} className="rounded-lg px-3 py-1.5 text-xs font-semibold text-white" style={{ backgroundColor: 'var(--brand-primary)' }}>
                Send PDF Email
              </button>
              <button type="button" onClick={() => setEmailDocId(null)} className="rounded-lg border px-3 py-1.5 text-xs">
                Cancel
              </button>
            </form>
          )}

          {documents.length === 0 ? (
            <p className="text-xs py-4" style={{ color: 'var(--text-muted)' }}>
              No official financial documents recorded yet. Verified payments, refunds, payouts, and paid expenses automatically generate QR-verifiable SKAVIA documents here.
            </p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-xs">
                <thead>
                  <tr className="border-b text-left" style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}>
                    <th className="py-2 pr-3">Doc #</th>
                    <th className="py-2 pr-3">Type</th>
                    <th className="py-2 pr-3">Status</th>
                    <th className="py-2 pr-3 text-right">Total</th>
                    <th className="py-2 pr-3">Issued</th>
                    <th className="py-2 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
                  {documents.map((doc) => (
                    <tr key={doc.document_id}>
                      <td className="py-2.5 pr-3 font-mono-code font-semibold">{doc.document_number}</td>
                      <td className="py-2.5 pr-3 capitalize">{doc.document_type.replace(/_/g, ' ')}</td>
                      <td className="py-2.5 pr-3">{doc.status}</td>
                      <td className="py-2.5 pr-3 text-right font-semibold">{formatBdt(doc.total_bdt)}</td>
                      <td className="py-2.5 pr-3">{formatDateTime(doc.issued_at)}</td>
                      <td className="py-2.5 text-right space-x-1.5 whitespace-nowrap">
                        <a href={`/api/admin/finance/documents/${doc.document_id}?layout=a4`} className="inline-flex items-center gap-1 rounded border px-2 py-1 hover:bg-[var(--bg-surface-subtle)]" title="Download A4 PDF">
                          <Download className="h-3 w-3" /> A4
                        </a>
                        <a href={`/api/admin/finance/documents/${doc.document_id}?layout=thermal80`} className="inline-flex items-center gap-1 rounded border px-2 py-1 hover:bg-[var(--bg-surface-subtle)]" title="80mm Receipt">
                          <Printer className="h-3 w-3" /> 80mm
                        </a>
                        <a href={`/verify/${encodeURIComponent(doc.document_number)}`} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 rounded border px-2 py-1 hover:bg-[var(--bg-surface-subtle)]" title="Public QR Verification">
                          <ExternalLink className="h-3 w-3" /> Verify
                        </a>
                        <button type="button" onClick={() => { void navigator.clipboard?.writeText(doc.document_number); setNotice(`Copied ${doc.document_number}`); }} className="inline-flex items-center gap-1 rounded border px-2 py-1 hover:bg-[var(--bg-surface-subtle)]" title="Copy Number">
                          <Copy className="h-3 w-3" />
                        </button>
                        <button type="button" onClick={() => setEmailDocId(doc.document_id)} className="inline-flex items-center gap-1 rounded border px-2 py-1 hover:bg-[var(--bg-surface-subtle)]" title="Email PDF">
                          <Mail className="h-3 w-3" />
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      ) : activeTab === 'expenses' ? (
        <div className="space-y-4">
          {canSubmitExpense && (
            <form onSubmit={(e) => void handleSubmitExpense(e)} className="grid grid-cols-1 md:grid-cols-6 gap-2 rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <select value={expCategory} onChange={(e) => setExpCategory(e.target.value)} className="rounded-lg border px-2.5 py-1.5 text-xs" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}>
                <option value="Operations">Operations</option>
                <option value="Support">Support</option>
                <option value="GatewayFee">GatewayFee</option>
                <option value="Marketing">Marketing</option>
                <option value="Infrastructure">Infrastructure</option>
                <option value="StaffPayroll">StaffPayroll</option>
                <option value="OfficeSupplies">OfficeSupplies</option>
              </select>
              <input value={expVendor} onChange={(e) => setExpVendor(e.target.value)} required placeholder="Vendor / Payee" className="rounded-lg border px-2.5 py-1.5 text-xs" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }} />
              <input value={expDesc} onChange={(e) => setExpDesc(e.target.value)} required placeholder="Purpose / Description" className="rounded-lg border px-2.5 py-1.5 text-xs md:col-span-2" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }} />
              <input type="number" step="0.01" min="1" value={expAmount} onChange={(e) => setExpAmount(e.target.value)} required placeholder="Amount (BDT)" className="rounded-lg border px-2.5 py-1.5 text-xs" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }} />
              <div className="flex gap-1.5">
                <select value={expMethod} onChange={(e) => setExpMethod(e.target.value)} className="rounded-lg border px-2 py-1.5 text-xs flex-1" style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}>
                  <option value="BankTransfer">Bank</option>
                  <option value="bKash">bKash</option>
                  <option value="Nagad">Nagad</option>
                  <option value="Cash">Cash</option>
                </select>
                <button type="submit" disabled={busy} className="rounded-lg px-3 py-1.5 text-xs font-semibold text-white" style={{ backgroundColor: 'var(--brand-primary)' }}>Submit</button>
              </div>
            </form>
          )}

          {expenses.length === 0 ? (
            <p className="text-xs py-4" style={{ color: 'var(--text-muted)' }}>No operational expenses recorded yet.</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-xs">
                <thead>
                  <tr className="border-b text-left" style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}>
                    <th className="py-2 pr-3">Voucher #</th>
                    <th className="py-2 pr-3">Category / Vendor</th>
                    <th className="py-2 pr-3">Status</th>
                    <th className="py-2 pr-3 text-right">Amount</th>
                    <th className="py-2 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
                  {expenses.map((exp) => (
                    <tr key={exp.expense_id}>
                      <td className="py-2.5 pr-3 font-mono-code font-semibold">{exp.expense_number}</td>
                      <td className="py-2.5 pr-3">
                        <span className="font-semibold">{exp.category}</span> — {exp.vendor_name}
                        <p style={{ color: 'var(--text-muted)' }}>{exp.description}</p>
                      </td>
                      <td className="py-2.5 pr-3">{exp.status}</td>
                      <td className="py-2.5 pr-3 text-right font-semibold">{formatBdt(exp.total_bdt)}</td>
                      <td className="py-2.5 text-right space-x-1.5">
                        {canApproveExpense && exp.status === 'Submitted' && exp.submitted_by !== currentUserId && (
                          <>
                            <button type="button" disabled={busy} onClick={() => void handleExpenseAction(exp.expense_id, 'approve')} className="rounded border px-2 py-1 text-emerald-700 border-emerald-300">Approve</button>
                            <button type="button" disabled={busy} onClick={() => void handleExpenseAction(exp.expense_id, 'reject')} className="rounded border px-2 py-1 text-rose-700 border-rose-300">Reject</button>
                          </>
                        )}
                        {canApproveExpense && exp.status === 'Approved' && (
                          <div className="inline-flex items-center gap-1">
                            <input
                              value={expRefById[exp.expense_id] || ''}
                              onChange={(e) => setExpRefById((prev) => ({ ...prev, [exp.expense_id]: e.target.value }))}
                              placeholder="Bank / Tx Ref"
                              className="rounded border px-2 py-1 text-xs w-28"
                            />
                            <button type="button" disabled={busy} onClick={() => void handleExpenseAction(exp.expense_id, 'mark_paid')} className="rounded px-2.5 py-1 text-white font-semibold" style={{ backgroundColor: 'var(--brand-primary)' }}>
                              Mark Paid
                            </button>
                          </div>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      ) : accounting && (
        <div className="space-y-4">
          <div className="grid grid-cols-1 md:grid-cols-4 gap-3">
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Platform Revenue</p>
              <p className="text-lg font-bold mt-1">{formatBdt(accounting.profitAndLoss.totalRevenueBdt)}</p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Total Operating Expenses</p>
              <p className="text-lg font-bold mt-1">{formatBdt(accounting.profitAndLoss.totalExpensesBdt)}</p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Net Operating Surplus</p>
              <p className="text-lg font-bold mt-1">{formatBdt(accounting.profitAndLoss.netOperatingSurplusBdt)}</p>
            </div>
            <div className="rounded-lg border p-3" style={{ borderColor: 'var(--border-subtle)' }}>
              <p className="text-xs flex items-center gap-1" style={{ color: 'var(--text-muted)' }}>
                <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600" />
                Trial Balance Integrity
              </p>
              <p className="text-sm font-bold mt-1 text-emerald-700">
                {accounting.isBalanced ? 'Balanced (Dr = Cr)' : 'Variance Detected'}
              </p>
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead>
                <tr className="border-b text-left" style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}>
                  <th className="py-2 pr-3">Code</th>
                  <th className="py-2 pr-3">Account</th>
                  <th className="py-2 pr-3">Type</th>
                  <th className="py-2 pr-3 text-right">Debits</th>
                  <th className="py-2 pr-3 text-right">Credits</th>
                  <th className="py-2 text-right">Net Balance</th>
                </tr>
              </thead>
              <tbody className="divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
                {accounting.trialBalance.map((row) => (
                  <tr key={row.account_code}>
                    <td className="py-2 pr-3 font-mono-code font-semibold">{row.account_code}</td>
                    <td className="py-2 pr-3">{row.account_name}</td>
                    <td className="py-2 pr-3">{row.account_type}</td>
                    <td className="py-2 pr-3 text-right">{formatBdt(row.debit_bdt)}</td>
                    <td className="py-2 pr-3 text-right">{formatBdt(row.credit_bdt)}</td>
                    <td className="py-2 text-right font-semibold">{formatBdt(row.net_balance_bdt)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="rounded-lg border p-3 text-xs space-y-1" style={{ borderColor: 'var(--border-subtle)' }}>
            <p className="font-semibold">Tax &amp; VAT Policy Configuration</p>
            {accounting.taxConfigurations.map((tax) => (
              <p key={tax.tax_config_id} style={{ color: 'var(--text-secondary)' }}>
                {tax.tax_code}: {tax.tax_name} — Rate {(tax.rate_percent * 100).toFixed(2)}% ({tax.tax_registration_number ? `BIN ${tax.tax_registration_number}` : 'Unregistered / Not Collected'})
              </p>
            ))}
          </div>
        </div>
      )}
    </section>
  );
}
