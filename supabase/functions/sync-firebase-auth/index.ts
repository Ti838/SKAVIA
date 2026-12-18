// @ts-nocheck
// SKAVIA Firebase -> Supabase Third-Party Auth Session Synchronizer
// 1. Cryptographically verifies the caller's Firebase ID Token against Google JWKS.
// 2. Ensures Firebase custom claim `role: "authenticated"` exists so Supabase PostgREST & RLS
//    execute client requests under Postgres role `authenticated` (with `public.skavia_uid()`).
// 3. Idempotently bootstraps/updates `public.users`, `customer_profiles`, and optional `worker_profiles`.

import { createRemoteJWKSet, jwtVerify } from "https://esm.sh/jose@5.9.6";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

declare const Deno: any;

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

async function signServiceAccountJwt(
  sa: { client_email: string; private_key: string },
  claimSetObj: Record<string, unknown>
): Promise<string> {
  const header = base64UrlEncode(
    new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" }))
  );
  const claimSet = base64UrlEncode(
    new TextEncoder().encode(JSON.stringify(claimSetObj))
  );
  const unsigned = `${header}.${claimSet}`;
  const pemBody = sa.private_key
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
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value)
  );
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function fetchGoogleAccessToken(
  serviceAccountJson: string,
  scope: string
): Promise<{
  token: string | null;
  projectId: string;
  sa: { client_email: string; private_key: string; project_id?: string };
}> {
  const sa = JSON.parse(serviceAccountJson);
  const clientEmail = sa.client_email;
  const privateKeyPem: string = sa.private_key;
  const projectId = sa.project_id || FIREBASE_PROJECT_ID;
  if (!clientEmail || !privateKeyPem) {
    return { token: null, projectId, sa };
  }

  const nowSec = Math.floor(Date.now() / 1000);
  const assertion = await signServiceAccountJwt(sa, {
    iss: clientEmail,
    scope,
    aud: "https://oauth2.googleapis.com/token",
    iat: nowSec,
    exp: nowSec + 3600,
  });

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) {
    return { token: null, projectId, sa };
  }
  const body = await res.json();
  return {
    token: typeof body.access_token === "string" ? body.access_token : null,
    projectId,
    sa,
  };
}

