import { createClient } from '@supabase/supabase-js';
import { createHash, randomBytes } from 'node:crypto';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  generateFinancialDocumentPdf,
  type FinancialPdfDocumentType,
} from './pdf-receipt';
import { sendFinancialDocumentEmail } from '@/server/services/email';

export interface AccountBalanceRow {
  account_code: string;
  account_name: string;
  account_type: string;
  normal_balance: string;
  debit_bdt: number;
  credit_bdt: number;
  net_balance_bdt: number;
}

export interface AccountingOverviewResult {
  generatedAt: string;
  branchFilter: string[] | null;
  trialBalance: AccountBalanceRow[];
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
    branch_id: string | null;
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

function round2(n: number): number {
  return Number((Math.round(n * 100) / 100).toFixed(2));
}

export class FinancialEcosystemService {
  constructor(private readonly db: SupabaseClient) {}

  async getAccountingOverview(
    branchFilter: string[] | null,
    periodStart?: string,
    periodEnd?: string
  ): Promise<AccountingOverviewResult> {
    if (branchFilter && branchFilter.length === 0) {
      return {
        generatedAt: new Date().toISOString(),
        branchFilter,
        trialBalance: [],
        totalDebitsBdt: 0,
        totalCreditsBdt: 0,
        isBalanced: true,
        profitAndLoss: {
          commissionRevenueBdt: 0,
          adjustmentRevenueBdt: 0,
          totalRevenueBdt: 0,
          gatewayFeeExpenseBdt: 0,
          operatingExpenseBdt: 0,
          refundAbsorptionExpenseBdt: 0,
          totalExpensesBdt: 0,
          netOperatingSurplusBdt: 0,
        },
        balanceSheet: {
          totalAssetsBdt: 0,
          totalLiabilitiesBdt: 0,
          netRetainedSurplusBdt: 0,
          balancedDeltaBdt: 0,
        },
        recentJournalEntries: [],
        taxConfigurations: [],
      };
    }

    let linesQuery = this.db
      .from('journal_lines')
      .select('account_code, debit_bdt, credit_bdt, branch_id, created_at')
      .limit(10000);
    if (branchFilter) linesQuery = linesQuery.in('branch_id', branchFilter);
    if (periodStart) linesQuery = linesQuery.gte('created_at', periodStart);
    if (periodEnd) linesQuery = linesQuery.lte('created_at', periodEnd);

    let entriesQuery = this.db
      .from('journal_entries')
      .select('journal_entry_id, entry_number, entry_date, source_type, description, branch_id, total_debit_bdt, total_credit_bdt')
      .order('entry_date', { ascending: false })
      .limit(60);
    if (branchFilter) entriesQuery = entriesQuery.in('branch_id', branchFilter);

    const [coaRes, linesRes, entriesRes, taxRes] = await Promise.all([
      this.db.from('chart_of_accounts').select('account_code, account_name, account_type, normal_balance').order('account_code'),
      linesQuery,
      entriesQuery,
      this.db.from('tax_configurations').select('tax_config_id, tax_code, tax_name, rate_percent, applies_to, tax_registration_number, is_active').order('tax_code'),
    ]);

    if (coaRes.error) throw new Error(`Failed reading chart of accounts: ${coaRes.error.message}`);
    if (linesRes.error) throw new Error(`Failed reading journal lines: ${linesRes.error.message}`);

    const totals = new Map<string, { debit: number; credit: number }>();
    for (const line of linesRes.data ?? []) {
      const code = String(line.account_code);
      const curr = totals.get(code) ?? { debit: 0, credit: 0 };
      curr.debit += Number(line.debit_bdt ?? 0);
      curr.credit += Number(line.credit_bdt ?? 0);
      totals.set(code, curr);
    }

    let totalDebitsBdt = 0;
    let totalCreditsBdt = 0;
    const trialBalance: AccountBalanceRow[] = (coaRes.data ?? []).map((acct) => {
      const agg = totals.get(String(acct.account_code)) ?? { debit: 0, credit: 0 };
      const debit = round2(agg.debit);
      const credit = round2(agg.credit);
      totalDebitsBdt += debit;
      totalCreditsBdt += credit;
      const net = acct.normal_balance === 'Debit' ? round2(debit - credit) : round2(credit - debit);
      return {
        account_code: String(acct.account_code),
        account_name: String(acct.account_name),
        account_type: String(acct.account_type),
        normal_balance: String(acct.normal_balance),
        debit_bdt: debit,
        credit_bdt: credit,
        net_balance_bdt: net,
      };
    });

    totalDebitsBdt = round2(totalDebitsBdt);
    totalCreditsBdt = round2(totalCreditsBdt);

    const byCode = new Map(trialBalance.map((row) => [row.account_code, row.net_balance_bdt]));
    const commissionRevenueBdt = byCode.get('4010') ?? 0;
    const adjustmentRevenueBdt = byCode.get('4020') ?? 0;
    const totalRevenueBdt = round2(commissionRevenueBdt + adjustmentRevenueBdt);
    const gatewayFeeExpenseBdt = byCode.get('5010') ?? 0;
    const operatingExpenseBdt = byCode.get('5020') ?? 0;
    const refundAbsorptionExpenseBdt = byCode.get('5030') ?? 0;
    const totalExpensesBdt = round2(gatewayFeeExpenseBdt + operatingExpenseBdt + refundAbsorptionExpenseBdt);
    const netOperatingSurplusBdt = round2(totalRevenueBdt - totalExpensesBdt);

    const totalAssetsBdt = round2((byCode.get('1010') ?? 0) + (byCode.get('1020') ?? 0) + (byCode.get('1030') ?? 0));
    const totalLiabilitiesBdt = round2((byCode.get('2010') ?? 0) + (byCode.get('2020') ?? 0) + (byCode.get('2030') ?? 0) + (byCode.get('2040') ?? 0));

    return {
      generatedAt: new Date().toISOString(),
      branchFilter,
      trialBalance,
      totalDebitsBdt,
      totalCreditsBdt,
      isBalanced: Math.abs(totalDebitsBdt - totalCreditsBdt) <= 0.01,
      profitAndLoss: {
        commissionRevenueBdt,
        adjustmentRevenueBdt,
        totalRevenueBdt,
        gatewayFeeExpenseBdt,
        operatingExpenseBdt,
        refundAbsorptionExpenseBdt,
        totalExpensesBdt,
        netOperatingSurplusBdt,
      },
      balanceSheet: {
        totalAssetsBdt,
        totalLiabilitiesBdt,
        netRetainedSurplusBdt: netOperatingSurplusBdt,
        balancedDeltaBdt: round2(totalAssetsBdt - (totalLiabilitiesBdt + netOperatingSurplusBdt)),
      },
      recentJournalEntries: (entriesRes.data ?? []).map((e) => ({
        journal_entry_id: String(e.journal_entry_id),
        entry_number: String(e.entry_number),
        entry_date: String(e.entry_date),
        source_type: String(e.source_type),
        description: String(e.description),
        branch_id: e.branch_id ? String(e.branch_id) : null,
        total_debit_bdt: Number(e.total_debit_bdt ?? 0),
        total_credit_bdt: Number(e.total_credit_bdt ?? 0),
      })),
      taxConfigurations: (taxRes.data ?? []).map((t) => ({
        tax_config_id: String(t.tax_config_id),
        tax_code: String(t.tax_code),
        tax_name: String(t.tax_name),
        rate_percent: Number(t.rate_percent ?? 0),
        applies_to: String(t.applies_to),
        tax_registration_number: t.tax_registration_number ? String(t.tax_registration_number) : null,
        is_active: Boolean(t.is_active),
      })),
    };
  }

