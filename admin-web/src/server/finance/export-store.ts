import type { SupabaseClient } from '@supabase/supabase-js';

export async function listReceiptsForExport(
  db: SupabaseClient,
  branchFilter: string[] | null
) {
  let query = db
    .from('payment_receipts')
    .select(
      'receipt_number, payment_id, client_id, amount_bdt, currency, payment_method, gateway_tx_id, status, paid_at, payment:payments!inner(branch_id)'
    )
    .order('paid_at', { ascending: false })
    .limit(500);

  if (branchFilter !== null) {
    if (branchFilter.length === 0) return [];
    query = query.in('payment.branch_id', branchFilter);
  }

  const { data, error } = await query;
  if (error) throw new Error(`Failed exporting payment receipts: ${error.message}`);
  return data ?? [];
}

export async function listCreditNotesForExport(
  db: SupabaseClient,
  branchFilter: string[] | null
) {
  let query = db
    .from('credit_notes')
    .select(
      'credit_note_number, refund_request_id, payment_id, client_id, refund_amount, currency, gateway_refund_id, reason, issued_at, payment:payments!inner(branch_id)'
    )
    .order('issued_at', { ascending: false })
    .limit(500);

  if (branchFilter !== null) {
    if (branchFilter.length === 0) return [];
    query = query.in('payment.branch_id', branchFilter);
  }

  const { data, error } = await query;
  if (error) throw new Error(`Failed exporting credit notes: ${error.message}`);
  return data ?? [];
}
