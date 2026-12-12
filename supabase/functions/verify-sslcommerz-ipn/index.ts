// @ts-nocheck
// SKAVIA SSLCommerz IPN Verification & Settlement Edge Function
// Implements SSLCommerz Documented IPN & Transaction Validation API
// Security: Zero client-trust, server-side bank verification, atomic settlement via service_role

declare const Deno: any;

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

function timingSafeEqualString(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const ab = enc.encode(a);
  const bb = enc.encode(b);
  if (ab.length !== bb.length) return false;
  let diff = 0;
  for (let i = 0; i < ab.length; i++) {
    diff |= ab[i] ^ bb[i];
  }
  return diff === 0;
}

// Pure RFC-1321 MD5 implementation for SSLCommerz verify_sign validation in Deno Edge runtime.
function md5Hex(input: string): string {
  const bytes = new TextEncoder().encode(input);
  const len = bytes.length;
  const wordCount = (((len + 8) >> 6) + 1) * 16;
  const words = new Uint32Array(wordCount);
  for (let i = 0; i < len; i++) {
    words[i >> 2] |= bytes[i] << ((i % 4) * 8);
  }
  words[len >> 2] |= 0x80 << ((len % 4) * 8);
  words[wordCount - 2] = (len * 8) >>> 0;
  words[wordCount - 1] = Math.floor((len * 8) / 0x100000000);

  const s = [
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
  ];
  const k = new Uint32Array(64);
  for (let i = 0; i < 64; i++) {
    k[i] = Math.floor(Math.abs(Math.sin(i + 1)) * 0x100000000) >>> 0;
  }

  let a0 = 0x67452301;
  let b0 = 0xefcdab89;
  let c0 = 0x98badcfe;
  let d0 = 0x10325476;

  for (let chunk = 0; chunk < wordCount; chunk += 16) {
    let a = a0;
    let b = b0;
    let c = c0;
    let d = d0;
    for (let i = 0; i < 64; i++) {
      let f = 0;
      let g = 0;
      if (i < 16) {
        f = (b & c) | (~b & d);
        g = i;
      } else if (i < 32) {
        f = (d & b) | (~d & c);
        g = (5 * i + 1) % 16;
      } else if (i < 48) {
        f = b ^ c ^ d;
        g = (3 * i + 5) % 16;
      } else {
        f = c ^ (b | ~d);
        g = (7 * i) % 16;
      }
      const temp = d;
      d = c;
      c = b;
      const sum = (a + f + k[i] + words[chunk + g]) >>> 0;
      const rot = ((sum << s[i]) | (sum >>> (32 - s[i]))) >>> 0;
      b = (b + rot) >>> 0;
      a = temp;
    }
    a0 = (a0 + a) >>> 0;
    b0 = (b0 + b) >>> 0;
    c0 = (c0 + c) >>> 0;
    d0 = (d0 + d) >>> 0;
  }

  const out = [a0, b0, c0, d0];
  return out
    .map((w) =>
      [0, 8, 16, 24]
        .map((shift) => ((w >>> shift) & 0xff).toString(16).padStart(2, "0"))
        .join("")
    )
    .join("");
}

function verifySslCommerzSignature(
  fields: Record<string, string>,
  storePasswd: string
): boolean {
  const verifySign = (fields.verify_sign || "").trim().toLowerCase();
  const verifyKeyRaw = (fields.verify_key || "").trim();
  if (!verifySign || !verifyKeyRaw) return false;

  const keys = verifyKeyRaw
    .split(",")
    .map((k) => k.trim())
    .filter(Boolean);
  if (keys.length === 0) return false;

  const kv: Record<string, string> = {};
  for (const key of keys) {
    kv[key] = fields[key] ?? "";
  }
  kv.store_passwd = md5Hex(storePasswd);

  const hashString = Object.keys(kv)
    .sort()
    .map((key) => `${key}=${kv[key]}`)
    .join("&");
  const expected = md5Hex(hashString);
  return timingSafeEqualString(expected, verifySign);
}

const ipnRateMap = new Map<string, { count: number; resetAt: number }>();