  async listExpenses(branchFilter: string[] | null, status?: string | null) {
    if (branchFilter && branchFilter.length === 0) return [];
    let q = this.db
      .from('expenses')
      .select('expense_id, expense_number, branch_id, category, vendor_name, description, amount_bdt, tax_bdt, total_bdt, currency, payment_method, external_reference, status, submitted_by, approved_by, paid_by, incurred_at, approved_at, paid_at, rejection_reason, financial_document_id, journal_entry_id, branches(name, code)')
      .order('incurred_at', { ascending: false })
      .limit(200);
    if (branchFilter) q = q.in('branch_id', branchFilter);
    if (status) q = q.eq('status', status);
    const { data, error } = await q;
    if (error) throw new Error(`Failed reading expenses: ${error.message}`);
    return data ?? [];
  }

  async createExpense(input: {
    branchId?: string | null;
    category: string;
    vendorName: string;
    description: string;
    amountBdt: number;
    taxBdt?: number;
    paymentMethod: string;
    externalReference?: string | null;
    submittedBy: string;
    idempotencyKey: string;
  }) {
    const { data: numData, error: numErr } = await this.db.rpc('next_skavia_document_number', {
      p_doc_type: 'expense_voucher',
    });
    if (numErr || !numData) {
      throw new Error(`Failed allocating expense number: ${numErr?.message ?? 'unknown'}`);
    }
    const { data, error } = await this.db
      .from('expenses')
      .insert({
        expense_number: String(numData),
        branch_id: input.branchId ?? null,
        category: input.category,
        vendor_name: input.vendorName.trim(),
        description: input.description.trim(),
        amount_bdt: round2(input.amountBdt),
        tax_bdt: round2(input.taxBdt ?? 0),
        payment_method: input.paymentMethod,
        external_reference: input.externalReference?.trim() || null,
        status: 'Submitted',
        submitted_by: input.submittedBy,
        idempotency_key: input.idempotencyKey,
      })
      .select('*')
      .single();
    if (error || !data) throw new Error(`Failed creating expense: ${error?.message ?? 'unknown'}`);
    return data;
  }

