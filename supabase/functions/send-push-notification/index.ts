// @ts-nocheck
// SKAVIA FCM Push Notification Dispatcher Edge Function
// Dispatches push alerts to registered `public.fcm_tokens` while honoring
// `users.notification_preferences` and requiring caller/service authentication.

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

function base64UrlEncode(input: Uint8Array): string {
  const binary = String.fromCharCode(...input);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function signGoogleOAuthJwt(serviceAccountJson: string): Promise<string | null> {
  try {
    const sa = JSON.parse(serviceAccountJson);
    const clientEmail = sa.client_email;
    const privateKeyPem: string = sa.private_key;
    if (!clientEmail || !privateKeyPem) return null;

    const nowSec = Math.floor(Date.now() / 1000);
    const header = base64UrlEncode(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
    const claimSet = base64UrlEncode(
      new TextEncoder().encode(
        JSON.stringify({
          iss: clientEmail,
          scope: "https://www.googleapis.com/auth/firebase.messaging",
          aud: "https://oauth2.googleapis.com/token",
          iat: nowSec,
          exp: nowSec + 3600,
        })
      )
    );
    const unsigned = `${header}.${claimSet}`;
    const pemBody = privateKeyPem
      .replace(/-----BEGIN PRIVATE KEY-----/g, "")
      .replace(/-----END PRIVATE KEY-----/g, "")
      .replace(/\s+/g, "");
    const keyDer = Uint8Array.from(atob(pemBody), (c) => c.charCodeAt(0));
    const cryptoKey = await crypto.subtle.importKey(
      "pkcs8",
      keyDer.buffer,
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
      false,
      ["sign"]
    );
    const signature = await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      cryptoKey,
      new TextEncoder().encode(unsigned)
    );
    return `${unsigned}.${base64UrlEncode(new Uint8Array(signature))}`;
  } catch (_) {
    return null;
  }
}

async function fetchFcmAccessToken(serviceAccountJson: string): Promise<string | null> {
  const assertion = await signGoogleOAuthJwt(serviceAccountJson);
  if (!assertion) return null;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) return null;
  const body = await res.json();
  return typeof body.access_token === "string" ? body.access_token : null;
}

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

const pushRateMap = new Map<string, { count: number; resetAt: number }>();

function checkPushRateLimit(callerKey: string): boolean {
  const now = Date.now();
  const current = pushRateMap.get(callerKey);
  if (!current || now >= current.resetAt) {
    pushRateMap.set(callerKey, { count: 1, resetAt: now + 60_000 });
    return true;
  }
  if (current.count >= 30) {
    return false;
  }
  current.count += 1;
  return true;
}

