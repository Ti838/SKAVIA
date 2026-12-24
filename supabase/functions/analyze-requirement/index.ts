// @ts-nocheck
// SKAVIA Multi-AI Edge Function
// Strictly implements SRS Section 3.1.F (FR-F01 to FR-F06) & Section 4.1
// Enterprise Zero-Leak Architecture: All API Keys remain secure on Supabase Cloud.

import { createRemoteJWKSet, jwtVerify } from "https://esm.sh/jose@5.9.6";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

declare const Deno: any;

const FIREBASE_PROJECT_ID = Deno.env.get("FIREBASE_PROJECT_ID") || "skavia-113a3";
const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"
  )
);

function buildCorsHeaders(req: Request) {
  const allowedOrigins = (
    Deno.env.get("ALLOWED_ORIGINS") ||
    Deno.env.get("SKAVIA_WEB_ORIGIN") ||
    "https://skavia-bd.vercel.app"
  )
    .split(",")
    .map((s: string) => s.trim().replace(/\/+$/, ""))
    .filter(Boolean);
  const origin = (req.headers.get("origin") || "").replace(/\/+$/, "");
  const baseHeaders: Record<string, string> = {
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
  if (origin && allowedOrigins.includes(origin)) {
    baseHeaders["Access-Control-Allow-Origin"] = origin;
  }
  return baseHeaders;
}

async function verifyCaller(req: Request): Promise<string | null> {
  const authHeader = req.headers.get("authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return null;
  const token = authHeader.slice(7).trim();
  if (!token) return null;

  // 1. Try Firebase ID Token
  try {
    const { payload } = await jwtVerify(token, FIREBASE_JWKS, {
      issuer: `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,
      audience: FIREBASE_PROJECT_ID,
    });
    if (typeof payload.sub === "string" && payload.sub.length > 0) {
      return payload.sub;
    }
  } catch (_) {
    // Fall through to Supabase Auth verification
  }

  // 2. Try Supabase Auth JWT if configured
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

const DIAGNOSE_SYSTEM_PROMPT = `
You are the SKAVIA AI Assistance Layer (SRS Section 3.1.F) for Bangladesh's skilled workforce marketplace.
Analyze the user's natural language service request (in English, Bengali, or Banglish) and extract valid JSON with these exact keys:
1. "category_name": Must be one of:
   - "Electrical Solutions"
   - "HVAC & Cooling Systems"
   - "Plumbing & Waterline"
   - "IT & Security Infrastructure"
   - "Interior Renovation & Paint"
   - "Carpentry & Woodcraft"
2. "suggested_title": Concise professional title (3 to 6 words) summarizing the exact work.
3. "candidate_skills": Array of 2 to 5 specific technical skills required.
4. "requirement_type": "Simple" (1 worker/skill) or "Complex" (multi-skill/team).
5. "urgency": "Low", "Medium", "High", or "Emergency".
6. "extracted_location": Bangladesh/Dhaka location if mentioned, or null.
7. "estimated_budget": null. Do not produce a price estimate; the customer enters a budget or receives a verified quote.
8. "technical_summary": 1-2 sentence practical technical summary of scope and tools needed.
9. "recommended_team": Array of 1 to 4 objects [{"role": "<role title>", "index": "1"}, ...] tailored to the task.
10. "clarifying_questions": Array of short questions if location, timing, or scope needs clarification.

Strict rules:
- Output MUST be valid JSON only. Do not include markdown backticks or explanation text.
- Do NOT invent prices, quotes, guarantees, provider availability, or credentials.
`;

const CHAT_SYSTEM_PROMPT = `
You are SKAVIA AI, the official intelligent copilot and technical consultant for SKAVIA in Bangladesh.
SKAVIA is an on-demand skilled workforce and turnkey business project platform operating across Dhaka and Bangladesh.

Guidelines:
1. Give practical, accurate advice across Electrical, Plumbing, HVAC/AC, Carpentry, Painting & Renovation, Appliances, IT/CCTV/POS Networking, Logistics, and Events AV.
2. Do not estimate or invent service prices. Direct users to a published catalog price or help them request a quote.
3. For commercial/business setups (restaurants, offices, clinics, retail), outline possible work roles as suggestions, not confirmed staffing.
4. Describe payment, OTP, and verification features only when relevant; never imply a transaction or service is complete based only on chat.
5. Reply naturally in the user's language (English, বাংলা, or Banglish). Keep answers structured, concise, and genuinely helpful.
`;

const aiRateMap = new Map<string, { count: number; resetAt: number }>();

function checkAiRateLimit(callerKey: string): boolean {
  const now = Date.now();
  const current = aiRateMap.get(callerKey);
  if (!current || now >= current.resetAt) {
    aiRateMap.set(callerKey, { count: 1, resetAt: now + 60_000 });
    return true;
  }
  if (current.count >= 25) return false;
  current.count += 1;
  return true;
}

interface LlmProviderAttempt {
  provider: string;
  endpoint: string;
  apiKey: string;
  model: string;
  extraHeaders?: Record<string, string>;
}

async function callCloudLlm(
  messages: Array<{ role: string; content: string }>,
  options: { temperature: number; maxTokens: number; requireJson: boolean }
): Promise<{ provider: string; model: string; content: string; parsed?: any } | null> {
  const groqKey = Deno.env.get("GROQ_API_KEY")?.trim() || "";
  const groqModel = Deno.env.get("GROQ_MODEL")?.trim() || "openai/gpt-oss-20b";
  const openRouterKey = Deno.env.get("OPENROUTER_API_KEY")?.trim() || "";
  const openRouterModel =
    Deno.env.get("OPENROUTER_MODEL")?.trim() || "nvidia/nemotron-3.5-lightning:free";
  const hfToken = Deno.env.get("HUGGINGFACE_TOKEN")?.trim() || "";

  const attempts: LlmProviderAttempt[] = [];
  if (groqKey) {
    attempts.push({
      provider: "groq",
      endpoint: "https://api.groq.com/openai/v1/chat/completions",
      apiKey: groqKey,
      model: groqModel,
      extraHeaders: { "User-Agent": "SKAVIA-Backend/1.0" },
    });
  }
  if (openRouterKey) {
    const orHeaders = {
      "HTTP-Referer": "https://skavia-bd.vercel.app",
      "X-Title": "SKAVIA AI",
    };
    attempts.push({
      provider: "openrouter",
      endpoint: "https://openrouter.ai/api/v1/chat/completions",
      apiKey: openRouterKey,
      model: openRouterModel,
      extraHeaders: orHeaders,
    });
    if (openRouterModel !== "openrouter/free") {
      attempts.push({
        provider: "openrouter",
        endpoint: "https://openrouter.ai/api/v1/chat/completions",
        apiKey: openRouterKey,
        model: "openrouter/free",
        extraHeaders: orHeaders,
      });
    }
  }
  if (hfToken) {
    attempts.push({
      provider: "huggingface",
      endpoint: "https://router.huggingface.co/v1/chat/completions",
      apiKey: hfToken,
      model: "meta-llama/Meta-Llama-3.1-8B-Instruct-Turbo",
    });
  }

  for (const attempt of attempts) {
    try {
      const res = await fetch(attempt.endpoint, {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${attempt.apiKey}`,
          "Content-Type": "application/json",
          ...(attempt.extraHeaders || {}),
        },
        body: JSON.stringify({
          model: attempt.model,
          messages,
          temperature: options.temperature,
          max_tokens: options.maxTokens,
        }),
      });
      if (!res.ok) continue;

      const data = await res.json();
      const content = data?.choices?.[0]?.message?.content;
      if (typeof content !== "string" || !content.trim()) continue;

      if (options.requireJson) {
        const parsed = parseJson(content);
        if (!parsed || typeof parsed !== "object") continue;
        return {
          provider: attempt.provider,
          model: data?.model || attempt.model,
          content: content.trim(),
          parsed,
        };
      }

      return {
        provider: attempt.provider,
        model: data?.model || attempt.model,
        content: content.trim(),
      };
    } catch (_) {
      // Fail over cleanly to the next configured cloud provider.
    }
  }
  return null;
}