  async transitionExpense(input: {
    expenseId: string;
    action: 'approve' | 'reject' | 'mark_paid';
    actorUserId: string;
    notes?: string;
    externalReference?: string;
  }) {
    const { data: existing, error: readErr } = await this.db
      .from('expenses')
      .select('*')
      .eq('expense_id', input.expenseId)
      .maybeSingle();
    if (readErr || !existing) throw new Error(readErr?.message ?? 'Expense record not found.');

    const now = new Date().toISOString();
    if (input.action === 'approve' || input.action === 'reject') {
      if (existing.status !== 'Submitted') {
        throw new Error(`Expense in status ${existing.status} cannot be ${input.action}d.`);
      }
      if (existing.submitted_by === input.actorUserId) {
        throw new Error('Maker-Checker violation: submitter cannot approve or reject their own expense.');
      }
      const { data, error } = await this.db
        .from('expenses')
        .update({
          status: input.action === 'approve' ? 'Approved' : 'Rejected',
          approved_by: input.actorUserId,
          approved_at: now,
          rejection_reason: input.action === 'reject' ? (input.notes || 'Rejected by finance approver') : null,
          updated_at: now,
        })
        .eq('expense_id', input.expenseId)
        .select('*')
        .single();
      if (error || !data) throw new Error(error?.message ?? 'Failed updating expense');
      return data;
    }

    if (existing.status !== 'Approved') {
      throw new Error(`Expense must be Approved before marking as Paid (current: ${existing.status}).`);
    }
    const { data, error } = await this.db
      .from('expenses')
      .update({
        status: 'Paid',
        paid_by: input.actorUserId,
        paid_at: now,
        external_reference: input.externalReference?.trim() || existing.external_reference,
        updated_at: now,
      })
      .eq('expense_id', input.expenseId)
      .select('*')
      .single();
    if (error || !data) throw new Error(error?.message ?? 'Failed settling expense');
    return data;
  }