async function exchangeEmailOtpForCustomToken(params: {
  exchangeToken: string;
  email: string;
  fullName?: string;
}): Promise<{ ok: true; uid: string; customToken: string } | { ok: false; status: number; error: string }> {
  const normalizedEmail = params.email.trim().toLowerCase();
  const exchangeToken = params.exchangeToken.trim();
  if (!normalizedEmail || !exchangeToken || exchangeToken.length < 32) {
    return { ok: false, status: 400, error: "Invalid email OTP exchange payload." };
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const saJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!supabaseUrl || !serviceRoleKey || !saJson) {
    return { ok: false, status: 500, error: "Auth bridge secrets are not configured." };
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  const exchangeHash = `sha256:${await sha256Hex(exchangeToken)}`;
  const nowIso = new Date().toISOString();
  const { data: consumed, error: consumeErr } = await supabase
    .from("user_sessions")
    .update({ is_revoked: true, revoked_at: nowIso })
    .eq("user_id", `otp_exchange:${normalizedEmail}`)
    .eq("app_scope", "email_otp_exchange")
    .eq("device_id", exchangeHash)
    .eq("is_revoked", false)
    .gt("expires_at", nowIso)
    .select("id")
    .maybeSingle();

  if (consumeErr || !consumed) {
    return {
      ok: false,
      status: 401,
      error: "OTP exchange token is invalid, expired, or already used.",
    };
  }

  const { token, projectId, sa } = await fetchGoogleAccessToken(
    saJson,
    "https://www.googleapis.com/auth/identitytoolkit"
  );
  if (!token) {
    return {
      ok: false,
      status: 500,
      error: "Failed to obtain Google Identity Toolkit OAuth token.",
    };
  }

  const baseUrl = `https://identitytoolkit.googleapis.com/v1/projects/${projectId}`;
  const lookupRes = await fetch(`${baseUrl}/accounts:lookup`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ email: [normalizedEmail] }),
  });

  if (!lookupRes.ok) {
    console.error(`[sync-firebase-auth] Firebase user lookup failed (${lookupRes.status})`);
    return {
      ok: false,
      status: 502,
      error: "Authentication directory lookup failed.",
    };
  }

  const lookupJson = await lookupRes.json();
  const existingRecord = Array.isArray(lookupJson?.users) ? lookupJson.users[0] : null;
  let uid = typeof existingRecord?.localId === "string" ? existingRecord.localId : "";
  let existingClaims: Record<string, unknown> = {};

  if (uid) {
    if (typeof existingRecord?.customAttributes === "string" && existingRecord.customAttributes.trim()) {
      try {
        const parsed = JSON.parse(existingRecord.customAttributes);
        if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
          existingClaims = parsed as Record<string, unknown>;
        }
      } catch (_) {
        existingClaims = {};
      }
    }
    if (existingClaims.role !== "authenticated" || existingRecord.emailVerified !== true) {
      const merged = { ...existingClaims, role: "authenticated" };
      const updateFbRes = await fetch(`${baseUrl}/accounts:update`, {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          localId: uid,
          emailVerified: true,
          customAttributes: JSON.stringify(merged),
        }),
      });
      if (!updateFbRes.ok) {
        console.error(`[sync-firebase-auth] Firebase claims update failed (${updateFbRes.status})`);
        return {
          ok: false,
          status: 502,
          error: "Failed updating Firebase user verification state.",
        };
      }
      existingClaims = merged;
    }
  } else {
    const createRes = await fetch(`${baseUrl}/accounts:signUp`, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email: normalizedEmail,
        emailVerified: true,
        ...(params.fullName && params.fullName.trim()
          ? { displayName: params.fullName.trim() }
          : {}),
      }),
    });
    if (!createRes.ok) {
      console.error(`[sync-firebase-auth] Firebase user creation failed (${createRes.status})`);
      return {
        ok: false,
        status: 502,
        error: "Failed creating Firebase user account.",
      };
    }
    const createdJson = await createRes.json();
    uid = typeof createdJson?.localId === "string" ? createdJson.localId : "";
    if (!uid) {
      return {
        ok: false,
        status: 502,
        error: "Authentication account creation returned incomplete identity.",
      };
    }
    existingClaims = { role: "authenticated" };
    const initFbRes = await fetch(`${baseUrl}/accounts:update`, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        localId: uid,
        emailVerified: true,
        customAttributes: JSON.stringify(existingClaims),
      }),
    });
  }

  const nowSec = Math.floor(Date.now() / 1000);
  const customToken = await signServiceAccountJwt(sa, {
    iss: sa.client_email,
    sub: sa.client_email,
    aud: "https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit",
    iat: nowSec,
    exp: nowSec + 3600,
    uid,
    claims: { ...existingClaims, role: "authenticated" },
  });

  return { ok: true, uid, customToken };
}

async function resumeDesktopSession(params: {
  desktopSessionToken: string;
}): Promise<{ ok: true; uid: string; customToken: string } | { ok: false; status: number; error: string }> {
  const tokenRaw = params.desktopSessionToken.trim();
  if (!tokenRaw || tokenRaw.length < 32) {
    return { ok: false, status: 400, error: "Invalid desktop session token." };
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const saJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!supabaseUrl || !serviceRoleKey || !saJson) {
    return { ok: false, status: 500, error: "Auth bridge secrets are not configured." };
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  const tokenHash = `sha256:${await sha256Hex(tokenRaw)}`;
  const nowIso = new Date().toISOString();
  const { data: sessionRow, error: sessErr } = await supabase
    .from("user_sessions")
    .select("id, user_id")
    .eq("app_scope", "desktop_session_resume")
    .eq("device_id", tokenHash)
    .eq("is_revoked", false)
    .gt("expires_at", nowIso)
    .maybeSingle();

  if (sessErr || !sessionRow?.user_id) {
    return { ok: false, status: 401, error: "Desktop session is expired or revoked." };
  }

  const uid = String(sessionRow.user_id);
  const { data: userStatusRow } = await supabase
    .from("users")
    .select("status, account_status")
    .eq("user_id", uid)
    .maybeSingle();
  const acct = String(userStatusRow?.account_status ?? userStatusRow?.status ?? "").toLowerCase();
  if (acct === "suspended" || acct === "banned" || acct === "deactivated") {
    await supabase
      .from("user_sessions")
      .update({ is_revoked: true, revoked_at: nowIso })
      .eq("id", sessionRow.id);
    return { ok: false, status: 403, error: "Account is suspended." };
  }

  await supabase
    .from("user_sessions")
    .update({ last_active_at: nowIso })
    .eq("id", sessionRow.id);

  const { token, projectId, sa } = await fetchGoogleAccessToken(
    saJson,
    "https://www.googleapis.com/auth/identitytoolkit"
  );
  if (!token) {
    return { ok: false, status: 500, error: "Failed to obtain Google Identity Toolkit OAuth token." };
  }

  let existingClaims: Record<string, unknown> = {};
  const lookupRes = await fetch(`https://identitytoolkit.googleapis.com/v1/projects/${projectId}/accounts:lookup`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({ localId: [uid] }),
  });
  if (lookupRes.ok) {
    const lookupJson = await lookupRes.json();
    const rec = Array.isArray(lookupJson?.users) ? lookupJson.users[0] : null;
    if (typeof rec?.customAttributes === "string" && rec.customAttributes.trim()) {
      try {
        const parsed = JSON.parse(rec.customAttributes);
        if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
          existingClaims = parsed as Record<string, unknown>;
        }
      } catch (_) {}
    }
  }

  const nowSec = Math.floor(Date.now() / 1000);
  const customToken = await signServiceAccountJwt(sa, {
    iss: sa.client_email,
    sub: sa.client_email,
    aud: "https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit",
    iat: nowSec,
    exp: nowSec + 3600,
    uid,
    claims: { ...existingClaims, role: "authenticated" },
  });

  return { ok: true, uid, customToken };
}

