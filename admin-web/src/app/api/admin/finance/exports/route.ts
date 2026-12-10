import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { getServerEnvConfig } from '@/server/config/env';
import { withAdminRoute } from '@/server/http/guard';

function csvCell(value: unknown): string {
  let str = value === null || value === undefined ? '' : String(value);
  if (/^[=+\-@\t\r]/.test(str)) {
    str = `'${str}`;
  }
  return `"${str.replaceAll('"', '""')}"`;
}

function toCsv(headers: string[], rows: Array<Array<unknown>>): string {
  return [
    headers.map(csvCell).join(','),
    ...rows.map((row) => row.map(csvCell).join(',')),
  ].join('\r\n');
}

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'payment.view' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const dataset = (url.searchParams.get('dataset') || 'payments').toLowerCase();
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );

    const snap = await repo.getFinanceSnapshot(branchFilter);

    if (dataset === 'payouts') {
      const csv = toCsv(
        ['payout_id', 'worker_name', 'channel', 'destination_masked', 'amount', 'status', 'created_at', 'processed_at'],
        snap.payoutRequests.map((p) => [
          p.payout_id,
          p.worker_name,
          p.channel,
          p.destination_masked,
          p.amount,
          p.status,
          p.created_at,
          p.processed_at,
        ])
      );
      return new NextResponse(csv, {
        status: 200,
        headers: {
          'Content-Type': 'text/csv; charset=utf-8',
          'Content-Disposition': 'attachment; filename="skavia-payouts.csv"',
          'Cache-Control': 'no-store',
        },
      });
    }

    if (dataset === 'refunds') {
      const csv = toCsv(
        ['refund_id', 'payment_id', 'requested_refund_amount', 'approved_refund_amount', 'reason', 'status', 'gateway_refund_id', 'created_at', 'refunded_at'],
        snap.refundRequests.map((r) => [
          r.refund_id,
          r.payment_id,
          r.refund_amount,
          r.approved_refund_amount,
          r.reason,
          r.status,
          r.gateway_refund_id,
          r.created_at,
          r.refunded_at,
        ])
      );
      return new NextResponse(csv, {
        status: 200,
        headers: {
          'Content-Type': 'text/csv; charset=utf-8',
          'Content-Disposition': 'attachment; filename="skavia-refunds.csv"',
          'Cache-Control': 'no-store',
        },
      });
    }

    if (dataset === 'receipts' || dataset === 'credit_notes') {
      const cfg = getServerEnvConfig();
      if (!cfg.isTestHarness && cfg.supabaseUrl && cfg.supabaseServiceRoleKey) {
        const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
          auth: { persistSession: false, autoRefreshToken: false },
        });
        if (dataset === 'receipts') {
          const { data: receipts } = await db
            .from('payment_receipts')
            .select('receipt_number, payment_id, client_id, amount_bdt, currency, payment_method, gateway_tx_id, status, paid_at')
            .order('paid_at', { ascending: false })
            .limit(500);
          const csv = toCsv(
            ['receipt_number', 'payment_id', 'client_id', 'amount_bdt', 'currency', 'payment_method', 'gateway_tx_id', 'status', 'paid_at'],
            (receipts ?? []).map((r) => [
              r.receipt_number,
              r.payment_id,
              r.client_id,
              r.amount_bdt,
              r.currency,
              r.payment_method,
              r.gateway_tx_id,
              r.status,
              r.paid_at,
            ])
          );
          return new NextResponse(csv, {
            status: 200,
            headers: {
              'Content-Type': 'text/csv; charset=utf-8',
              'Content-Disposition': 'attachment; filename="skavia-receipts.csv"',
              'Cache-Control': 'no-store',
            },
          });
        }
        const { data: notes } = await db
          .from('credit_notes')
          .select('credit_note_number, refund_request_id, payment_id, client_id, refund_amount, currency, gateway_refund_id, reason, issued_at')
          .order('issued_at', { ascending: false })
          .limit(500);
        const csv = toCsv(
          ['credit_note_number', 'refund_request_id', 'payment_id', 'client_id', 'refund_amount', 'currency', 'gateway_refund_id', 'reason', 'issued_at'],
          (notes ?? []).map((n) => [
            n.credit_note_number,
            n.refund_request_id,
            n.payment_id,
            n.client_id,
            n.refund_amount,
            n.currency,
            n.gateway_refund_id,
            n.reason,
            n.issued_at,
          ])
        );
        return new NextResponse(csv, {
          status: 200,
          headers: {
            'Content-Type': 'text/csv; charset=utf-8',
            'Content-Disposition': 'attachment; filename="skavia-credit-notes.csv"',
            'Cache-Control': 'no-store',
          },
        });
      }
    }

    const csv = toCsv(
      ['payment_id', 'client_name', 'branch_id', 'invoice_number', 'total_amount', 'skavia_fee', 'status', 'gateway_name', 'gateway_tx_id', 'paid_at'],
      snap.payments.map((p) => [
        p.payment_id,
        p.client_name,
        p.branch_id,
        p.invoice_number,
        p.total_amount,
        p.skavia_fee,
        p.status,
        p.gateway_name,
        p.gateway_tx_id,
        p.paid_at,
      ])
    );
    return new NextResponse(csv, {
      status: 200,
      headers: {
        'Content-Type': 'text/csv; charset=utf-8',
        'Content-Disposition': 'attachment; filename="skavia-payments.csv"',
        'Cache-Control': 'no-store',
      },
    });
  });
}