  async listFinancialDocuments(filters: {
    branchFilter: string[] | null;
    ownerUserId?: string | null;
    documentType?: string | null;
    status?: string | null;
    limit?: number;
  }) {
    if (filters.branchFilter && filters.branchFilter.length === 0) return [];
    let q = this.db
      .from('financial_documents')
      .select('document_id, document_number, document_type, status, version_no, branch_id, owner_user_id, counterparty_user_id, payment_id, service_request_id, project_id, milestone_id, refund_request_id, payout_id, currency, subtotal_bdt, platform_fee_bdt, tax_bdt, discount_bdt, total_bdt, payload_snapshot, issued_at, branches(name, code)')
      .order('issued_at', { ascending: false })
      .limit(filters.limit ?? 150);

    if (filters.branchFilter) q = q.in('branch_id', filters.branchFilter);
    if (filters.ownerUserId) {
      q = q.or(`owner_user_id.eq.${filters.ownerUserId},counterparty_user_id.eq.${filters.ownerUserId}`);
    }
    if (filters.documentType) q = q.eq('document_type', filters.documentType);
    if (filters.status) q = q.eq('status', filters.status);

    const { data, error } = await q;
    if (error) throw new Error(`Failed reading financial documents: ${error.message}`);
    return data ?? [];
  }

  async issueCustomDocument(input: {
    documentType: FinancialPdfDocumentType;
    status?: 'Draft' | 'Issued' | 'Paid';
    branchId?: string | null;
    ownerUserId?: string | null;
    counterpartyUserId?: string | null;
    serviceRequestId?: string | null;
    projectId?: string | null;
    subtotalBdt: number;
    platformFeeBdt?: number;
    taxBdt?: number;
    discountBdt?: number;
    totalBdt: number;
    notes?: string | null;
    ownerName: string;
    counterpartyName?: string | null;
    issuedBy: string;
    idempotencyKey?: string;
    lineItems: Array<{ description: string; quantity?: number; unitPriceBdt?: number; lineTotalBdt: number }>;
  }) {
    const { data: docNum, error: seqErr } = await this.db.rpc('next_skavia_document_number', {
      p_doc_type: input.documentType,
    });
    if (seqErr || !docNum) throw new Error(`Sequence generation failed: ${seqErr?.message ?? 'unknown'}`);

    const documentNumber = String(docNum);
    const verificationToken = `${documentNumber}-${randomBytes(8).toString('hex')}`;
    const verificationTokenHash = createHash('sha256').update(verificationToken).digest('hex');

    const { data: doc, error } = await this.db
      .from('financial_documents')
      .insert({
        document_number: documentNumber,
        document_type: input.documentType,
        status: input.status ?? 'Issued',
        branch_id: input.branchId ?? null,
        owner_user_id: input.ownerUserId ?? null,
        counterparty_user_id: input.counterpartyUserId ?? null,
        service_request_id: input.serviceRequestId ?? null,
        project_id: input.projectId ?? null,
        currency: 'BDT',
        subtotal_bdt: round2(input.subtotalBdt),
        platform_fee_bdt: round2(input.platformFeeBdt ?? 0),
        tax_bdt: round2(input.taxBdt ?? 0),
        discount_bdt: round2(input.discountBdt ?? 0),
        total_bdt: round2(input.totalBdt),
        verification_token_hash: verificationTokenHash,
        payload_snapshot: {
          owner_name: input.ownerName,
          counterparty_name: input.counterpartyName ?? null,
          notes: input.notes ?? null,
          public_verify_token: verificationToken,
        },
        idempotency_key: input.idempotencyKey ?? `doc:${documentNumber}`,
        issued_by: input.issuedBy,
      })
      .select('*')
      .single();

    if (error || !doc) throw new Error(`Failed creating financial document: ${error?.message ?? 'unknown'}`);

    if (input.lineItems.length > 0) {
      await this.db.from('financial_document_line_items').insert(
        input.lineItems.map((item, idx) => ({
          document_id: doc.document_id,
          line_order: idx + 1,
          description: item.description,
          quantity: item.quantity ?? 1,
          unit_price_bdt: round2(item.unitPriceBdt ?? item.lineTotalBdt),
          line_total_bdt: round2(item.lineTotalBdt),
        }))
      );
    }

    await this.db.from('financial_document_events').insert({
      document_id: doc.document_id,
      event_type: 'ISSUED',
      actor_user_id: input.issuedBy,
      channel: 'api',
      details: { document_number: documentNumber, document_type: input.documentType },
    });

    return { document: doc, verificationToken };
  }

