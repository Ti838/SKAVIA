// @ts-nocheck
// SKAVIA Server-Side SSLCommerz v4 Checkout Session Initializer
// Security: Verifies Firebase/Supabase caller JWT, calculates amounts & commission
// strictly from PostgreSQL, and keeps SSLCOMMERZ_STORE_ID/PASSWD strictly server-side.

declare const Deno: any;

import { createRemoteJWKSet, jwtVerify } from "https://esm.sh/jose@5.9.6";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const FIREBASE_PROJECT_ID = Deno.env.get("FIREBASE_PROJECT_ID") || "skavia-113a3";
const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"
  )
);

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

function jsonResponse(body: unknown, status = 200, corsHeaders: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function verifyCaller(req: Request): Promise<string | null> {
  const authHeader = req.headers.get("authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return null;
  const token = authHeader.slice(7).trim();
  if (!token) return null;

  try {
    const { payload } = await jwtVerify(token, FIREBASE_JWKS, {
      issuer: `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,
      audience: FIREBASE_PROJECT_ID,
    });
    if (typeof payload.sub === "string" && payload.sub.length > 0) {
      return payload.sub;
    }
  } catch (_) {
    // Fall through to Supabase Auth check
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (supabaseUrl && supabaseAnonKey) {
    try {
      const sb = createClient(supabaseUrl, supabaseAnonKey);
      const { data, error } = await sb.auth.getUser(token);
      if (!error && data?.user?.id) {
        return data.user.id;
      }
    } catch (_) {
      return null;
    }
  }
  return null;
}

function round2(n: number): number {
  return Math.round(n * 100) / 100;
}

/** The validation id of a successful gateway transaction, or null. */
async function findPaidValId(
  isSandbox: boolean,
  storeId: string,
  storePasswd: string,
  tranId: string | null
): Promise<string | null> {
  if (!tranId) return null;
  const host = isSandbox
    ? "https://sandbox.sslcommerz.com"
    : "https://securepay.sslcommerz.com";
  try {
    const res = await fetch(
      `${host}/validator/api/merchantTransIDvalidationAPI.php?tran_id=${encodeURIComponent(tranId)}` +
        `&store_id=${encodeURIComponent(storeId)}&store_passwd=${encodeURIComponent(storePasswd)}&format=json`,
      { signal: AbortSignal.timeout(10000) }
    );
    if (!res.ok) return null;
    const json = await res.json();
    const paid = (Array.isArray(json?.element) ? json.element : []).find(
      (e: any) => e?.tran_id === tranId && ["VALID", "VALIDATED"].includes(String(e?.status || "").toUpperCase())
    );
    return paid?.val_id ? String(paid.val_id) : null;
  } catch (_) {
    return null;
  }
}

Deno.serve(async (req: Request) => {
  const corsHeaders = buildCorsHeaders(req);
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405, corsHeaders);
  }

  let activePaymentId: string | null = null;
  try {
    const callerUid = await verifyCaller(req);
    if (!callerUid) {
      return jsonResponse(
        { error: "Unauthorized: valid Firebase or Supabase session token required." },
        401,
        corsHeaders
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const storeId = Deno.env.get("SSLCOMMERZ_STORE_ID");
    const storePasswd = Deno.env.get("SSLCOMMERZ_STORE_PASSWD");
    const isSandbox = Deno.env.get("SSLCOMMERZ_IS_SANDBOX") !== "false";
    const webOrigin = (
      Deno.env.get("SKAVIA_WEB_ORIGIN") || "https://skavia-bd.vercel.app"
    ).replace(/\/+$/, "");

    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return jsonResponse({ error: "Server missing Supabase credentials" }, 500, corsHeaders);
    }
    if (!storeId || !storePasswd) {
      return jsonResponse({ error: "Server missing SSLCommerz store credentials" }, 500, corsHeaders);
    }

    const body = await req.json();
    const serviceRequestId =
      typeof body.serviceRequestId === "string" && body.serviceRequestId.trim()
        ? body.serviceRequestId.trim()
        : null;
    const rawProjectId =
      typeof body.projectId === "string" && body.projectId.trim()
        ? body.projectId.trim()
        : null;
    const milestoneId =
      typeof body.milestoneId === "string" && body.milestoneId.trim()
        ? body.milestoneId.trim()
        : null;
    const allowedChannels = new Set(["SSLCommerz", "bKash", "Nagad", "Card"]);
    const rawChannel =
      typeof body.preferredChannel === "string" ? body.preferredChannel.trim() : "";
    if (rawChannel && !allowedChannels.has(rawChannel)) {
      return jsonResponse(
        { error: "Unsupported digital payment channel." },
        400,
        corsHeaders
      );
    }
    const preferredChannel = rawChannel || "SSLCommerz";
    const idempotencyKey =
      typeof body.idempotencyKey === "string" && body.idempotencyKey.trim()
        ? body.idempotencyKey.trim()
        : null;
    const productTitle =
      typeof body.serviceTitle === "string" && body.serviceTitle.trim()
        ? body.serviceTitle.trim().slice(0, 120)
        : "SKAVIA Certified Service";

    if (!serviceRequestId && !milestoneId) {
      return jsonResponse(
        {
          error: rawProjectId
            ? "Project checkout requires a milestoneId; project-wide budget payments are disabled."
            : "A serviceRequestId or milestoneId is required for checkout.",
        },
        400,
        corsHeaders
      );
    }
    if (!idempotencyKey || idempotencyKey.length < 8 || idempotencyKey.length > 120 ||
      !/^[A-Za-z0-9._:-]+$/.test(idempotencyKey)) {
      return jsonResponse(
        { error: "A valid idempotencyKey (8-120 letters, digits, or . _ : -) is required." },
        400,
        corsHeaders
      );
    }
    if (serviceRequestId && (milestoneId || rawProjectId)) {
      return jsonResponse(
        { error: "Provide either serviceRequestId or project/milestone target, not both." },
        400,
        corsHeaders
      );
    }

    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey);

    // 1. Resolve authoritative order/deal, category & verify ownership
    let totalAmount = 0;
    let branchId: string | null = null;
    let categoryId: string | null = null;
    let resolvedProjectId: string | null = rawProjectId;

    if (serviceRequestId) {
      const { data: sr, error: srErr } = await supabase
        .from("service_requests")
        .select("service_request_id, requirement_id, client_id, branch_id, agreed_price, agreed_price_accepted_at, negotiation_status, status, payment_status")
        .eq("service_request_id", serviceRequestId)
        .maybeSingle();

      if (srErr || !sr) {
        return jsonResponse({ error: "Service request not found." }, 404, corsHeaders);
      }
      if (sr.client_id !== callerUid) {
        return jsonResponse(
          { error: "Forbidden: you do not own this booking." },
          403,
          corsHeaders
        );
      }
      if (sr.payment_status === "EscrowHeld" || sr.payment_status === "Released" || sr.payment_status === "Paid") {
        return jsonResponse(
          { error: "This booking is already paid and pending OTP completion verification." },
          409,
          corsHeaders
        );
      }
      if (["Cancelled", "Rejected", "Completed"].includes(sr.status || "")) {
        return jsonResponse(
          { error: "Payments are disabled for closed or cancelled bookings." },
          409,
          corsHeaders
        );
      }
      if (sr.payment_status === "CashPending") {
        return jsonResponse(
          { error: "You chose to pay cash on completion for this booking." },
          409,
          corsHeaders
        );
      }
      const negStatus = String(sr.negotiation_status || "None");
      const requiresQuoteAcceptance =
        ["PendingWorkerQuote", "AwaitingCustomerAcceptance", "CounteredByCustomer", "Rejected"].includes(negStatus) ||
        (negStatus === "Agreed" && !sr.agreed_price_accepted_at);
      if (requiresQuoteAcceptance) {
        return jsonResponse(
          {
            error: "Final price must be mutually agreed in booking chat before starting payment.",
            code: "PRICE_AGREEMENT_REQUIRED",
            negotiationStatus: negStatus,
          },
          409,
          corsHeaders
        );
      }
      totalAmount = Number(sr.agreed_price || 0);
      branchId = sr.branch_id || null;
      if (sr.requirement_id) {
        const { data: reqRow } = await supabase
          .from("requirements")
          .select("category_id")
          .eq("requirement_id", sr.requirement_id)
          .maybeSingle();
        categoryId = reqRow?.category_id || null;
      }
    } else if (milestoneId) {
      const { data: ms, error: msErr } = await supabase
        .from("project_milestones")
        .select("milestone_id, project_id, amount_bdt, status, projects!inner(project_id, requirement_id, client_id, branch_id, status)")
        .eq("milestone_id", milestoneId)
        .maybeSingle();

      if (msErr || !ms) {
        return jsonResponse({ error: "Project milestone not found." }, 404, corsHeaders);
      }
      const parentProj: any = Array.isArray(ms.projects) ? ms.projects[0] : ms.projects;
      if (!parentProj || parentProj.client_id !== callerUid) {
        return jsonResponse(
          { error: "Forbidden: you do not own this project milestone." },
          403,
          corsHeaders
        );
      }
      if (rawProjectId && parentProj.project_id !== rawProjectId) {
        return jsonResponse(
          { error: "Milestone does not belong to the specified project." },
          400,
          corsHeaders
        );
      }
      if (["Cancelled", "Completed"].includes(parentProj.status || "")) {
        return jsonResponse(
          { error: "Payments are disabled for closed or cancelled projects." },
          409,
          corsHeaders
        );
      }
      if (["EscrowHeld", "Submitted", "ClientApproved", "Released", "Refunded", "Paid"].includes(ms.status || "")) {
        return jsonResponse(
          { error: "This milestone is already paid or settled." },
          409,
          corsHeaders
        );
      }
      resolvedProjectId = ms.project_id;
      totalAmount = Number(ms.amount_bdt || 0);
      branchId = parentProj.branch_id || null;
      if (parentProj.requirement_id) {
        const { data: reqRow } = await supabase
          .from("requirements")
          .select("category_id")
          .eq("requirement_id", parentProj.requirement_id)
          .maybeSingle();
        categoryId = reqRow?.category_id || null;
      }
    }

    if (!Number.isFinite(totalAmount) || totalAmount <= 0) {
      return jsonResponse(
        { error: "Order amount must be greater than zero before checkout." },
        400,
        corsHeaders
      );
    }

    // 2. Resolve & verify caller contact metadata BEFORE writing payment rows
    const { data: userRow } = await supabase
      .from("users")
      .select("full_name, email, phone, location")
      .eq("user_id", callerUid)
      .maybeSingle();

    const safeName = (userRow?.full_name || "").trim() || "SKAVIA Customer";
    const safeEmail = (userRow?.email || "").trim();
    const safePhone = (userRow?.phone || "").trim();
    if (!safeEmail && !safePhone) {
      return jsonResponse(
        { error: "Please add an email address or verified phone number to your profile before online payment." },
        400,
        corsHeaders
      );
    }

    // 3. Resolve commission rate from active commission_rules (0% client surcharge, 15% default worker deduction)
    let feePercent = 0.15;
    const { data: rules } = await supabase
      .from("commission_rules")
      .select("branch_id, category_id, fee_percent, effective_from")
      .eq("is_active", true)
      .order("effective_from", { ascending: false })
      .limit(50);

    if (Array.isArray(rules) && rules.length > 0) {
      const exactMatch =
        branchId && categoryId
          ? rules.find((r) => r.branch_id === branchId && r.category_id === categoryId)
          : undefined;
      const branchMatch = branchId
        ? rules.find((r) => r.branch_id === branchId && r.category_id === null)
        : undefined;
      const categoryMatch = categoryId
        ? rules.find((r) => r.branch_id === null && r.category_id === categoryId)
        : undefined;
      const globalRule = rules.find((r) => r.branch_id === null && r.category_id === null);
      const selectedRule = exactMatch ?? branchMatch ?? categoryMatch ?? globalRule;
      if (selectedRule && Number.isFinite(Number(selectedRule.fee_percent))) {
        feePercent = Number(selectedRule.fee_percent);
      }
    }

    const skaviaFee = round2(totalAmount * feePercent);
    const workerAmount = round2(totalAmount - skaviaFee);

    // 4. Idempotent payment creation or reuse scoped to caller & payment target
    let paymentRow: any = null;
    if (idempotencyKey) {
      const { data: existingByKey } = await supabase
        .from("payments")
        .select("*")
        .eq("idempotency_key", idempotencyKey)
        .eq("client_id", callerUid)
        .maybeSingle();
      if (existingByKey) {
        const sameTarget =
          (existingByKey.service_request_id ?? null) === (serviceRequestId ?? null) &&
          (existingByKey.project_id ?? null) === (resolvedProjectId ?? null) &&
          (existingByKey.project_milestone_id ?? null) === (milestoneId ?? null);
        if (sameTarget) {
          paymentRow = existingByKey;
        }
      }
    }

    if (paymentRow && paymentRow.status === "Completed") {
      return jsonResponse(
        {
          success: true,
          alreadyCompleted: true,
          paymentId: paymentRow.payment_id,
          totalAmount: Number(paymentRow.total_amount),
          skaviaFee: Number(paymentRow.skavia_fee),
          workerAmount: Number(paymentRow.worker_amount ?? workerAmount),
        },
        200,
        corsHeaders
      );
    }
    if (paymentRow && paymentRow.status !== "Pending") {
      return jsonResponse(
        { error: "This payment attempt is no longer pending. Start a new checkout attempt." },
        409,
        corsHeaders
      );
    }

    if (paymentRow && (
      Math.abs(Number(paymentRow.total_amount) - totalAmount) > 0.005 ||
      Math.abs(Number(paymentRow.commission_percent_snapshot) - feePercent) > 0.0001 ||
      paymentRow.payment_channel !== preferredChannel
    )) {
      return jsonResponse(
        {
          error: "The pending payment terms changed. Re-check payment status before starting another attempt.",
          code: "PAYMENT_TERMS_CHANGED",
          paymentId: paymentRow.payment_id,
        },
        409,
        corsHeaders
      );
    }

    // An abandoned checkout must not block a new one. Settle it if the gateway
    // already took the money; otherwise supersede it. A success that arrives
    // later is still recorded by complete_payment_transaction.
    if (!paymentRow) {
      let staleQuery = supabase
        .from("payments")
        .select("payment_id, tran_id")
        .eq("client_id", callerUid)
        .eq("status", "Pending");
      staleQuery = serviceRequestId
        ? staleQuery.eq("service_request_id", serviceRequestId)
        : staleQuery.eq("project_milestone_id", milestoneId);
      const { data: stale } = await staleQuery.maybeSingle();

      if (stale) {
        const paidValId = await findPaidValId(isSandbox, storeId, storePasswd, stale.tran_id);
        if (paidValId) {
          const settleRes = await fetch(
            `${supabaseUrl.replace(/\/+$/, "")}/functions/v1/verify-sslcommerz-ipn`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                "Authorization": `Bearer ${supabaseServiceRoleKey}`,
              },
              body: JSON.stringify({ val_id: paidValId, tran_id: stale.tran_id, payment_id: stale.payment_id }),
              signal: AbortSignal.timeout(20000),
            }
          ).catch(() => null);
          return jsonResponse(
            {
              error: settleRes?.ok
                ? "Your earlier payment was received. Re-check the payment status."
                : "Your earlier payment is being confirmed. Re-check the payment status shortly.",
              code: "PAYMENT_IN_PROGRESS",
              paymentId: stale.payment_id,
            },
            409,
            corsHeaders
          );
        }
        const { error: supersedeErr } = await supabase
          .from("payments")
          .update({ status: "Cancelled" })
          .eq("payment_id", stale.payment_id)
          .eq("status", "Pending");
        if (supersedeErr) {
          return jsonResponse({ error: "Could not restart checkout. Please try again." }, 500, corsHeaders);
        }
      }
    }

    const tranId = paymentRow?.tran_id ||
      `SKV-${Date.now()}-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;

    if (!paymentRow) {
      const { data: insertedPayment, error: insertErr } = await supabase
        .from("payments")
        .insert({
          service_request_id: serviceRequestId,
          project_id: resolvedProjectId,
          project_milestone_id: milestoneId,
          client_id: callerUid,
          branch_id: branchId,
          total_amount: totalAmount,
          skavia_fee: skaviaFee,
          worker_amount: workerAmount,
          commission_percent_snapshot: feePercent,
          payment_channel: preferredChannel,
          tran_id: tranId,
          idempotency_key: idempotencyKey,
          status: "Pending",
        })
        .select()
        .single();

      if (insertErr || !insertedPayment) {
        console.error("[create-sslcommerz-session] payment insert error:", insertErr?.message);
        if (insertErr?.code === "23505") {
          let pendingQuery = supabase
            .from("payments")
            .select("payment_id")
            .eq("client_id", callerUid)
            .eq("status", "Pending");
          if (serviceRequestId) {
            pendingQuery = pendingQuery.eq("service_request_id", serviceRequestId);
          } else if (milestoneId) {
            pendingQuery = pendingQuery.eq("project_milestone_id", milestoneId);
          }
          const { data: activePending } = await pendingQuery.maybeSingle();
          return jsonResponse(
            {
              error: activePending
                ? "A checkout is already pending for this target. Re-check its payment status."
                : "This idempotency key already belongs to another payment attempt.",
              code: activePending ? "PAYMENT_IN_PROGRESS" : "IDEMPOTENCY_KEY_CONFLICT",
              paymentId: activePending?.payment_id ?? null,
            },
            409,
            corsHeaders
          );
        }
        return jsonResponse(
          { error: "Failed creating pending payment record." },
          500,
          corsHeaders
        );
      }
      paymentRow = insertedPayment;
    }
    activePaymentId = paymentRow.payment_id;

    // 5. Initiate SSLCommerz v4 Session server-side
    const sslBase = isSandbox
      ? "https://sandbox.sslcommerz.com"
      : "https://securepay.sslcommerz.com";

    const ipnUrl = `${supabaseUrl.replace(/\/+$/, "")}/functions/v1/verify-sslcommerz-ipn`;
    const callbackBase = `${webOrigin}/api/public/payments/callback`;

    const form = new URLSearchParams({
      store_id: storeId,
      store_passwd: storePasswd,
      total_amount: totalAmount.toFixed(2),
      currency: "BDT",
      tran_id: tranId,
      success_url: `${callbackBase}?status=success&paymentId=${encodeURIComponent(paymentRow.payment_id)}`,
      fail_url: `${callbackBase}?status=fail&paymentId=${encodeURIComponent(paymentRow.payment_id)}`,
      cancel_url: `${callbackBase}?status=cancel&paymentId=${encodeURIComponent(paymentRow.payment_id)}`,
      ipn_url: ipnUrl,
      cus_name: safeName,
      cus_email: safeEmail || "noreply@skavia-bd.vercel.app",
      cus_add1: userRow?.location || "Dhaka, Bangladesh",
      cus_phone: safePhone || "01000000000",
      cus_city: "Dhaka",
      cus_country: "Bangladesh",
      shipping_method: "NO",
      product_name: productTitle,
      product_category: "Skilled Service",
      product_profile: "general",
      value_a: paymentRow.payment_id,
      value_b: callerUid,
      value_c: serviceRequestId || milestoneId || resolvedProjectId || "",
      value_d: preferredChannel,
    });

    let gatewayRes: Response;
    try {
      gatewayRes = await fetch(`${sslBase}/gwprocess/v4/api.php`, {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: form.toString(),
        signal: AbortSignal.timeout(22000),
      });
    } catch (gwErr: any) {
      const isTimeout = gwErr?.name === "TimeoutError" || gwErr?.name === "AbortError";
      return jsonResponse(
        {
          error: isTimeout
            ? "SSLCommerz gateway timed out. Please try again."
            : "Could not reach SSLCommerz payment gateway.",
          paymentId: paymentRow.payment_id,
        },
        isTimeout ? 504 : 502,
        corsHeaders
      );
    }

    if (!gatewayRes.ok) {
      return jsonResponse(
        {
          error: `SSLCommerz session HTTP ${gatewayRes.status}`,
          paymentId: paymentRow.payment_id,
        },
        502,
        corsHeaders
      );
    }

    const gatewayJson = await gatewayRes.json();
    if (gatewayJson.status !== "SUCCESS" || !gatewayJson.GatewayPageURL) {
      return jsonResponse(
        {
          error:
            gatewayJson.failedreason ||
            "SSLCommerz failed to create checkout session.",
          paymentId: paymentRow.payment_id,
        },
        502,
        corsHeaders
      );
    }

    if (gatewayJson.sessionkey) {
      const { error: keyErr } = await supabase
        .from("payments")
        .update({ gateway_session_key: String(gatewayJson.sessionkey) })
        .eq("payment_id", paymentRow.payment_id);
      if (keyErr) {
        return jsonResponse(
          { error: "Failed persisting gateway session key.", paymentId: paymentRow.payment_id },
          500,
          corsHeaders
        );
      }
    }

    return jsonResponse(
      {
        success: true,
        alreadyCompleted: false,
        paymentId: paymentRow.payment_id,
        tranId,
        gatewayPageUrl: gatewayJson.GatewayPageURL,
        sessionKey: gatewayJson.sessionkey || null,
        totalAmount,
        skaviaFee,
        workerAmount,
        commissionPercent: feePercent,
        isSandbox,
      },
      200,
      corsHeaders
    );
  } catch (_err: any) {
    return jsonResponse(
      {
        error: "Internal error initializing checkout session.",
        paymentId: activePaymentId,
      },
      500,
      corsHeaders
    );
  }
});
