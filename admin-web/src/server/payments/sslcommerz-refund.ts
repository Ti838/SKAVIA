import { getServerEnvConfig } from '@/server/config/env';

export interface SslCommerzRefundInput {
  bankTranId: string;
  refundAmount: number;
  refundRemarks: string;
  refeId: string;
  refundTransId: string;
}

export interface SslCommerzRefundResult {
  success: boolean;
  apiConnect: string;
  gatewayStatus: string;
  refundRefId: string | null;
  errorReason: string | null;
  raw: Record<string, unknown> | null;
}

export interface SslCommerzRefundStatusResult {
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

  const refundTransId = input.refundTransId.trim();
  if (!Number.isFinite(input.refundAmount) || input.refundAmount <= 0 || refundTransId.length < 1 || refundTransId.length > 30) {
    return {
      success: false,
      apiConnect: 'INVALID_REQUEST',
      gatewayStatus: 'failed',
      refundRefId: null,
      errorReason: 'Refund amount and a unique refund_trans_id (1-30 characters) are required.',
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
    refund_trans_id: refundTransId,
    refund_amount: input.refundAmount.toFixed(2),
    refund_remarks: input.refundRemarks.slice(0, 200),
    refe_id: input.refeId.slice(0, 50),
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

    const apiConnect = String(parsed.APIConnect ?? parsed.API_Connect ?? '');
    const status = String(parsed.status ?? '').toLowerCase();
    const refundRefId = parsed.refund_ref_id ? String(parsed.refund_ref_id) : null;
    const errorReason = parsed.errorReason ? String(parsed.errorReason) : null;

    const ok =
      res.ok &&
      apiConnect === 'DONE' &&
      (status === 'success' || status === 'processing');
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

/** Queries SSLCommerz after initiation; ledger settlement must wait for `refunded`. */
export async function querySslCommerzRefundStatus(
  refundRefId: string,
  fetchImpl: typeof fetch = fetch
): Promise<SslCommerzRefundStatusResult> {
  const cfg = getServerEnvConfig();
  if (!cfg.sslCommerzStoreId || !cfg.sslCommerzStorePasswd) {
    return {
      success: false,
      apiConnect: 'NOT_CONFIGURED',
      gatewayStatus: 'unknown',
      refundRefId: null,
      errorReason: 'SSLCommerz server credentials are not configured.',
      raw: null,
    };
  }

  const cleanRefundRefId = refundRefId.trim();
  if (!cleanRefundRefId) {
    return {
      success: false,
      apiConnect: 'INVALID_REQUEST',
      gatewayStatus: 'unknown',
      refundRefId: null,
      errorReason: 'A gateway refund reference is required to query status.',
      raw: null,
    };
  }

  const baseHost = cfg.sslCommerzIsSandbox
    ? 'https://sandbox.sslcommerz.com'
    : 'https://securepay.sslcommerz.com';
  const qs = new URLSearchParams({
    store_id: cfg.sslCommerzStoreId,
    store_passwd: cfg.sslCommerzStorePasswd,
    refund_ref_id: cleanRefundRefId,
    format: 'json',
  });

  try {
    const res = await fetchImpl(
      `${baseHost}/validator/api/merchantTransIDvalidationAPI.php?${qs.toString()}`,
      { method: 'GET', cache: 'no-store' }
    );
    const text = await res.text();
    let parsed: Record<string, unknown> = {};
    try {
      parsed = JSON.parse(text) as Record<string, unknown>;
    } catch {
      parsed = { rawText: text };
    }

    const apiConnect = String(parsed.APIConnect ?? parsed.API_Connect ?? '');
    const status = String(parsed.status ?? '').toLowerCase();
    const returnedRefundRefId = parsed.refund_ref_id
      ? String(parsed.refund_ref_id)
      : cleanRefundRefId;
    const success = res.ok && apiConnect === 'DONE' && status.length > 0;
    return {
      success,
      apiConnect: apiConnect || `HTTP_${res.status}`,
      gatewayStatus: status || 'unknown',
      refundRefId: returnedRefundRefId,
      errorReason: success ? null : String(parsed.errorReason ?? 'SSLCommerz refund status query failed.'),
      raw: parsed,
    };
  } catch (err) {
    return {
      success: false,
      apiConnect: 'NETWORK_ERROR',
      gatewayStatus: 'unknown',
      refundRefId: cleanRefundRefId,
      errorReason: err instanceof Error ? err.message : String(err),
      raw: null,
    };
  }
}
