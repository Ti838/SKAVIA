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

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: unknown, status = 200) {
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

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const callerUid = await verifyCaller(req);
    if (!callerUid) {
      return jsonResponse(
        { error: "Unauthorized: valid Firebase or Supabase session token required." },
        401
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
      return jsonResponse({ error: "Server missing Supabase credentials" }, 500);
    }
    if (!storeId || !storePasswd) {
      return jsonResponse({ error: "Server missing SSLCommerz store credentials" }, 500);
    }

    const body = await req.json();
    const serviceRequestId =
      typeof body.serviceRequestId === "string" ? body.serviceRequestId.trim() : null;
    const projectId =
      typeof body.projectId === "string" ? body.projectId.trim() : null;
    const milestoneId =
      typeof body.milestoneId === "string" ? body.milestoneId.trim() : null;
    const preferredChannel =
      typeof body.preferredChannel === "string" && body.preferredChannel.trim()
        ? body.preferredChannel.trim()
        : "SSLCommerz";
    const idempotencyKey =
      typeof body.idempotencyKey === "string" && body.idempotencyKey.trim()
        ? body.idempotencyKey.trim()
        : null;
    const productTitle =
      typeof body.serviceTitle === "string" && body.serviceTitle.trim()
        ? body.serviceTitle.trim().slice(0, 120)
        : "SKAVIA Certified Service";

    if (!serviceRequestId && !projectId) {
      return jsonResponse(
        { error: "Either serviceRequestId or projectId is required." },
        400
      );
    }

    const supabase = createClient(supabaseUrl, supabaseServiceRoleKey);

    // 1. Resolve authoritative order/deal & verify ownership
    let totalAmount = 0;
    let branchId: string | null = null;
    const categoryId: string | null = null;

    if (serviceRequestId) {
      const { data: sr, error: srErr } = await supabase
        .from("service_requests")
        .select("service_request_id, client_id, branch_id, agreed_price, status, payment_status")
        .eq("service_request_id", serviceRequestId)
        .maybeSingle();

      if (srErr || !sr) {
        return jsonResponse({ error: "Service request not found." }, 404);
      }
      if (sr.client_id !== callerUid) {
        return jsonResponse(
          { error: "Forbidden: you do not own this booking." },
          403
        );
      }
      if (sr.payment_status === "EscrowHeld" || sr.payment_status === "Released") {
        return jsonResponse(
          { error: "This booking is already paid and held in escrow." },
          409
        );
      }
      totalAmount = Number(sr.agreed_price || 0);
      branchId = sr.branch_id || null;
    } else if (milestoneId) {
      const { data: ms, error: msErr } = await supabase
        .from("project_milestones")
        .select("milestone_id, project_id, amount_bdt, status, projects!inner(client_id, branch_id)")
        .eq("milestone_id", milestoneId)
        .maybeSingle();

      if (msErr || !ms) {
        return jsonResponse({ error: "Project milestone not found." }, 404);
      }
      const parentProj: any = Array.isArray(ms.projects) ? ms.projects[0] : ms.projects;
      if (!parentProj || parentProj.client_id !== callerUid) {
        return jsonResponse(
          { error: "Forbidden: you do not own this project milestone." },
          403
        );
      }
      if (ms.status === "EscrowHeld" || ms.status === "Released") {
        return jsonResponse(
          { error: "This milestone is already funded or released." },
          409
        );
      }
      totalAmount = Number(ms.amount_bdt || 0);
      branchId = parentProj.branch_id || null;
    } else if (projectId) {
      const { data: proj, error: projErr } = await supabase
        .from("projects")
        .select("project_id, client_id, branch_id, total_budget")
        .eq("project_id", projectId)
        .maybeSingle();

      if (projErr || !proj) {
        return jsonResponse({ error: "Project not found." }, 404);
      }
      if (proj.client_id !== callerUid) {
        return jsonResponse(
          { error: "Forbidden: you do not own this project." },
          403
        );
      }
      totalAmount = Number(proj.total_budget || 0);
      branchId = proj.branch_id || null;
    }

    if (!Number.isFinite(totalAmount) || totalAmount <= 0) {
      return jsonResponse(
        { error: "Order amount must be greater than zero before checkout." },
        400
      );
    }

    // 2. Resolve caller profile details for gateway customer metadata
    const { data: userRow } = await supabase
      .from("users")
      .select("full_name, email, phone, location")
      .eq("user_id", callerUid)
      .maybeSingle();

    // 3. Resolve commission rate from active commission_rules (0% client surcharge, 15% default worker deduction)
    let feePercent = 0.15;
    const { data: rules } = await supabase
      .from("commission_rules")
      .select("branch_id, category_id, fee_percent, effective_from")
      .eq("is_active", true)
      .order("effective_from", { ascending: false })
      .limit(20);

    if (Array.isArray(rules) && rules.length > 0) {
      const exactBranch = rules.find(
        (r) =>
          (branchId ? r.branch_id === branchId : r.branch_id === null) &&
          (categoryId ? r.category_id === categoryId : r.category_id === null)
      );
      const fallbackRule =
        exactBranch ?? rules.find((r) => r.branch_id === null && r.category_id === null);
      if (fallbackRule && Number.isFinite(Number(fallbackRule.fee_percent))) {
        feePercent = Number(fallbackRule.fee_percent);
      }
    }

    const skaviaFee = round2(totalAmount * feePercent);
    const workerAmount = round2(totalAmount - skaviaFee);

    // 4. Idempotent payment creation or reuse
    let paymentRow: any = null;
    if (idempotencyKey) {
      const { data: existingByKey } = await supabase
        .from("payments")
        .select("*")
        .eq("idempotency_key", idempotencyKey)
        .maybeSingle();
      if (existingByKey) {
        paymentRow = existingByKey;
      }
    }

    if (paymentRow && paymentRow.status === "Completed") {
      return jsonResponse({
        success: true,
        alreadyCompleted: true,
        paymentId: paymentRow.payment_id,
        totalAmount: Number(paymentRow.total_amount),
        skaviaFee: Number(paymentRow.skavia_fee),
        workerAmount: Number(paymentRow.worker_amount ?? workerAmount),
      });
    }

    const tranId = `SKV-${Date.now()}-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;

    if (!paymentRow) {
      const { data: insertedPayment, error: insertErr } = await supabase
        .from("payments")
        .insert({
          service_request_id: serviceRequestId,
          project_id: projectId,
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
        return jsonResponse(
          { error: insertErr?.message || "Failed creating pending payment record." },
          500
        );
      }
      paymentRow = insertedPayment;
    } else {
      await supabase
        .from("payments")
        .update({
          tran_id: tranId,
          payment_channel: preferredChannel,
          total_amount: totalAmount,
          skavia_fee: skaviaFee,
          worker_amount: workerAmount,
          commission_percent_snapshot: feePercent,
        })
        .eq("payment_id", paymentRow.payment_id);
    }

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
      cus_name: userRow?.full_name || "SKAVIA Customer",
      cus_email: userRow?.email || "customer@skavia.app",
      cus_add1: userRow?.location || "Dhaka, Bangladesh",
      cus_phone: userRow?.phone || "01700000000",
      cus_city: "Dhaka",
      cus_country: "Bangladesh",
      shipping_method: "NO",
      product_name: productTitle,
      product_category: "Skilled Service",
      product_profile: "general",
      value_a: paymentRow.payment_id,
      value_b: callerUid,
      value_c: serviceRequestId || milestoneId || projectId || "",
      value_d: preferredChannel,
    });

    const gatewayRes = await fetch(`${sslBase}/gwprocess/v4/api.php`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: form.toString(),
    });

    if (!gatewayRes.ok) {
      return jsonResponse(
        { error: `SSLCommerz session HTTP ${gatewayRes.status}` },
        502
      );
    }

    const gatewayJson = await gatewayRes.json();
    if (gatewayJson.status !== "SUCCESS" || !gatewayJson.GatewayPageURL) {
      return jsonResponse(
        {
          error:
            gatewayJson.failedreason ||
            "SSLCommerz failed to create checkout session.",
        },
        502
      );
    }

    if (gatewayJson.sessionkey) {
      await supabase
        .from("payments")
        .update({ gateway_session_key: String(gatewayJson.sessionkey) })
        .eq("payment_id", paymentRow.payment_id);
    }

    return jsonResponse({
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
    });
  } catch (err: any) {
    return jsonResponse(
      { error: err?.message || "Internal error initializing checkout session." },
      500
    );
  }
});