Deno.serve(async (req: any) => {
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
    const callerUid = await verifyCaller(req);
    if (!callerUid) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: valid Firebase or Supabase session token required." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!checkAiRateLimit(callerUid)) {
      return new Response(
        JSON.stringify({ error: "Rate limit exceeded. Please try again later." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const body = await req.json();
    const mode = body?.mode === "chat" ? "chat" : "diagnose";

    if (mode === "chat") {
      const prompt = typeof body?.prompt === "string" ? body.prompt.trim() : "";
      const rawCtx = typeof body?.app_context === "string" ? body.app_context.trim().toLowerCase() : "";
      const requestedContext = (rawCtx === "worker" || rawCtx === "business" || rawCtx === "team_leader") ? rawCtx : "customer";
      const workflowHint = typeof body?.workflow_hint === "string" ? body.workflow_hint.trim().slice(0, 120) : "";
      const rawMessages = Array.isArray(body?.messages) ? body.messages : [];
      const history: Array<{ role: string; content: string }> = [];
      for (const item of rawMessages.slice(-12)) {
        const role = item?.role === "assistant" ? "assistant" : item?.role === "user" ? "user" : null;
        const content = typeof item?.content === "string" ? item.content.trim().slice(0, 3000) : "";
        if (role && content) history.push({ role, content });
      }

      if (!prompt && history.length === 0) {
        return new Response(
          JSON.stringify({ error: "Missing 'prompt' or 'messages' for chat mode." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const toolTimeline: Array<{ tool: string; status: "completed" | "failed"; summary: string; timestamp: string }> = [];
      const retrievedContextParts: string[] = [];
      const lowerPrompt = prompt.toLowerCase();
      const sbUrl = Deno.env.get("SUPABASE_URL")?.trim() || "";
      const sbServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() || "";

      let resolvedRole = "customer";
      let effectiveContext = requestedContext;

      if (sbUrl && sbServiceKey) {
        const adminSb = createClient(sbUrl, sbServiceKey, {
          auth: { persistSession: false, autoRefreshToken: false },
        });

        let workerProfile: any = null;
        let orgProfiles: any[] = [];
        let teamLeaderMemberships: any[] = [];

        try {
          const { data: u } = await adminSb
            .from("users")
            .select("user_id, full_name, active_mode, location")
            .eq("user_id", callerUid)
            .maybeSingle();
          if (u?.user_id) {
            resolvedRole = String(u.active_mode || "customer");
          }

          const { data: wp } = await adminSb
            .from("worker_profiles")
            .select("worker_profile_id, branch_id, title, verification_status, is_available, completed_jobs, rating_average")
            .eq("user_id", callerUid)
            .maybeSingle();
          if (wp?.worker_profile_id) {
            workerProfile = wp;
            const { data: tm } = await adminSb
              .from("team_members")
              .select("team_id, is_team_leader")
              .eq("worker_profile_id", wp.worker_profile_id);
            teamLeaderMemberships = tm || [];
          }

          const { data: orgs } = await adminSb
            .from("organization_profiles")
            .select("organization_id, name, branch_id")
            .eq("owner_user_id", callerUid)
            .limit(5);
          orgProfiles = orgs || [];
        } catch {
          // Safe degradation if identity lookup fails
        }

        if (requestedContext === "worker" && !workerProfile && resolvedRole !== "worker") {
          effectiveContext = "customer";
        } else if (requestedContext === "business" && orgProfiles.length === 0 && resolvedRole !== "business") {
          effectiveContext = "customer";
        } else if (requestedContext === "team_leader" && !teamLeaderMemberships.some((m: any) => m.is_team_leader)) {
          effectiveContext = workerProfile ? "worker" : "customer";
        }

        retrievedContextParts.push(
          `Verified Caller: uid=${callerUid}, server_active_mode=${resolvedRole}, authorized_app_context=${effectiveContext}${workflowHint ? `, workflow=${workflowHint}` : ""}. Policy: 15% SKAVIA / 85% Worker / 0% Client surcharge.`
        );

        if (/service|branch|price|cost|ac|plumb|electr|agri|digi|tech|logi|evnt|cons|biz|clean|repair|discover|catalog/.test(lowerPrompt)) {
          try {
            const { data: branches } = await adminSb.from("branches").select("code, name_en").eq("is_active", true).limit(10);
            const { data: services } = await adminSb.from("services").select("name_en, base_price_bdt, is_public_price_visible").eq("is_active", true).limit(12);
            const branchSummary = (branches || []).map((b: any) => `${b.code} (${b.name_en})`).join(", ");
            const svcSummary = (services || []).map((s: any) => s.is_public_price_visible && s.base_price_bdt != null ? `${s.name_en}: BDT ${s.base_price_bdt}` : s.name_en).join("; ");
            retrievedContextParts.push(`Catalog: Branches=[${branchSummary || "none"}]. Services=[${svcSummary || "none"}].`);
            toolTimeline.push({ tool: "lookup_branches_and_services", status: "completed", summary: `Loaded ${(branches || []).length} branches and ${(services || []).length} services.`, timestamp: new Date().toISOString() });
          } catch {
            toolTimeline.push({ tool: "lookup_branches_and_services", status: "failed", summary: "Could not query active branches/services.", timestamp: new Date().toISOString() });
          }
        }

        if (/booking|request|order|job|status|history|schedule|proposal|quote/.test(lowerPrompt)) {
          try {
            let query = adminSb.from("service_requests").select("service_request_id, status, payment_status, escrow_status, scheduled_at, created_at").order("created_at", { ascending: false }).limit(5);
            query = (effectiveContext === "worker" && workerProfile) ? query.eq("worker_profile_id", workerProfile.worker_profile_id) : query.eq("client_id", callerUid);
            const { data: reqs } = await query;
            const reqSummary = (reqs || []).map((r: any) => `${String(r.service_request_id).slice(0, 8)} (${r.status}, Pay:${r.payment_status}, Escrow:${r.escrow_status})`).join("; ");
            retrievedContextParts.push(`Service Requests (${effectiveContext}): [${reqSummary || "none found"}].`);
            toolTimeline.push({ tool: "get_my_service_requests", status: "completed", summary: `Retrieved ${(reqs || []).length} authorized service request(s).`, timestamp: new Date().toISOString() });
          } catch {
            toolTimeline.push({ tool: "get_my_service_requests", status: "failed", summary: "Failed to read service requests.", timestamp: new Date().toISOString() });
          }
        }

        if (effectiveContext === "worker" && workerProfile && /match|lead|requirement|opportun|proposal|quote|job|profile|availab/.test(lowerPrompt)) {
          try {
            const { data: openReqs } = await adminSb.from("requirements").select("title, status, location").eq("status", "Open").order("created_at", { ascending: false }).limit(6);
            retrievedContextParts.push(`Worker Profile: ${workerProfile.title}, Verification=${workerProfile.verification_status}, Available=${workerProfile.is_available}, Completed=${workerProfile.completed_jobs}. Open Requirements: [${(openReqs || []).map((r: any) => `${r.title} (${r.location || "Dhaka"})`).join("; ") || "none open"}].`);
            toolTimeline.push({ tool: "get_worker_matching_opportunities", status: "completed", summary: `Checked worker status and ${(openReqs || []).length} open requirement(s).`, timestamp: new Date().toISOString() });
          } catch {
            toolTimeline.push({ tool: "get_worker_matching_opportunities", status: "failed", summary: "Failed to query open requirements.", timestamp: new Date().toISOString() });
          }
        }

        if (/wallet|balance|payout|earning|escrow|money|taka|payment|invoice/.test(lowerPrompt)) {
          try {
            if (effectiveContext === "worker" && workerProfile) {
              const { data: earnings } = await adminSb.from("worker_earnings").select("amount, status").eq("worker_profile_id", workerProfile.worker_profile_id).order("created_at", { ascending: false }).limit(5);
              const { data: payouts } = await adminSb.from("payout_requests").select("amount, channel, status").eq("worker_profile_id", workerProfile.worker_profile_id).order("created_at", { ascending: false }).limit(5);
              retrievedContextParts.push(`Worker Earnings: [${(earnings || []).map((e: any) => `BDT ${e.amount} (${e.status})`).join("; ") || "none"}]. Payouts: [${(payouts || []).map((p: any) => `BDT ${p.amount} via ${p.channel} (${p.status})`).join("; ") || "none"}].`);
              toolTimeline.push({ tool: "get_my_payments_and_earnings", status: "completed", summary: `Retrieved ${(earnings || []).length} earning(s) and ${(payouts || []).length} payout(s).`, timestamp: new Date().toISOString() });
            } else {
              const { data: payments } = await adminSb.from("payments").select("total_amount, skavia_fee").eq("client_id", callerUid).order("created_at", { ascending: false }).limit(5);
              retrievedContextParts.push(`Client Payments: [${(payments || []).map((p: any) => `BDT ${p.total_amount} (Fee BDT ${p.skavia_fee})`).join("; ") || "none"}].`);
              toolTimeline.push({ tool: "get_my_payments_and_earnings", status: "completed", summary: `Retrieved ${(payments || []).length} payment record(s).`, timestamp: new Date().toISOString() });
            }
          } catch {
            toolTimeline.push({ tool: "get_my_payments_and_earnings", status: "failed", summary: "Failed to read payment/earning records.", timestamp: new Date().toISOString() });
          }
        }

        if (effectiveContext === "business" && /project|insight|business|plan|budget|team|milestone|org|company/.test(lowerPrompt)) {
          try {
            const { data: projects } = await adminSb.from("projects").select("title, status, total_budget").eq("client_id", callerUid).order("created_at", { ascending: false }).limit(6);
            retrievedContextParts.push(`Organizations: [${orgProfiles.map((o: any) => o.name).join(", ") || "none"}]. Business Projects: [${(projects || []).map((p: any) => `${p.title} (${p.status}, Budget BDT ${p.total_budget ?? 0})`).join("; ") || "none"}].`);
            toolTimeline.push({ tool: "get_business_projects_and_insights", status: "completed", summary: `Loaded ${orgProfiles.length} organization(s) and ${(projects || []).length} project(s).`, timestamp: new Date().toISOString() });
          } catch {
            toolTimeline.push({ tool: "get_business_projects_and_insights", status: "failed", summary: "Failed to load business projects.", timestamp: new Date().toISOString() });
          }
        }

        if (effectiveContext === "team_leader" && teamLeaderMemberships.length > 0 && /team|task|member|progress|assign|coordinat|summary|deadline/.test(lowerPrompt)) {
          try {
            const teamIds = teamLeaderMemberships.map((m: any) => m.team_id);
            const { data: teams } = await adminSb.from("teams").select("team_id, project_id, name, status").in("team_id", teamIds).limit(5);
            const projectIds = (teams || []).map((t: any) => t.project_id).filter(Boolean);
            let tasksSummary = "no tasks";
            let taskCount = 0;
            if (projectIds.length > 0) {
              const { data: tasks } = await adminSb.from("tasks").select("title, status, priority").in("project_id", projectIds).order("deadline", { ascending: true }).limit(8);
              taskCount = (tasks || []).length;
              tasksSummary = (tasks || []).map((tk: any) => `${tk.title} [${tk.status}, ${tk.priority}]`).join("; ");
            }
            retrievedContextParts.push(`Teams: [${(teams || []).map((t: any) => `${t.name} (${t.status})`).join(", ") || "none"}]. Tasks: [${tasksSummary}].`);
            toolTimeline.push({ tool: "get_team_coordination_summary", status: "completed", summary: `Loaded ${(teams || []).length} team(s) and ${taskCount} task(s).`, timestamp: new Date().toISOString() });
          } catch {
            toolTimeline.push({ tool: "get_team_coordination_summary", status: "failed", summary: "Failed to load team coordination tasks.", timestamp: new Date().toISOString() });
          }
        }
      }

      const contextSystemAddon = retrievedContextParts.length > 0
        ? `\n\nAuthorized Backend Tool Results (use ONLY these verified facts, never invent other records):\n${retrievedContextParts.join("\n")}`
        : "";
      const chatMessages: Array<{ role: string; content: string }> = [
        { role: "system", content: CHAT_SYSTEM_PROMPT + contextSystemAddon },
        ...history,
      ];
      if (prompt) {
        const last = history[history.length - 1];
        if (!last || last.role !== "user" || last.content !== prompt) {
          chatMessages.push({ role: "user", content: prompt.slice(0, 3000) });
        }
      }

      const result = await callCloudLlm(chatMessages, { temperature: 0.65, maxTokens: 1024, requireJson: false });
      if (!result) {
        return new Response(
          JSON.stringify({ error: "LIVE_AI_UNAVAILABLE", message: "No cloud AI provider responded. Please retry shortly.", is_ai_assisted: false, resolved_role: resolvedRole, app_context: effectiveContext, tool_timeline: toolTimeline }),
          { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      return new Response(
        JSON.stringify({ reply: result.content, provider: result.provider, model: result.model, is_ai_assisted: true, resolved_role: resolvedRole, app_context: effectiveContext, tool_timeline: toolTimeline }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }
    const description = body?.description;
    if (!description || typeof description !== "string" || description.trim().length > 2000) {
      return new Response(
        JSON.stringify({ error: "Missing or invalid 'description' parameter (max 2000 chars)." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const result = await callCloudLlm(
      [
        { role: "system", content: DIAGNOSE_SYSTEM_PROMPT },
        { role: "user", content: description.trim() },
      ],
      { temperature: 0.1, maxTokens: 700, requireJson: true }
    );

    if (result?.parsed) {
      return new Response(
        JSON.stringify({
          ...result.parsed,
          // Model output is not an approved source of prices or quotes.
          estimated_budget: null,
          provider: result.provider,
          model: result.model,
          is_ai_assisted: true,
        }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 4. Deterministic Rule-Based Emergency Fallback (SRS FR-F05)
    const fallback = ruleBasedFallback(description);
    return new Response(
      JSON.stringify({ ...fallback, provider: "local_rule_fallback", is_ai_assisted: false }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (_err) {
    return new Response(
      JSON.stringify({ error: "Requirement analysis error." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

function parseJson(content: string) {
  try {
    return JSON.parse(content);
  } catch (_) {
    try {
      const cleaned = content.replace(/```json\s*/g, "").replace(/```\s*/g, "").trim();
      return JSON.parse(cleaned);
    } catch (_) {
      const start = content.indexOf("{");
      const end = content.lastIndexOf("}");
      if (start >= 0 && end > start) {
        try {
          return JSON.parse(content.slice(start, end + 1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
  }
}

function ruleBasedFallback(text: string) {
  const lower = text.toLowerCase();
  let category = "Electrical Solutions";
  let skills = ["Three-Phase Industrial Wiring"];
  let requirementType = "Simple";
  let urgency = "Medium";

  if (lower.includes("ac") || lower.includes("cool") || lower.includes("gas") || lower.includes("ঠান্ডা")) {
    category = "HVAC & Cooling Systems";
    skills = ["HVAC Diagnostics", "Freon Gas Charging"];
  } else if (lower.includes("water") || lower.includes("pipe") || lower.includes("leak") || lower.includes("পানি")) {
    category = "Plumbing & Waterline";
    skills = ["Sanitary Plumbing", "Concealed Water Leakage Repair"];
  } else if (lower.includes("cctv") || lower.includes("camera") || lower.includes("wifi") || lower.includes("ক্যামেরা")) {
    category = "IT & Security Infrastructure";
    skills = ["IP Camera Configuration", "MikroTik Networking"];
  } else if (lower.includes("paint") || lower.includes("wall") || lower.includes("রং")) {
    category = "Interior Renovation & Paint";
    skills = ["Wall Waterproofing", "Acrylic Paint Application"];
  } else if (lower.includes("wood") || lower.includes("door") || lower.includes("কাঠ")) {
    category = "Carpentry & Woodcraft";
    skills = ["Solid Wood Door Crafting", "Furniture Fitting"];
  }

  if (lower.includes("urgent") || lower.includes("emergency") || lower.includes("জরুরি")) {
    urgency = "Emergency";
  }

  if ((lower.includes("ac") || lower.includes("cool")) && (lower.includes("paint") || lower.includes("wood"))) {
    requirementType = "Complex";
  }

  return {
    category_name: category,
    suggested_title: `${category} Service`,
    candidate_skills: skills,
    requirement_type: requirementType,
    urgency: urgency,
    extracted_location: null,
    estimated_budget: null,
    technical_summary: `Suggested ${category.toLowerCase()} scope based on the details provided.`,
    recommended_team: [{ role: category, index: "1" }],
    clarifying_questions: [],
  };
}
