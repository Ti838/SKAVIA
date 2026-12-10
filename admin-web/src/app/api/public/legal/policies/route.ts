import { NextResponse } from 'next/server';
import { getAdminRepository } from '@/server/db/store-factory';

export const dynamic = 'force-dynamic';

export async function GET(req: Request) {
  try {
    const requestedCode = new URL(req.url).searchParams.get('policyCode')?.trim();
    const requestedLanguage = new URL(req.url).searchParams.get('languageCode')?.trim().toLowerCase();
    const now = Date.now();
    const policies = await getAdminRepository().listLegalPolicies();
    const published = policies
      .filter((policy) => policy.status === 'Published'
        && policy.audience === 'all'
        && policy.effective_at !== null
        && new Date(policy.effective_at).getTime() <= now
        && (!policy.expires_at || new Date(policy.expires_at).getTime() > now)
        && (!requestedCode || policy.policy_code === requestedCode))
      .sort((a, b) => {
        const langA = requestedLanguage && a.language_code.toLowerCase() === requestedLanguage ? 1 : 0;
        const langB = requestedLanguage && b.language_code.toLowerCase() === requestedLanguage ? 1 : 0;
        return langB - langA || new Date(b.effective_at ?? 0).getTime() - new Date(a.effective_at ?? 0).getTime();
      })
      .map((policy) => ({
        policy_document_id: policy.policy_document_id,
        policy_code: policy.policy_code,
        version: policy.version,
        language_code: policy.language_code,
        audience: policy.audience,
        jurisdiction: policy.jurisdiction,
        title: policy.title,
        summary: policy.summary,
        body_markdown: policy.body_markdown,
        content_sha256: policy.content_sha256,
        is_mandatory: policy.is_mandatory,
        requires_reacceptance: policy.requires_reacceptance,
        effective_at: policy.effective_at,
      }));
    return NextResponse.json({ policies: published }, {
      headers: { 'Cache-Control': 'no-store' },
    });
  } catch {
    return NextResponse.json({ error: 'Legal policies are temporarily unavailable.' }, { status: 503 });
  }
}
