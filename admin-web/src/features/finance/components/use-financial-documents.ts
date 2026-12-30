'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { PermissionKey } from '@/lib/contracts';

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

/** What FinancialEcosystemPanel knows and does; the screen itself only lays it out. */
export function useFinancialDocuments({
  selectedBranchId,
  effectivePermissions,
}: {
  selectedBranchId: string | null;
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
      const { emailResult } = await apiFetch<{ emailResult: { status: string; error?: string | null } }>(
        `/api/admin/finance/documents/${emailDocId}`,
        {
          method: 'POST',
          body: JSON.stringify({ action: 'email', recipientEmail: emailTo.trim(), recipientName: emailName.trim() }),
        }
      );
      if (emailResult.status !== 'Sent') {
        setError(
          emailResult.status === 'NotConfigured'
            ? 'Nothing was sent: email is not set up on the server. Download the PDF and send it yourself.'
            : `Nothing was sent: ${emailResult.error ?? emailResult.status}.`
        );
        return;
      }
      setEmailDocId(null);
      setEmailTo('');
      setEmailName('');
      setNotice('The PDF was emailed.');
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed sending document email.');
    } finally {
      setBusy(false);
    }
  }

  return {
    activeTab,
    setActiveTab,
    accounting,
    expenses,
    documents,
    docTypeFilter,
    setDocTypeFilter,
    loading,
    error,
    notice,
    setNotice,
    busy,
    expCategory,
    setExpCategory,
    expVendor,
    setExpVendor,
    expDesc,
    setExpDesc,
    expAmount,
    setExpAmount,
    expMethod,
    setExpMethod,
    expRefById,
    setExpRefById,
    newDocType,
    setNewDocType,
    newDocOwner,
    setNewDocOwner,
    newDocItemDesc,
    setNewDocItemDesc,
    newDocAmount,
    setNewDocAmount,
    emailDocId,
    setEmailDocId,
    emailTo,
    setEmailTo,
    emailName,
    setEmailName,
    canSubmitExpense,
    canApproveExpense,
    canIssueDoc,
    handleSubmitExpense,
    handleExpenseAction,
    handleIssueDocument,
    handleSendEmailDoc,
  };
}