  private async findDocumentSafely(idOrNumber: string) {
    const clean = idOrNumber.trim();
    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(clean);
    const q = this.db
      .from('financial_documents')
      .select('*, financial_document_line_items(*), branches(name)');
    return isUuid
      ? await q.eq('document_id', clean).maybeSingle()
      : await q.eq('document_number', clean).maybeSingle();
  }

  async renderDocumentPdfById(input: {
    documentId: string;
    actorUserId: string;
    authorizedPartyUserId?: string;
    authorizedBranchFilter?: string[] | null;
    layout?: 'a4' | 'thermal80';
  }): Promise<{ pdf: Buffer; documentNumber: string; documentType: FinancialPdfDocumentType; doc: Record<string, unknown> }> {
    const { data: doc, error } = await this.findDocumentSafely(input.documentId);
    if (error || !doc) throw new Error(error?.message ?? 'Financial document not found.');

    if (
      input.authorizedPartyUserId &&
      doc.owner_user_id !== input.authorizedPartyUserId &&
      doc.counterparty_user_id !== input.authorizedPartyUserId
    ) {
      throw new Error('Unauthorized financial document access.');
    }
    if (
      input.authorizedBranchFilter &&
      (!doc.branch_id || !input.authorizedBranchFilter.includes(String(doc.branch_id)))
    ) {
      throw new Error('Branch scope prohibits reading this financial document.');
    }

    const snap = (doc.payload_snapshot || {}) as Record<string, unknown>;
    const branchObj = Array.isArray(doc.branches) ? doc.branches[0] : doc.branches;
    const items = Array.isArray(doc.financial_document_line_items)
      ? doc.financial_document_line_items.map((li: Record<string, unknown>) => ({
          description: String(li.description || doc.document_type),
          quantity: Number(li.quantity ?? 1),
          unitPriceBdt: Number(li.unit_price_bdt ?? li.line_total_bdt ?? 0),
          lineTotalBdt: Number(li.line_total_bdt ?? 0),
        }))
      : [];

    const docType = String(doc.document_type) as FinancialPdfDocumentType;
    const pdf = generateFinancialDocumentPdf({
      documentNumber: String(doc.document_number),
      documentType: docType,
      status: String(doc.status),
      issuedAt: String(doc.issued_at),
      currency: String(doc.currency || 'BDT'),
      branchName: branchObj?.name ? String(branchObj.name) : null,
      ownerName: String(snap.client_name || snap.worker_name || snap.owner_name || snap.vendor_name || 'SKAVIA Party'),
      counterpartyName: snap.counterparty_name ? String(snap.counterparty_name) : null,
      paymentMethod: snap.gateway_name ? String(snap.gateway_name) : snap.payment_method ? String(snap.payment_method) : snap.channel ? String(snap.channel) : null,
      externalRef: snap.gateway_tx_id ? String(snap.gateway_tx_id) : snap.gateway_payout_ref ? String(snap.gateway_payout_ref) : snap.external_reference ? String(snap.external_reference) : null,
      subtotalBdt: Number(doc.subtotal_bdt ?? 0),
      platformFeeBdt: Number(doc.platform_fee_bdt ?? 0),
      taxBdt: Number(doc.tax_bdt ?? 0),
      discountBdt: Number(doc.discount_bdt ?? 0),
      totalBdt: Number(doc.total_bdt ?? 0),
      notes: snap.reason ? String(snap.reason) : snap.notes ? String(snap.notes) : null,
      verificationUrl: `https://skavia-bd.vercel.app/verify/${encodeURIComponent(String(doc.document_number))}`,
      lineItems: items,
      layout: input.layout ?? 'a4',
    });

    await this.db.from('financial_document_events').insert({
      document_id: doc.document_id,
      event_type: 'DOWNLOADED',
      actor_user_id: input.actorUserId,
      channel: input.layout ?? 'a4',
    });

    return { pdf, documentNumber: String(doc.document_number), documentType: docType, doc };
  }

