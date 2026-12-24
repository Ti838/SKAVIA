import { NextResponse } from 'next/server';
import { z } from 'zod';
import { withAdminRoute } from '@/server/http/guard';

export const dynamic = 'force-dynamic';
export const maxDuration = 25;

const AdminAiRequestSchema = z.object({
  prompt: z.string().trim().min(1).max(3000),
  branchId: z.string().trim().max(100).optional(),
  history: z
    .array(
      z.object({
        role: z.enum(['user', 'assistant']),
        content: z.string().trim().max(3000),
      })
    )
    .max(12)
    .optional(),
});

export interface AdminAiToolEvent {
  tool: string;
  status: 'completed' | 'skipped' | 'failed';
  summary: string;
  timestamp: string;
}

export async function POST(req: Request) {
  return withAdminRoute(req, { permission: 'branch.analytics.view' }, async ({ session, repo }) => {
    const body = await req.json().catch(() => ({}));
    const parsed = AdminAiRequestSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: 'Invalid AI request payload.' },
        { status: 400 }
      );
    }

    const { prompt, history = [] } = parsed.data;
    const requestedBranchId = session.branchScoped
      ? session.assignedBranches[0]?.branch_id
      : parsed.data.branchId || undefined;
    const branchFilter: string[] | null = requestedBranchId ? [requestedBranchId] : null;

    const toolTimeline: AdminAiToolEvent[] = [];
    const contextFacts: string[] = [];

    // Tool 1: Authorized Dashboard Metrics
    try {
      const metrics = await repo.getDashboardMetrics(branchFilter);
      contextFacts.push(
        `Dashboard Metrics (${requestedBranchId ? `Branch ${requestedBranchId}` : 'Global'}): ` +
          `Customers=${metrics.totalCustomers}, Workers=${metrics.totalWorkers} (Verified=${metrics.verifiedWorkers}, PendingVerification=${metrics.pendingVerifications}), ` +
          `ActiveBookings=${metrics.activeBookings}, OpenDisputes=${metrics.openDisputes}, ` +
          `CompletedPaymentsVolume=BDT ${metrics.completedPaymentsVolume}, PendingFinancialApprovals=${metrics.pendingFinancialApprovals}, OpenSecurityIncidents=${metrics.openSecurityIncidents}.`
      );
      toolTimeline.push({
        tool: 'admin.get_dashboard_metrics',
        status: 'completed',
        summary: `Retrieved authorized KPIs (${metrics.activeBookings} active bookings, ${metrics.pendingVerifications} pending verifications).`,
        timestamp: new Date().toISOString(),
      });
    } catch {
      toolTimeline.push({
        tool: 'admin.get_dashboard_metrics',
        status: 'failed',
        summary: 'Failed to retrieve dashboard KPIs.',
        timestamp: new Date().toISOString(),
      });
    }

    const lower = prompt.toLowerCase();

    // Tool 2: Pending Verifications (permission-checked)
    if (
      session.effectivePermissions.includes('worker.verify') &&
      /verif|kyc|nid|worker|approve|pending/.test(lower)
    ) {
      try {
        const verifications = await repo.listVerifications({ branchFilter, status: 'Pending' });
        contextFacts.push(
          `Pending Worker Verifications (${verifications.length}): ${
            verifications
              .slice(0, 5)
              .map((v) => `${v.worker_name} (${v.branch_name || 'N/A'})`)
              .join('; ') || 'None'
          }.`
        );
        toolTimeline.push({
          tool: 'admin.list_pending_verifications',
          status: 'completed',
          summary: `Inspected ${verifications.length} pending worker verification(s).`,
          timestamp: new Date().toISOString(),
        });
      } catch {
        toolTimeline.push({
          tool: 'admin.list_pending_verifications',
          status: 'failed',
          summary: 'Could not query pending verifications.',
          timestamp: new Date().toISOString(),
        });
      }
    }

    // Tool 3: Open Disputes (permission-checked)
    if (
      session.effectivePermissions.includes('dispute.view') &&
      /dispute|refund|complaint|risk|escalat/.test(lower)
    ) {
      try {
        const disputes = await repo.listDisputes({ branchFilter });
        const open = disputes.filter((d) => {
          const st = d.status.toLowerCase();
          return st === 'open' || st === 'investigating' || st === 'pending';
        });
        contextFacts.push(
          `Open/Investigating Disputes (${open.length}): ${
            open
              .slice(0, 5)
              .map((d) => `${d.dispute_id.slice(0, 8)} (${d.status}, ${d.category})`)
              .join('; ') || 'None'
          }.`
        );
        toolTimeline.push({
          tool: 'admin.list_open_disputes',
          status: 'completed',
          summary: `Checked ${open.length} open/investigating dispute(s).`,
          timestamp: new Date().toISOString(),
        });
      } catch {
        toolTimeline.push({
          tool: 'admin.list_open_disputes',
          status: 'failed',
          summary: 'Could not query open disputes.',
          timestamp: new Date().toISOString(),
        });
      }
    }

    const groqKey = process.env.GROQ_API_KEY?.trim() || '';
    const openRouterKey = process.env.OPENROUTER_API_KEY?.trim() || '';
    const systemPrompt =
      `You are SKAVIA Admin Copilot assisting ${session.fullName} (${session.primaryRole}).\n` +
      `Rules:\n` +
      `1. Report ONLY the verified backend facts below. Never invent numbers, approvals, or transactions.\n` +
      `2. Never suggest bypassing Step-Up MFA, Maker-Checker finance approvals, or RBAC/ABAC.\n` +
      `3. Preserve the 15% SKAVIA / 85% Worker / 0% Client surcharge fee policy.\n\n` +
      `Verified Authorized Data:\n${contextFacts.join('\n')}`;

    const messages = [
      { role: 'system', content: systemPrompt },
      ...history.slice(-8),
      { role: 'user', content: prompt },
    ];

    const attempts: Array<{ provider: string; url: string; key: string; model: string }> = [];
    if (groqKey) {
      attempts.push({
        provider: 'groq',
        url: 'https://api.groq.com/openai/v1/chat/completions',
        key: groqKey,
        model: process.env.GROQ_MODEL?.trim() || 'openai/gpt-oss-20b',
      });
    }
    if (openRouterKey) {
      attempts.push({
        provider: 'openrouter',
        url: 'https://openrouter.ai/api/v1/chat/completions',
        key: openRouterKey,
        model: process.env.OPENROUTER_MODEL?.trim() || 'openrouter/free',
      });
    }

    for (const attempt of attempts) {
      try {
        const res = await fetch(attempt.url, {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${attempt.key}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            model: attempt.model,
            messages,
            temperature: 0.4,
            max_tokens: 900,
          }),
        });
        if (!res.ok) continue;
        const json = (await res.json()) as {
          choices?: Array<{ message?: { content?: string } }>;
          model?: string;
        };
        const content = json.choices?.[0]?.message?.content?.trim();
        if (content) {
          return NextResponse.json({
            success: true,
            reply: content,
            provider: attempt.provider,
            model: json.model || attempt.model,
            aiProviderAvailable: true,
            toolTimeline,
          });
        }
      } catch {
        // Fail over to next provider or verified tool summary
      }
    }

    const fallbackReply =
      `**Verified Operational Summary (${session.primaryRole})**\n\n` +
      contextFacts.map((line) => `- ${line}`).join('\n') +
      `\n\n_Note: Cloud LLM provider key is not configured on this Web server; showing live database tool results directly without simulated AI text._`;

    return NextResponse.json({
      success: true,
      reply: fallbackReply,
      provider: 'verified-backend-tools',
      model: 'deterministic-summary',
      aiProviderAvailable: false,
      toolTimeline,
    });
  });
}