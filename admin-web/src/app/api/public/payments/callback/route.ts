import { createClient } from '@supabase/supabase-js';
import { getServerEnvConfig } from '@/server/config/env';
import { sendPaymentReceiptEmail } from '@/server/services/email';

export const dynamic = 'force-dynamic';

function escapeHtml(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

function renderCallbackPage(params: {
  status: 'success' | 'fail' | 'cancel';
  paymentId: string;
  verified: boolean;
  message: string;
}) {
  const title =
    params.status === 'success'
      ? params.verified
        ? 'Payment Verified & Recorded'
        : 'Payment Submitted — Verifying'
      : params.status === 'cancel'
        ? 'Payment Cancelled'
        : 'Payment Failed';

  const color =
    params.status === 'success' ? '#059669' : params.status === 'cancel' ? '#D97706' : '#DC2626';

  const safeStatus = escapeHtml(params.status);
  const safePaymentId = escapeHtml(params.paymentId);
  const safeMessage = escapeHtml(params.message);

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>${escapeHtml(title)} — SKAVIA</title>
  <style>
    body { font-family: system-ui, -apple-system, sans-serif; margin: 0; padding: 24px; background: #0f172a; color: #f8fafc; display: grid; place-items: center; min-height: 100vh; }
    .card { max-width: 420px; width: 100%; background: #1e293b; border-radius: 18px; padding: 28px; text-align: center; border: 1px solid rgba(255,255,255,0.08); }
    .badge { display: inline-block; padding: 6px 14px; border-radius: 999px; font-size: 12px; font-weight: 700; background: ${color}; color: #fff; margin-bottom: 14px; }
    h1 { font-size: 20px; margin: 0 0 10px; }
    p { font-size: 14px; color: #cbd5e1; line-height: 1.5; margin: 0 0 18px; }
    code { display: block; background: #0f172a; padding: 8px 10px; border-radius: 8px; font-size: 12px; color: #93c5fd; word-break: break-all; }
  </style>
</head>
<body data-skavia-payment-status="${safeStatus}" data-skavia-payment-id="${safePaymentId}" data-skavia-verified="${params.verified ? '1' : '0'}">
  <div class="card">
    <div class="badge">${safeStatus.toUpperCase()}</div>
    <h1>${escapeHtml(title)}</h1>
    <p>${safeMessage}</p>
    ${safePaymentId ? `<code>Payment ID: ${safePaymentId}</code>` : ''}
  </div>
</body>
</html>`;
}

async function handleGatewayRedirect(req: Request): Promise<Response> {
  const url = new URL(req.url);
  let status = (url.searchParams.get('status') || 'fail').toLowerCase();
  let paymentId = url.searchParams.get('paymentId') || '';
  let valId = url.searchParams.get('val_id') || '';
  let tranId = url.searchParams.get('tran_id') || '';

  if (req.method === 'POST') {
    try {
      const contentType = req.headers.get('content-type') || '';
      if (contentType.includes('application/x-www-form-urlencoded') || contentType.includes('multipart/form-data')) {
        const form = await req.formData();
        valId = String(form.get('val_id') || valId);
        tranId = String(form.get('tran_id') || tranId);
        paymentId = String(form.get('value_a') || form.get('payment_id') || paymentId);
        const gatewayStatus = String(form.get('status') || '').toUpperCase();
        if (gatewayStatus === 'VALID' || gatewayStatus === 'VALIDATED') {
          status = 'success';
        } else if (gatewayStatus === 'CANCELLED') {
          status = 'cancel';
        } else if (gatewayStatus === 'FAILED') {
          status = 'fail';
        }
      }
    } catch {
      // Keep query params
    }
  }

  const normalizedStatus: 'success' | 'fail' | 'cancel' =
    status === 'success' ? 'success' : status === 'cancel' ? 'cancel' : 'fail';

  let verified = false;
  let message =
    normalizedStatus === 'success'
      ? 'Returning to SKAVIA app to confirm settlement...'
      : normalizedStatus === 'cancel'
        ? 'You cancelled the payment session. No charges were applied.'
        : 'Payment was declined or failed at the gateway.';

  if (normalizedStatus === 'success' && valId) {
    try {
      const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
      const ipnRes = await fetch(`${supabaseUrl.replace(/\/+$/, '')}/functions/v1/verify-sslcommerz-ipn`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${supabaseServiceRoleKey}`,
        },
        body: JSON.stringify({
          val_id: valId,
          tran_id: tranId,
          payment_id: paymentId,
          status: 'VALID',
        }),
        cache: 'no-store',
      });
      if (ipnRes.ok) {
        const payload = (await ipnRes.json()) as { success?: boolean };
        if (payload.success) {
          verified = true;
          message = 'Payment verified with SSLCommerz and recorded in SKAVIA ledger.';
          if (paymentId) {
            try {
              const adminDb = createClient(supabaseUrl, supabaseServiceRoleKey, {
                auth: { persistSession: false, autoRefreshToken: false },
              });
              const { data: receipt } = await adminDb
                .from('payment_receipts')
                .select('receipt_id, receipt_number, client_id, amount_bdt, currency, payment_method, gateway_tx_id, paid_at')
                .eq('payment_id', paymentId)
                .maybeSingle();
              if (receipt) {
                const { data: clientUser } = await adminDb
                  .from('users')
                  .select('email, full_name')
                  .eq('user_id', receipt.client_id)
                  .maybeSingle();
                if (clientUser?.email) {
                  const mailRes = await sendPaymentReceiptEmail({
                    to: String(clientUser.email),
                    customerName: String(clientUser.full_name || 'SKAVIA Customer'),
                    receiptNumber: String(receipt.receipt_number),
                    amountBdt: Number(receipt.amount_bdt),
                    currency: String(receipt.currency || 'BDT'),
                    paymentMethod: String(receipt.payment_method || 'SSLCommerz'),
                    gatewayTxId: String(receipt.gateway_tx_id || valId),
                    paidAtIso: String(receipt.paid_at || new Date().toISOString()),
                  });
                  await adminDb
                    .from('payment_receipts')
                    .update({ email_delivery_status: mailRes.status })
                    .eq('receipt_id', receipt.receipt_id);
                }
              }
            } catch {
              // Email dispatch is best-effort after verified settlement
            }
          }
        }
      }
    } catch {
      // IPN listener will settle asynchronously; mobile client polls payments table
    }
  } else if ((normalizedStatus === 'fail' || normalizedStatus === 'cancel') && paymentId) {
    try {
      const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
      await fetch(`${supabaseUrl.replace(/\/+$/, '')}/functions/v1/verify-sslcommerz-ipn`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${supabaseServiceRoleKey}`,
        },
        body: JSON.stringify({
          payment_id: paymentId,
          tran_id: tranId,
          status: normalizedStatus === 'cancel' ? 'CANCELLED' : 'FAILED',
        }),
        cache: 'no-store',
      });
    } catch {
      // Ignore transient update failure
    }
  }

  return new Response(
    renderCallbackPage({
      status: normalizedStatus,
      paymentId,
      verified,
      message,
    }),
    {
      status: 200,
      headers: {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'no-store',
      },
    }
  );
}

export async function GET(req: Request) {
  return handleGatewayRedirect(req);
}

export async function POST(req: Request) {
  return handleGatewayRedirect(req);
}