async function revokeDesktopSession(desktopSessionToken: string): Promise<void> {
  const tokenRaw = desktopSessionToken.trim();
  if (!tokenRaw || tokenRaw.length < 32) return;
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) return;
  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });
  const tokenHash = `sha256:${await sha256Hex(tokenRaw)}`;
  await supabase
    .from("user_sessions")
    .update({ is_revoked: true, revoked_at: new Date().toISOString() })
    .eq("app_scope", "desktop_session_resume")
    .eq("device_id", tokenHash);
}

async function ensureFirebaseAuthenticatedRoleClaim(uid: string): Promise<boolean> {
  const saJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!saJson) {
    throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON secret is not configured.");
  }

  const { token, projectId } = await fetchGoogleAccessToken(
    saJson,
    "https://www.googleapis.com/auth/identitytoolkit"
  );
  if (!token) {
    throw new Error("Failed to obtain Google Identity Toolkit OAuth token.");
  }

  const baseUrl = `https://identitytoolkit.googleapis.com/v1/projects/${projectId}`;
  const lookupRes = await fetch(`${baseUrl}/accounts:lookup`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ localId: [uid] }),
  });

  if (!lookupRes.ok) {
    const errText = await lookupRes.text();
    throw new Error(`Firebase accounts:lookup failed (${lookupRes.status}): ${errText}`);
  }

  const lookupJson = await lookupRes.json();
  const userRecord = Array.isArray(lookupJson?.users) ? lookupJson.users[0] : null;
  let existingClaims: Record<string, unknown> = {};
  if (typeof userRecord?.customAttributes === "string" && userRecord.customAttributes.trim()) {
    try {
      const parsed = JSON.parse(userRecord.customAttributes);
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
        existingClaims = parsed as Record<string, unknown>;
      }
    } catch (_) {
      existingClaims = {};
    }
  }

  if (existingClaims.role === "authenticated") {
    return false;
  }

  const mergedClaims = {
    ...existingClaims,
    role: "authenticated",
  };

  const updateRes = await fetch(`${baseUrl}/accounts:update`, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      localId: uid,
      customAttributes: JSON.stringify(mergedClaims),
    }),
  });

  if (!updateRes.ok) {
    const errText = await updateRes.text();
    throw new Error(`Firebase accounts:update failed (${updateRes.status}): ${errText}`);
  }

  return true;
}