function checkIpnRateLimit(clientKey: string): boolean {
  const now = Date.now();
  const current = ipnRateMap.get(clientKey);
  if (!current || now >= current.resetAt) {
    ipnRateMap.set(clientKey, { count: 1, resetAt: now + 60_000 });
    return true;
  }
  if (current.count >= 120) return false;
  current.count += 1;
  return true;
}

function buildCorsHeaders(req: Request): Record<string, string> {
  const webOrigin = (
    Deno.env.get("SKAVIA_WEB_ORIGIN") || "https://skavia-bd.vercel.app"
  ).replace(/\/+$/, "");
  const allowedOrigins = (
    Deno.env.get("ALLOWED_ORIGINS") || webOrigin
  )
    .split(",")
    .map((s: string) => s.trim().replace(/\/+$/, ""))
    .filter(Boolean);
  const origin = (req.headers.get("origin") || "").replace(/\/+$/, "");
  const headers: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
  if (origin && allowedOrigins.includes(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

async function logWebhookEvent(
  supabase: any,
  params: {
    eventKey: string;
    eventType: string;
    payload: Record<string, unknown>;
    signatureVerified: boolean;
    processingStatus: "Received" | "Processed" | "Ignored" | "Failed";
    errorMessage?: string | null;
  }
) {
  try {
    await supabase.from("webhook_events").upsert(
      {
        provider: "sslcommerz",
        event_key: params.eventKey.slice(0, 160),
        event_type: params.eventType.slice(0, 80),
        payload: params.payload,
        signature_verified: params.signatureVerified,
        processing_status: params.processingStatus,
        error_message: params.errorMessage ?? null,
        processed_at: new Date().toISOString(),
      },
      { onConflict: "provider,event_key" }
    );
  } catch (_) {
    // Non-blocking audit logging
  }
}

interface SslCommerzValidationResponse {
  status: string;
  store_id?: string;
  tran_date?: string;
  tran_id?: string;
  val_id?: string;
  amount?: string;
  store_amount?: string;
  currency?: string;
  bank_tran_id?: string;
  card_type?: string;
  card_no?: string;
  card_issuer?: string;
  card_brand?: string;
  card_issuer_country?: string;
  value_a?: string;
  value_b?: string;
  value_c?: string;
  value_d?: string;
  error?: string;
}

Deno.serve(async (req: Request) => {
  const corsHeaders = buildCorsHeaders(req);
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(
      JSON.stringify({ error: "Method not allowed" }),
      { status: 405, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  try {
    // 1. Resolve Server-Side Environment Secrets
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const storeId = Deno.env.get("SSLCOMMERZ_STORE_ID");
    const storePasswd = Deno.env.get("SSLCOMMERZ_STORE_PASSWD");
    const isSandbox = Deno.env.get("SSLCOMMERZ_IS_SANDBOX") !== "false"; // default to sandbox

    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return new Response(
        JSON.stringify({ error: "Server configuration error: missing Supabase credentials" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!storeId || !storePasswd) {
      return new Response(
        JSON.stringify({ error: "Server configuration error: missing SSLCommerz store credentials" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const xffParts = (req.headers.get("x-forwarded-for") || "")
      .split(",")
      .map((s: string) => s.trim())
      .filter(Boolean);
    const clientIp =
      req.headers.get("cf-connecting-ip") ||
      (xffParts.length > 0 ? xffParts[xffParts.length - 1] : "") ||
      "unknown";
    if (!checkIpnRateLimit(clientIp)) {
      return new Response(
        JSON.stringify({ error: "Rate limit exceeded." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Initialize privileged backend Supabase client
    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey);

    // 2. Parse Incoming Payload (Supports JSON or URL-encoded Form POST from SSLCommerz IPN)
    let valId = "";
    let tranId = "";
    let paymentId = "";
    let ipnStatus = "";
    const rawFields: Record<string, string> = {};

    const contentType = req.headers.get("content-type") || "";
    if (contentType.includes("application/json")) {
      const body = await req.json();
      for (const [k, v] of Object.entries(body || {})) {
        if (v !== null && v !== undefined) rawFields[k] = String(v);
      }
      valId = rawFields.val_id || "";
      tranId = rawFields.tran_id || "";
      paymentId = rawFields.payment_id || rawFields.value_a || "";
      ipnStatus = (rawFields.status || "").toUpperCase();
    } else if (contentType.includes("application/x-www-form-urlencoded")) {
      const formData = await req.formData();
      for (const [k, v] of formData.entries()) {
        rawFields[k] = String(v ?? "");
      }
      valId = rawFields.val_id || "";
      tranId = rawFields.tran_id || "";
      paymentId = rawFields.value_a || rawFields.payment_id || "";
      ipnStatus = (rawFields.status || "").toUpperCase();
    } else {
      const url = new URL(req.url);
      for (const [k, v] of url.searchParams.entries()) {
        rawFields[k] = v;
      }
      valId = rawFields.val_id || "";
      tranId = rawFields.tran_id || "";
      paymentId = rawFields.payment_id || rawFields.value_a || "";
      ipnStatus = (rawFields.status || "").toUpperCase();
    }

    const authHeader = req.headers.get("authorization") || "";
    const bearerToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    const hasServiceBearer = Boolean(bearerToken && timingSafeEqualString(bearerToken, supabaseServiceRoleKey));
    const hasVerifyFields = Boolean(rawFields.verify_sign && rawFields.verify_key);
    const ipnSignatureValid = hasVerifyFields
      ? verifySslCommerzSignature(rawFields, storePasswd)
      : false;

    if (hasVerifyFields && !ipnSignatureValid && !hasServiceBearer) {
      await logWebhookEvent(supabase, {
        eventKey: `${ipnStatus || "UNKNOWN"}:${paymentId || tranId || Date.now()}`,
        eventType: "ipn_invalid_signature",
        payload: { payment_id: paymentId, tran_id: tranId, status: ipnStatus },
        signatureVerified: false,
        processingStatus: "Ignored",
        errorMessage: "SSLCommerz verify_sign check failed",
      });
      return new Response(
        JSON.stringify({ success: false, error: "INVALID_SIGNATURE", message: "Invalid SSLCommerz IPN signature." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if ((ipnStatus === "FAILED" || ipnStatus === "CANCELLED") && paymentId) {
      if (!tranId) {
        return new Response(
          JSON.stringify({
            success: false,
            error: "TRAN_ID_REQUIRED",
            message: "Matching tran_id is required to transition a pending payment to Failed or Cancelled.",
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      if (!hasServiceBearer && !ipnSignatureValid) {
        const validationHost = isSandbox
          ? "https://sandbox.sslcommerz.com"
          : "https://securepay.sslcommerz.com";
        const queryUrl =
          `${validationHost}/validator/api/merchantTransIDvalidationAPI.php?tran_id=${encodeURIComponent(tranId)}` +
          `&store_id=${encodeURIComponent(storeId)}&store_passwd=${encodeURIComponent(storePasswd)}&format=json`;
        let gatewayConfirmedNonSuccess = false;
        try {
          const checkRes = await fetch(queryUrl, { method: "GET" });
          if (checkRes.ok) {
            const checkJson = await checkRes.json();
            const elements = Array.isArray(checkJson?.element) ? checkJson.element : [];
            const matching = elements.find((e: any) => e?.tran_id === tranId);
            const gwStatus = String(matching?.status || "").toUpperCase();
            if (gwStatus === "FAILED" || gwStatus === "CANCELLED") {
              gatewayConfirmedNonSuccess = true;
            }
          }
        } catch (_) {
          gatewayConfirmedNonSuccess = false;
        }
        if (!gatewayConfirmedNonSuccess) {
          await logWebhookEvent(supabase, {
            eventKey: `${ipnStatus}:${paymentId}:${tranId}:unverified`,
            eventType: `ipn_${ipnStatus.toLowerCase()}_unauthorized`,
            payload: { payment_id: paymentId, tran_id: tranId, status: ipnStatus },
            signatureVerified: false,
            processingStatus: "Ignored",
            errorMessage: "Rejected unverified FAILED/CANCELLED transition without signature, service role, or gateway confirmation",
          });
          return new Response(
            JSON.stringify({ success: false, error: "UNAUTHORIZED_FAILURE_IPN" }),
            { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
          );
        }
      }

      const { data: pendingPay, error: lookupErr } = await supabase
        .from("payments")
        .select("payment_id, tran_id, status")
        .eq("payment_id", paymentId)
        .maybeSingle();

      if (lookupErr || !pendingPay) {
        return new Response(
          JSON.stringify({ success: false, error: "PAYMENT_NOT_FOUND" }),
          { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      if (!pendingPay.tran_id || pendingPay.tran_id !== tranId) {
        await logWebhookEvent(supabase, {
          eventKey: `${ipnStatus}:${paymentId}:${tranId}`,
          eventType: `ipn_${ipnStatus.toLowerCase()}_rejected`,
          payload: { payment_id: paymentId, tran_id: tranId, status: ipnStatus },
          signatureVerified: hasServiceBearer || ipnSignatureValid,
          processingStatus: "Ignored",
          errorMessage: "tran_id mismatch on failure/cancellation IPN",
        });
        return new Response(
          JSON.stringify({ success: false, error: "TRAN_ID_MISMATCH" }),
          { status: 409, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      if (pendingPay.status === "Pending") {
        await supabase
          .from("payments")
          .update({ status: ipnStatus === "CANCELLED" ? "Cancelled" : "Failed" })
          .eq("payment_id", paymentId)
          .eq("tran_id", tranId)
          .eq("status", "Pending");
      }

      await logWebhookEvent(supabase, {
        eventKey: `${ipnStatus}:${paymentId}:${tranId}`,
        eventType: `ipn_${ipnStatus.toLowerCase()}`,
        payload: { payment_id: paymentId, tran_id: tranId, status: ipnStatus },
        signatureVerified: ipnSignatureValid || hasServiceBearer,
        processingStatus: "Processed",
      });

      return new Response(
        JSON.stringify({ success: false, status: ipnStatus, payment_id: paymentId }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!valId) {
      return new Response(
        JSON.stringify({ error: "Missing required validation ID (val_id)" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Query Official SSLCommerz Transaction Validation API
    const validationHost = isSandbox
      ? "https://sandbox.sslcommerz.com"
      : "https://securepay.sslcommerz.com";
    
    const validationUrl = `${validationHost}/validator/api/validationserverAPI.php?val_id=${encodeURIComponent(
      valId
    )}&store_id=${encodeURIComponent(storeId)}&store_passwd=${encodeURIComponent(
      storePasswd
    )}&format=json`;

    const gatewayResponse = await fetch(validationUrl, { method: "GET" });
    if (!gatewayResponse.ok) {
      return new Response(
        JSON.stringify({ error: "Failed to communicate with SSLCommerz validation API" }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const gatewayData: SslCommerzValidationResponse = await gatewayResponse.json();

    // 4. Validate Gateway Response Authenticity & State
    const isValidStatus =
      gatewayData.status === "VALID" || gatewayData.status === "VALIDATED";

    if (!isValidStatus) {
      return new Response(
        JSON.stringify({
          error: "Transaction validation failed at gateway",
          gateway_status: gatewayData.status,
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 5. Match Currency & Numeric Amount
    if (gatewayData.currency !== "BDT") {
      return new Response(
        JSON.stringify({ error: "Currency mismatch: expected BDT" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const verifiedAmount = parseFloat(gatewayData.amount || "0");
    if (isNaN(verifiedAmount) || verifiedAmount <= 0) {
      return new Response(
        JSON.stringify({ error: "Invalid payment amount returned by gateway" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 6. Resolve Target Payment ID & Enforce Transaction / Payer / Store Binding
    if (gatewayData.store_id && gatewayData.store_id !== storeId) {
      return new Response(
        JSON.stringify({ error: "Store ID mismatch on gateway validation response" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (gatewayData.value_a && paymentId && gatewayData.value_a !== paymentId) {
      return new Response(
        JSON.stringify({
          error: "Payment correlation mismatch between callback and verified gateway payload",
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const targetPaymentId = gatewayData.value_a || paymentId;
    if (!targetPaymentId) {
      return new Response(
        JSON.stringify({
          error: "Missing payment correlation ID (value_a / payment_id) in gateway callback",
          tran_id: gatewayData.tran_id || tranId || null,
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const { data: expectedPayment, error: expectedPaymentErr } = await supabase
      .from("payments")
      .select("payment_id, tran_id, client_id, status, total_amount")
      .eq("payment_id", targetPaymentId)
      .maybeSingle();

    if (expectedPaymentErr) {
      return new Response(
        JSON.stringify({ error: "Failed looking up payment session" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!expectedPayment) {
      return new Response(
        JSON.stringify({
          success: false,
          error: "PAYMENT_NOT_FOUND",
          message: "Payment record was not found.",
        }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Bind the gateway-validated amount to the exact server-created checkout.
    // The settlement RPC is intentionally service-role-only, but its historic
    // tolerance is wider for legacy callers; this public callback must reject
    // even a one-taka mismatch before it can request settlement.
    const expectedAmount = Number(expectedPayment.total_amount);
    if (
      !Number.isFinite(expectedAmount) ||
      expectedAmount <= 0 ||
      Math.abs(expectedAmount - verifiedAmount) > 0.005
    ) {
      return new Response(
        JSON.stringify({
          success: false,
          error: "AMOUNT_MISMATCH",
          message: "Verified gateway amount does not match the server-created payment amount.",
        }),
        { status: 409, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (
      expectedPayment.tran_id &&
      gatewayData.tran_id &&
      gatewayData.tran_id !== expectedPayment.tran_id
    ) {
      return new Response(
        JSON.stringify({
          success: false,
          error: "TRAN_ID_MISMATCH",
          message: "Verified gateway tran_id does not match the SKAVIA payment session.",
        }),
        { status: 409, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (
      expectedPayment.client_id &&
      gatewayData.value_b &&
      gatewayData.value_b !== expectedPayment.client_id
    ) {
      return new Response(
        JSON.stringify({
          success: false,
          error: "PAYER_MISMATCH",
          message: "Verified gateway payer identity does not match payment owner.",
        }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 7. Invoke Backend Settlement RPC (Atomically updates payment, creates transaction & invoice, holds escrow)
    const { data: settlementResult, error: settlementError } = await supabase.rpc(
      "complete_payment_transaction",
      {
        p_payment_id: targetPaymentId,
        p_gateway_name: gatewayData.card_type || "sslcommerz",
        p_gateway_tx_id: gatewayData.bank_tran_id || tranId || valId,
        p_val_id: valId,
        p_verified_amount: verifiedAmount,
        p_bank_tran_id: gatewayData.bank_tran_id || null,
        p_raw_payload: gatewayData,
      }
    );

    if (settlementError) {
      await logWebhookEvent(supabase, {
        eventKey: valId,
        eventType: "ipn_validation",
        payload: { payment_id: targetPaymentId, val_id: valId, tran_id: gatewayData.tran_id || tranId },
        signatureVerified: ipnSignatureValid || hasServiceBearer,
        processingStatus: "Failed",
        errorMessage: settlementError.message,
      });
      return new Response(
        JSON.stringify({ error: "Settlement execution error" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!settlementResult || settlementResult.success === false) {
      const errorCode = settlementResult?.error_code || "SETTLEMENT_REJECTED";
      const statusCode = errorCode === "PAYMENT_NOT_FOUND" ? 404 : 400;
      await logWebhookEvent(supabase, {
        eventKey: valId,
        eventType: "ipn_validation",
        payload: { payment_id: targetPaymentId, val_id: valId, tran_id: gatewayData.tran_id || tranId, error_code: errorCode },
        signatureVerified: ipnSignatureValid || hasServiceBearer,
        processingStatus: "Failed",
        errorMessage: settlementResult?.message || errorCode,
      });
      return new Response(
        JSON.stringify({
          success: false,
          error: errorCode,
          message: settlementResult?.message || "Payment settlement was rejected by backend validation.",
          result: settlementResult ?? null,
        }),
        { status: statusCode, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    await logWebhookEvent(supabase, {
      eventKey: valId,
      eventType: "ipn_settlement_completed",
      payload: {
        payment_id: targetPaymentId,
        val_id: valId,
        tran_id: gatewayData.tran_id || tranId,
        amount: verifiedAmount,
        currency: gatewayData.currency,
      },
      signatureVerified: ipnSignatureValid || hasServiceBearer,
      processingStatus: "Processed",
    });

    // 8. Return Success to SSLCommerz / Client Listener
    return new Response(
      JSON.stringify({
        success: true,
        message: "Payment successfully verified and settled.",
        result: settlementResult,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (_err: any) {
    return new Response(
      JSON.stringify({ error: "Internal error processing payment verification" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
