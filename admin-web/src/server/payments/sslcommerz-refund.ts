import { getServerEnvConfig } from '@/server/config/env';

export interface SslCommerzRefundInput {
  bankTranId: string;
  refundAmount: number;
  refundRemarks: string;
  refeId: string;
}

export interface SslCommerzRefundResult {
  success: boolean;
  apiConnect: string;
  gatewayStatus: string;
  refundRefId: string | null;
  errorReason: string | null;
  raw: Record<string, unknown> | null;
}

/**
 * Initiates an official SSLCommerz v4 merchant refund via `merchantTransIDvalidationAPI.php`.
 * Credentials stay strictly server-side in `SSLCOMMERZ_STORE_ID` / `SSLCOMMERZ_STORE_PASSWD`.
 */
export async function executeSslCommerzRefund(
  input: SslCommerzRefundInput,
  fetchImpl: typeof fetch = fetch
): Promise<SslCommerzRefundResult> {
  const cfg = getServerEnvConfig();
  if (!cfg.sslCommerzStoreId || !cfg.sslCommerzStorePasswd) {
    return {
      success: false,
      apiConnect: 'NOT_CONFIGURED',
      gatewayStatus: 'failed',
      refundRefId: null,
      errorReason:
        'SSLCommerz server credentials (SSLCOMMERZ_STORE_ID / SSLCOMMERZ_STORE_PASSWD) are not configured.',
      raw: null,
    };
  }

  const bankTranId = input.bankTranId.trim();
  if (!bankTranId) {
    return {
      success: false,
      apiConnect: 'INVALID_REQUEST',
      gatewayStatus: 'failed',
      refundRefId: null,
      errorReason: 'Missing bank_tran_id on original payment transaction.',
      raw: null,
    };
  }

  const baseHost = cfg.sslCommerzIsSandbox
    ? 'https://sandbox.sslcommerz.com'
    : 'https://securepay.sslcommerz.com';

  const qs = new URLSearchParams({
    store_id: cfg.sslCommerzStoreId,
    store_passwd: cfg.sslCommerzStorePasswd,
    bank_tran_id: bankTranId,
    refund_amount: input.refundAmount.toFixed(2),
    refund_remarks: input.refundRemarks.slice(0, 200),
    refe_id: input.refeId.slice(0, 64),
    v: '1',
    format: 'json',
  });

  const url = `${baseHost}/validator/api/merchantTransIDvalidationAPI.php?${qs.toString()}`;

  try {
    const res = await fetchImpl(url, { method: 'GET', cache: 'no-store' });
    const text = await res.text();
    let parsed: Record<string, unknown> = {};
    try {
      parsed = JSON.parse(text) as Record<string, unknown>;
    } catch {
      parsed = { rawText: text };
    }

    const apiConnect = String(parsed.API_Connect ?? '');
    const status = String(parsed.status ?? '').toLowerCase();
    const refundRefId = parsed.refund_ref_id ? String(parsed.refund_ref_id) : null;
    const errorReason = parsed.errorReason ? String(parsed.errorReason) : null;

    const ok = res.ok && apiConnect === 'DONE' && status === 'success' && Boolean(refundRefId);
    return {
      success: ok,
      apiConnect: apiConnect || `HTTP_${res.status}`,
      gatewayStatus: status || 'failed',
      refundRefId,
      errorReason: ok
        ? null
        : errorReason || `SSLCommerz refund rejected (API_Connect=${apiConnect}, status=${status})`,
      raw: parsed,
    };
  } catch (err) {
    return {
      success: false,
      apiConnect: 'NETWORK_ERROR',
      gatewayStatus: 'failed',
      refundRefId: null,
      errorReason: err instanceof Error ? err.message : String(err),
      raw: null,
    };
  }
}