function jsonResponse(body: unknown, status = 200, corsHeaders: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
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
    const rawText = await req.text();
    let parsedBody: Record<string, unknown> = {};
    if (rawText.trim()) {
      try {
        parsedBody = JSON.parse(rawText) as Record<string, unknown>;
      } catch (_) {
        parsedBody = {};
      }
    }

    if (parsedBody.mode === "resume_desktop_session") {
      const resumed = await resumeDesktopSession({
        desktopSessionToken: String(parsedBody.desktopSessionToken || ""),
      });
      if (!resumed.ok) {
        return jsonResponse({ ok: false, error: resumed.error }, resumed.status, corsHeaders);
      }
      return jsonResponse(
        { ok: true, uid: resumed.uid, customToken: resumed.customToken },
        200,
        corsHeaders
      );
    }

    if (parsedBody.mode === "revoke_desktop_session") {
      await revokeDesktopSession(String(parsedBody.desktopSessionToken || ""));
      return jsonResponse({ ok: true }, 200, corsHeaders);
    }

    if (parsedBody.mode === "exchange_email_otp") {
      const exchanged = await exchangeEmailOtpForCustomToken({
        exchangeToken: String(parsedBody.exchangeToken || ""),
        email: String(parsedBody.email || ""),
        fullName:
          typeof parsedBody.fullName === "string" ? parsedBody.fullName : undefined,
      });
      if (!exchanged.ok) {
        return new Response(
          JSON.stringify({ ok: false, error: exchanged.error }),
          {
            status: exchanged.status,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
      return new Response(
        JSON.stringify({
          ok: true,
          uid: exchanged.uid,
          customToken: exchanged.customToken,
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const authHeader = req.headers.get("authorization") || "";
    if (!authHeader.startsWith("Bearer ")) {
      return new Response(JSON.stringify({ error: "Missing Firebase ID token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const idToken = authHeader.slice(7).trim();
    if (!idToken) {
      return new Response(JSON.stringify({ error: "Empty Firebase ID token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    let payload: Record<string, unknown>;
    try {
      const verified = await jwtVerify(idToken, FIREBASE_JWKS, {
        issuer: `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,
        audience: FIREBASE_PROJECT_ID,
      });
      payload = verified.payload as Record<string, unknown>;
    } catch (_) {
      return new Response(JSON.stringify({ error: "Invalid or expired Firebase ID token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const uid = typeof payload.sub === "string" ? payload.sub.trim() : "";
    if (!uid) {
      return new Response(JSON.stringify({ error: "Token subject missing" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = parsedBody;

    const syncProfile = body.syncProfile !== false;
    let claimsUpdated = false;
    if (payload.role !== "authenticated") {
      claimsUpdated = await ensureFirebaseAuthenticatedRoleClaim(uid);
    }

    if (syncProfile) {
      const supabaseUrl = Deno.env.get("SUPABASE_URL");
      const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
      if (!supabaseUrl || !serviceRoleKey) {
        throw new Error("Supabase service role credentials are not configured.");
      }

      const supabase = createClient(supabaseUrl, serviceRoleKey, {
        auth: { persistSession: false },
      });

      const resolvedEmail =
        typeof payload.email === "string" && payload.email.trim()
          ? payload.email.trim()
          : null;

      const resolvedPhone =
        typeof payload.phone_number === "string" && payload.phone_number.trim()
          ? payload.phone_number.trim()
          : null;

      const tokenName =
        typeof payload.name === "string" && payload.name.trim()
          ? payload.name.trim()
          : null;
      const bodyName =
        typeof body.fullName === "string" && body.fullName.trim()
          ? body.fullName.trim()
          : null;
      const resolvedName = bodyName || tokenName || "SKAVIA Member";

      const tokenAvatar =
        typeof payload.picture === "string" && payload.picture.trim()
          ? payload.picture.trim()
          : null;

      const primaryRole =
        typeof body.primaryRole === "string" && body.primaryRole.trim()
          ? body.primaryRole.trim()
          : "Individual Customer";
      const lowerRole = primaryRole.toLowerCase();
      const isWorker = lowerRole.includes("worker");
      const isBusiness = lowerRole.includes("business") || lowerRole.includes("enterprise");
      const isOrg = lowerRole.includes("organization");
      const customerType = isBusiness
        ? "Business Client"
        : isOrg
          ? "Organization"
          : "Individual";
      const defaultMode = isWorker
        ? "worker"
        : isBusiness || isOrg
          ? "business"
          : "customer";

      const { data: existingUser, error: existingErr } = await supabase
        .from("users")
        .select("user_id, email, phone, avatar_url, active_mode")
        .eq("user_id", uid)
        .maybeSingle();

      if (existingErr) {
        console.error("[sync-firebase-auth] users lookup failed:", existingErr.message);
        throw new Error("Profile synchronization lookup failed.");
      }

      let emailAvailable = false;
      if (resolvedEmail) {
        const { data: emailOwner } = await supabase
          .from("users")
          .select("user_id")
          .eq("email", resolvedEmail)
          .maybeSingle();
        emailAvailable = !emailOwner || emailOwner.user_id === uid;
      }

      let phoneAvailable = false;
      if (resolvedPhone) {
        const { data: phoneOwner } = await supabase
          .from("users")
          .select("user_id")
          .eq("phone", resolvedPhone)
          .maybeSingle();
        phoneAvailable = !phoneOwner || phoneOwner.user_id === uid;
      }

      const nowIso = new Date().toISOString();

      if (existingUser) {
        const updateMap: Record<string, unknown> = {
          updated_at: nowIso,
        };
        if (resolvedEmail && emailAvailable) {
          updateMap.email = resolvedEmail;
        }
        if (resolvedPhone && phoneAvailable) {
          updateMap.phone = resolvedPhone;
        }
        if (
          tokenAvatar &&
          (!existingUser.avatar_url || String(existingUser.avatar_url).trim() === "")
        ) {
          updateMap.avatar_url = tokenAvatar;
        }

        const { error: updateErr } = await supabase
          .from("users")
          .update(updateMap)
          .eq("user_id", uid);
        if (updateErr) {
          console.error("[sync-firebase-auth] users update failed:", updateErr.message);
          throw new Error("Failed updating synchronized user profile.");
        }
      } else {
        const insertMap: Record<string, unknown> = {
          user_id: uid,
          full_name: resolvedName,
          status: "Active",
          location: "Dhaka, Bangladesh",
          created_at: nowIso,
          updated_at: nowIso,
        };
        if (resolvedEmail && emailAvailable) {
          insertMap.email = resolvedEmail;
        }
        if (resolvedPhone && phoneAvailable) {
          insertMap.phone = resolvedPhone;
        }
        if (tokenAvatar) {
          insertMap.avatar_url = tokenAvatar;
        }
        insertMap.active_mode = defaultMode;

        const { error: insertErr } = await supabase
          .from("users")
          .insert(insertMap);
        if (insertErr) {
          console.error("[sync-firebase-auth] users insert failed:", insertErr.message);
          throw new Error("Failed creating synchronized user profile.");
        }
      }

      const { error: cpErr } = await supabase
        .from("customer_profiles")
        .upsert(
          {
            user_id: uid,
            customer_type: customerType,
          },
          { onConflict: "user_id", ignoreDuplicates: true }
        );
      if (cpErr) {
        console.error("[sync-firebase-auth] customer_profiles upsert failed:", cpErr.message);
        throw new Error("Failed synchronizing customer profile.");
      }

      if (isWorker) {
        const { error: wpErr } = await supabase
          .from("worker_profiles")
          .upsert(
            {
              user_id: uid,
              title: "Skilled Technician",
              bio: "",
              location: "Dhaka",
              expected_rate: 0.0,
              verification_status: "Unverified",
              rating_average: 0.0,
              total_reviews: 0,
              completed_jobs: 0,
              is_available: false,
            },
            { onConflict: "user_id", ignoreDuplicates: true }
          );
        if (wpErr) {
          console.error("[sync-firebase-auth] worker_profiles upsert failed:", wpErr.message);
          throw new Error("Failed synchronizing specialist profile.");
        }
      }
    }

    let desktopSessionToken: string | null = null;
    if (body.issueDesktopSession === true) {
      const supabaseUrl = Deno.env.get("SUPABASE_URL");
      const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
      if (supabaseUrl && serviceRoleKey) {
        const sb = createClient(supabaseUrl, serviceRoleKey, {
          auth: { persistSession: false },
        });
        const randBytes = new Uint8Array(32);
        crypto.getRandomValues(randBytes);
        const rawToken = base64UrlEncode(randBytes);
        const tokenHash = `sha256:${await sha256Hex(rawToken)}`;
        const now = new Date();
        const expires = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        const sid = crypto.randomUUID();
        const { error: dsErr } = await sb.from("user_sessions").insert({
          id: sid,
          session_id: sid,
          user_id: uid,
          device_id: tokenHash,
          app_scope: "desktop_session_resume",
          device_os: typeof body.deviceOs === "string" ? body.deviceOs : "desktop",
          is_revoked: false,
          created_at: now.toISOString(),
          last_active_at: now.toISOString(),
          expires_at: expires.toISOString(),
        });
        if (!dsErr) {
          desktopSessionToken = rawToken;
        }
      }
    }

    return new Response(
      JSON.stringify({
        ok: true,
        uid,
        claimsUpdated,
        role: "authenticated",
        ...(desktopSessionToken ? { desktopSessionToken } : {}),
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (err) {
    console.error("[sync-firebase-auth] unhandled error:", err);
    return new Response(
      JSON.stringify({
        ok: false,
        error: "Unable to synchronize authentication session.",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