async function authorizeCaller(
  req: Request,
  serviceRoleKey: string
): Promise<{ ok: boolean; callerUid: string | null; isService: boolean }> {
  const authHeader = req.headers.get("authorization") || "";
  if (!authHeader.startsWith("Bearer ")) {
    return { ok: false, callerUid: null, isService: false };
  }
  const token = authHeader.slice(7).trim();
  if (!token) return { ok: false, callerUid: null, isService: false };

  if (timingSafeEqualString(token, serviceRoleKey)) {
    return { ok: true, callerUid: "service_role", isService: true };
  }

  try {
    const { payload } = await jwtVerify(token, FIREBASE_JWKS, {
      issuer: `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,
      audience: FIREBASE_PROJECT_ID,
    });
    if (typeof payload.sub === "string" && payload.sub.length > 0) {
      return { ok: true, callerUid: payload.sub, isService: false };
    }
  } catch (_) {
    // Fall through
  }
  return { ok: false, callerUid: null, isService: false };
}

async function readNotification(client: any, request: any): Promise<Record<string, unknown> | null> {
  const isPrimary = request?.source === "user_notifications";
  const { data } = await client
    .from(isPrimary ? "user_notifications" : "notifications")
    .select(isPrimary ? "user_id, title, body, category, action_route" : "user_id, title, body, type")
    .eq(isPrimary ? "id" : "notification_id", String(request?.notificationId ?? ""))
    .maybeSingle();
  if (!data) return null;
  return {
    userId: data.user_id,
    title: data.title,
    body: data.body,
    category: data.category ?? data.type,
    actionRoute: data.action_route ?? undefined,
  };
}

/** The app groups sounds the same way in notification_sound.dart. */
function channelFor(category: string): string {
  const has = (...words: string[]) => words.some((word) => category.includes(word));
  if (has("chat", "message", "quote", "reschedule")) return "skavia_message_channel";
  if (has("urgent", "dispatch", "booking_requested", "job_request", "bid")) return "skavia_urgent_channel";
  if (has("complet", "payment", "receipt", "payout", "escrow", "refund")) return "skavia_completed_channel";
  return "skavia_general_channel";
}

Deno.serve(async (req: Request) => {
  const corsHeaders = buildCorsHeaders(req);
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(JSON.stringify({ error: "Server missing Supabase credentials" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // New notification rows are sent by the database itself, which only says
    // which row it is; what to send and to whom is read here.
    const hookToken = req.headers.get("x-skavia-hook");
    const hookClient = hookToken ? createClient(supabaseUrl, serviceRoleKey) : null;
    const isHook = hookClient
      ? (await hookClient.rpc("is_push_hook", { p_token: hookToken })).data === true
      : false;

    const auth = isHook
      ? { ok: true, callerUid: "database", isService: true }
      : await authorizeCaller(req, serviceRoleKey);
    if (!auth.ok || !auth.callerUid) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: valid service or Firebase token required." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!auth.isService && !checkPushRateLimit(auth.callerUid)) {
      return new Response(
        JSON.stringify({ error: "Rate limit exceeded. Please try again later." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const received = await req.json();
    const body = isHook ? await readNotification(hookClient, received) : received;
    if (!body) {
      return new Response(JSON.stringify({ delivered: 0, skipped: true, reason: "not_found" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    const targetUserId = typeof body.userId === "string" ? body.userId.trim() : "";
    const title = typeof body.title === "string" ? body.title.trim().slice(0, 150) : "";
    const messageBody = typeof body.body === "string" ? body.body.trim().slice(0, 500) : "";
    const category = typeof body.category === "string" ? body.category.trim() : "general";
    const actionRoute = typeof body.actionRoute === "string" ? body.actionRoute.trim() : null;

    if (!targetUserId || !title || !messageBody) {
      return new Response(
        JSON.stringify({ error: "userId, title, and body are required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!/^[A-Za-z0-9_-]{4,128}$/.test(targetUserId)) {
      return new Response(
        JSON.stringify({ error: "Invalid recipient user identifier." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    if (!auth.isService && auth.callerUid !== targetUserId) {
      // Allow authenticated callers to ping a conversation counterparty only when linked
      const { data: convDirect } = await supabase
        .from("conversations")
        .select("conversation_id")
        .eq("participant_one", auth.callerUid!)
        .eq("participant_two", targetUserId)
        .limit(1)
        .maybeSingle();
      const { data: convReverse } = convDirect
        ? { data: convDirect }
        : await supabase
            .from("conversations")
            .select("conversation_id")
            .eq("participant_one", targetUserId)
            .eq("participant_two", auth.callerUid!)
            .limit(1)
            .maybeSingle();
      if (!convDirect && !convReverse) {
        return new Response(
          JSON.stringify({ error: "Forbidden: no active engagement with recipient." }),
          { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
    }

    // 1. Respect recipient notification preferences
    const { data: recipient } = await supabase
      .from("users")
      .select("notification_preferences")
      .eq("user_id", targetUserId)
      .maybeSingle();
    const prefs = (recipient?.notification_preferences ?? {}) as Record<string, unknown>;
    if (prefs.push_enabled === false) {
      return new Response(
        JSON.stringify({ delivered: 0, skipped: true, reason: "push_disabled_by_user" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Fetch active FCM device tokens
    const { data: tokens } = await supabase
      .from("fcm_tokens")
      .select("token_id, device_token")
      .eq("user_id", targetUserId)
      .eq("is_active", true);

    if (!tokens || tokens.length === 0) {
      return new Response(
        JSON.stringify({ delivered: 0, skipped: true, reason: "no_active_fcm_tokens" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Dispatch via Firebase HTTP v1 when service account secret is configured
    const saJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") || "";
    if (!saJson) {
      return new Response(
        JSON.stringify({
          delivered: 0,
          unconfigured: true,
          tokenCount: tokens.length,
          reason: "FIREBASE_SERVICE_ACCOUNT_JSON secret is UNCONFIGURED.",
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const accessToken = await fetchFcmAccessToken(saJson);
    if (!accessToken) {
      return new Response(
        JSON.stringify({ error: "Failed obtaining Google OAuth token for FCM v1." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const androidChannelId = channelFor(category.toLowerCase());

    let delivered = 0;
    const staleTokenIds: string[] = [];
    for (const row of tokens) {
      const fcmRes = await fetch(
        `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(FIREBASE_PROJECT_ID)}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: row.device_token,
              notification: { title, body: messageBody },
              android: {
                // Normal priority waits while the phone sleeps.
                priority:
                  androidChannelId === "skavia_urgent_channel" ||
                  androidChannelId === "skavia_message_channel"
                    ? "HIGH"
                    : "NORMAL",
                notification: {
                  channel_id: androidChannelId,
                },
              },
              apns: { payload: { aps: { sound: "default" } } },
              data: {
                type: category,
                category,
                ...(actionRoute ? { action_route: actionRoute } : {}),
              },
            },
          }),
        }
      );

      if (fcmRes.ok) {
        delivered += 1;
      } else if (fcmRes.status === 404 || fcmRes.status === 400) {
        const errBody = await fcmRes.text().catch(() => "");
        if (
          fcmRes.status === 404 ||
          errBody.includes("UNREGISTERED") ||
          errBody.includes("registration token is not a valid FCM")
        ) {
          staleTokenIds.push(row.token_id);
        }
      }
    }

    if (staleTokenIds.length > 0) {
      await supabase
        .from("fcm_tokens")
        .update({ is_active: false })
        .in("token_id", staleTokenIds);
    }

    return new Response(
      JSON.stringify({ delivered, totalTokens: tokens.length, deactivated: staleTokenIds.length }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (_err: any) {
    return new Response(
      JSON.stringify({ error: "Push notification dispatch error." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
