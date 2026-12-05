import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

function extractBearer(req: Request): string {
  const raw = req.headers.get('authorization') || '';
  return raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
}

export async function GET(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
    const db = createClient(supabaseUrl, supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: userRow } = await db
      .from('users')
      .select('user_id, status, account_status')
      .eq('user_id', verified.uid)
      .maybeSingle();

    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return NextResponse.json({ error: 'Account inactive or suspended' }, { status: 403 });
    }

    const [receiptsRes, notesRes] = await Promise.all([
      db
        .from('payment_receipts')
        .select(
          'receipt_id, payment_id, receipt_number, service_request_id, project_id, milestone_id, amount_bdt, currency, payment_method, gateway_tx_id, paid_at, status, email_delivery_status, invoices(invoice_number)'
        )
        .eq('client_id', verified.uid)
        .order('paid_at', { ascending: false })
        .limit(100),
      db
        .from('credit_notes')
        .select(
          'credit_note_id, refund_request_id, payment_id, credit_note_number, refund_amount, currency, gateway_refund_id, reason, issued_at'
        )
        .eq('client_id', verified.uid)
        .order('issued_at', { ascending: false })
        .limit(100),
    ]);

    if (receiptsRes.error) {
      return NextResponse.json({ error: receiptsRes.error.message }, { status: 500 });
    }

    return NextResponse.json({
      receipts: receiptsRes.data ?? [],
      creditNotes: notesRes.data ?? [],
    });
  } catch {
    return NextResponse.json({ error: 'Unauthorized: invalid or expired session.' }, { status: 401 });
  }
}