  async emailDocumentById(input: {
    documentId: string;
    recipientEmail: string;
    recipientName: string;
    actorUserId: string;
  }) {
    const rendered = await this.renderDocumentPdfById({
      documentId: input.documentId,
      actorUserId: input.actorUserId,
      layout: 'a4',
    });
    const sendResult = await sendFinancialDocumentEmail({
      to: input.recipientEmail,
      recipientName: input.recipientName,
      documentNumber: rendered.documentNumber,
      documentTitle: String(rendered.doc.document_type).replace(/_/g, ' ').toUpperCase(),
      totalBdt: Number(rendered.doc.total_bdt ?? 0),
      currency: String(rendered.doc.currency || 'BDT'),
      verificationUrl: `https://skavia-bd.vercel.app/verify/${encodeURIComponent(rendered.documentNumber)}`,
      pdfBuffer: rendered.pdf,
    });

    await this.db.from('financial_document_events').insert({
      document_id: String(rendered.doc.document_id),
      event_type: 'EMAILED',
      actor_user_id: input.actorUserId,
      channel: sendResult.provider,
      details: { status: sendResult.status, messageId: sendResult.messageId ?? null },
    });

    return sendResult;
  }

  async verifyPublicDocument(tokenOrNumber: string): Promise<{
    verified: boolean;
    documentNumber?: string;
    documentType?: string;
    status?: string;
    issuedAt?: string;
    currency?: string;
    totalBdt?: number;
    branchName?: string | null;
  }> {
    const cleaned = tokenOrNumber.trim();
    if (!cleaned || cleaned.length > 140) return { verified: false };

    if (!/^[A-Za-z0-9._:-]+$/.test(cleaned)) return { verified: false };
    const hashed = createHash('sha256').update(cleaned).digest('hex');
    const isDocNum = /^SKV-[A-Z]{3}-\d{4}-\d+$/i.test(cleaned) || /^(INV|RCP|CRN)-\d{6}-[A-F0-9]+$/i.test(cleaned);
    const { data: doc } = isDocNum
      ? await this.db
          .from('financial_documents')
          .select('document_id, document_number, document_type, status, issued_at, currency, total_bdt, branches(name)')
          .eq('document_number', cleaned)
          .maybeSingle()
      : await this.db
          .from('financial_documents')
          .select('document_id, document_number, document_type, status, issued_at, currency, total_bdt, branches(name)')
          .eq('verification_token_hash', hashed)
          .maybeSingle();

    if (!doc) return { verified: false };
    const branchObj = Array.isArray(doc.branches) ? doc.branches[0] : doc.branches;

    await this.db.from('financial_document_events').insert({
      document_id: doc.document_id,
      event_type: 'VERIFIED_QR',
      channel: 'public_qr',
    });

    // Strictly zero PII exposed publicly
    return {
      verified: true,
      documentNumber: String(doc.document_number),
      documentType: String(doc.document_type),
      status: String(doc.status),
      issuedAt: String(doc.issued_at),
      currency: String(doc.currency || 'BDT'),
      totalBdt: Number(doc.total_bdt ?? 0),
      branchName: branchObj?.name ? String(branchObj.name) : null,
    };
  }
}


export function createFinancialEcosystemServiceFromEnv(supabaseUrl: string, supabaseServiceRoleKey: string): FinancialEcosystemService {
  const db = createClient(supabaseUrl, supabaseServiceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
  return new FinancialEcosystemService(db);
}

