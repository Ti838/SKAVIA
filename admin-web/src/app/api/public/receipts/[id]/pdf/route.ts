import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';
import { generateCreditNotePdf, generatePaymentReceiptPdf } from '@/server/finance/pdf-receipt';

function extractAuthToken(req: Request): string {
  const authHeader = req.headers.get('authorization') || '';
  if (authHeader.toLowerCase().startsWith('bearer ')) {
    return authHeader.slice(7).trim();
  }
  return '';
}

export async function GET(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = extractAuthToken(req);
  if (!token) {
    return new Response(JSON.stringify({ error: 'Authorization Bearer token required' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
    const db = createClient(supabaseUrl, supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const url = new URL(req.url);
    const kind = url.searchParams.get('kind') === 'credit_note' ? 'credit_note' : 'receipt';

    const { data: userRow } = await db
      .from('users')
      .select('user_id, full_name, email, status, account_status')
      .eq('user_id', verified.uid)
      .maybeSingle();

    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return new Response(JSON.stringify({ error: 'Account inactive or suspended' }), {
        status: 403,
        headers: { 'Content-Type': 'application/json' },
      });
    }

    if (kind === 'credit_note') {
      const { data: note } = await db
        .from('credit_notes')
        .select('*')
        .eq('credit_note_id', id)
        .eq('client_id', verified.uid)
        .maybeSingle();
      if (!note) {
        return new Response(JSON.stringify({ error: 'Credit note not found' }), {
          status: 404,
          headers: { 'Content-Type': 'application/json' },
        });
      }

      const pdf = generateCreditNotePdf({
        creditNoteNumber: String(note.credit_note_number),
        customerName: String(userRow.full_name || 'SKAVIA Customer'),
        paymentId: String(note.payment_id),
        refundAmount: Number(note.refund_amount),
        currency: String(note.currency || 'BDT'),
        gatewayRefundId: note.gateway_refund_id ? String(note.gateway_refund_id) : null,
        reason: note.reason ? String(note.reason) : null,
        issuedAt: String(note.issued_at),
      });

      return new Response(new Uint8Array(pdf), {
        status: 200,
        headers: {
          'Content-Type': 'application/pdf',
          'Content-Disposition': `attachment; filename="SKAVIA-${note.credit_note_number}.pdf"`,
          'Cache-Control': 'no-store',
        },
      });
    }

    const { data: receipt } = await db
      .from('payment_receipts')
      .select('*, invoices(invoice_number)')
      .or(`receipt_id.eq.${id},payment_id.eq.${id}`)
      .eq('client_id', verified.uid)
      .maybeSingle();

    if (!receipt) {
      return new Response(
        JSON.stringify({ error: 'Verified payment receipt not found for your account.' }),
        { status: 404, headers: { 'Content-Type': 'application/json' } }
      );
    }

    const invRel = receipt.invoices as { invoice_number?: string } | { invoice_number?: string }[] | null;
    const invoiceNumber = Array.isArray(invRel) ? invRel[0]?.invoice_number : invRel?.invoice_number;

    const pdf = generatePaymentReceiptPdf({
      receiptNumber: String(receipt.receipt_number),
      invoiceNumber: invoiceNumber ?? null,
      customerName: String(userRow.full_name || 'SKAVIA Customer'),
      customerEmail: userRow.email ? String(userRow.email) : null,
      serviceRef: receipt.project_id
        ? `Project ${String(receipt.project_id).slice(0, 8).toUpperCase()}`
        : receipt.service_request_id
          ? `Order ${String(receipt.service_request_id).slice(0, 8).toUpperCase()}`
          : null,
      amountBdt: Number(receipt.amount_bdt),
      currency: String(receipt.currency || 'BDT'),
      paymentMethod: String(receipt.payment_method || 'SSLCommerz'),
      gatewayTxId: String(receipt.gateway_tx_id),
      status: String(receipt.status || 'Paid'),
      paidAt: String(receipt.paid_at),
    });

    return new Response(new Uint8Array(pdf), {
      status: 200,
      headers: {
        'Content-Type': 'application/pdf',
        'Content-Disposition': `attachment; filename="SKAVIA-${receipt.receipt_number}.pdf"`,
        'Cache-Control': 'no-store',
      },
    });
  } catch {
    return new Response(JSON.stringify({ error: 'Unauthorized or unable to generate receipt.' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }
}
