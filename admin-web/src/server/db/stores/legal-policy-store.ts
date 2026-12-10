import { createHash } from 'node:crypto';
import type { SupabaseClient } from '@supabase/supabase-js';
import type { LegalPolicyRecord } from '../repository';

export class SupabaseLegalPolicyStore {
  constructor(private readonly db: SupabaseClient) {}

  async list(): Promise<LegalPolicyRecord[]> {
    const { data, error } = await this.db
      .from('legal_policy_documents')
      .select('*')
      .order('updated_at', { ascending: false });
    if (error) throw new Error(`Failed to list legal policies: ${error.message}`);
    return (data ?? []) as LegalPolicyRecord[];
  }

  async create(input: {
    policyCode: string;
    version: string;
    languageCode: string;
    audience: string;
    jurisdiction: string;
    title: string;
    summary: string;
    bodyMarkdown: string;
    isMandatory: boolean;
    requiresReacceptance: boolean;
    actorUserId: string;
  }): Promise<LegalPolicyRecord> {
    const contentSha256 = createHash('sha256').update(input.bodyMarkdown, 'utf8').digest('hex');
    const { data, error } = await this.db
      .from('legal_policy_documents')
      .insert({
        policy_code: input.policyCode,
        version: input.version,
        language_code: input.languageCode,
        audience: input.audience,
        jurisdiction: input.jurisdiction,
        title: input.title,
        summary: input.summary,
        body_markdown: input.bodyMarkdown,
        content_sha256: contentSha256,
        is_mandatory: input.isMandatory,
        requires_reacceptance: input.requiresReacceptance,
        status: 'Draft',
        created_by: input.actorUserId,
      })
      .select('*')
      .single();
    if (error || !data) throw new Error(`Failed to create legal policy draft: ${error?.message ?? 'No row returned.'}`);
    return data as LegalPolicyRecord;
  }

  async updateDraft(input: {
    policyDocumentId: string;
    policyCode: string;
    version: string;
    languageCode: string;
    audience: string;
    jurisdiction: string;
    title: string;
    summary: string;
    bodyMarkdown: string;
    isMandatory: boolean;
    requiresReacceptance: boolean;
  }): Promise<LegalPolicyRecord> {
    const contentSha256 = createHash('sha256').update(input.bodyMarkdown, 'utf8').digest('hex');
    const { data, error } = await this.db
      .from('legal_policy_documents')
      .update({
        policy_code: input.policyCode,
        version: input.version,
        language_code: input.languageCode,
        audience: input.audience,
        jurisdiction: input.jurisdiction,
        title: input.title,
        summary: input.summary,
        body_markdown: input.bodyMarkdown,
        content_sha256: contentSha256,
        is_mandatory: input.isMandatory,
        requires_reacceptance: input.requiresReacceptance,
      })
      .eq('policy_document_id', input.policyDocumentId)
      .eq('status', 'Draft')
      .select('*')
      .maybeSingle();
    if (error || !data) throw new Error(`Draft could not be updated: ${error?.message ?? 'Only Draft policies can be edited.'}`);
    return data as LegalPolicyRecord;
  }

  async transition(input: {
    policyDocumentId: string;
    action: 'submit_for_review' | 'return_to_draft' | 'approve' | 'publish' | 'retire';
    actorUserId: string;
    legalReviewReference?: string;
    effectiveAt?: string;
  }): Promise<LegalPolicyRecord> {
    const { data: current, error: readError } = await this.db
      .from('legal_policy_documents')
      .select('status')
      .eq('policy_document_id', input.policyDocumentId)
      .maybeSingle();
    if (readError || !current) throw new Error(readError?.message ?? 'Legal policy was not found.');

    const now = new Date().toISOString();
    const transitions = {
      submit_for_review: { from: 'Draft', status: 'LegalReview' },
      return_to_draft: { from: 'LegalReview', status: 'Draft' },
      approve: { from: 'LegalReview', status: 'Approved' },
      publish: { from: 'Approved', status: 'Published' },
      retire: { from: 'Published', status: 'Retired' },
    } as const;
    const transition = transitions[input.action];
    if (current.status !== transition.from) {
      throw new Error(`Cannot ${input.action.replaceAll('_', ' ')} a policy in ${current.status} status.`);
    }

    const patch: Record<string, unknown> = { status: transition.status };
    if (input.action === 'approve') {
      const reference = input.legalReviewReference?.trim();
      if (!reference) throw new Error('A counsel review reference is required before approval.');
      patch.approved_by = input.actorUserId;
      patch.approved_at = now;
      patch.legal_review_reference = reference;
    } else if (input.action === 'publish') {
      const effectiveAt = input.effectiveAt ? new Date(input.effectiveAt) : null;
      if (!effectiveAt || Number.isNaN(effectiveAt.getTime()) || effectiveAt.getTime() < Date.now() - 60_000) {
        throw new Error('A valid future effective date is required before publication.');
      }
      patch.published_by = input.actorUserId;
      patch.published_at = now;
      patch.effective_at = effectiveAt.toISOString();
    } else if (input.action === 'retire') {
      patch.retired_at = now;
    }

    const { data, error } = await this.db
      .from('legal_policy_documents')
      .update(patch)
      .eq('policy_document_id', input.policyDocumentId)
      .eq('status', transition.from)
      .select('*')
      .maybeSingle();
    if (error || !data) throw new Error(`Policy transition was rejected: ${error?.message ?? 'The record changed concurrently.'}`);
    return data as LegalPolicyRecord;
  }
}
