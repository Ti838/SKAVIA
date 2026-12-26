export type LegalPolicyStatus = 'Draft' | 'LegalReview' | 'Approved' | 'Published' | 'Retired';

export interface LegalPolicyRecord {
  policy_document_id: string;
  policy_code: string;
  version: string;
  language_code: string;
  audience: string;
  jurisdiction: string;
  title: string;
  summary: string;
  body_markdown: string;
  content_sha256: string;
  is_mandatory: boolean;
  requires_reacceptance: boolean;
  status: LegalPolicyStatus;
  effective_at: string | null;
  expires_at: string | null;
  created_by: string | null;
  approved_by: string | null;
  approved_at: string | null;
  legal_review_reference: string | null;
  published_by: string | null;
  published_at: string | null;
  retired_at: string | null;
  created_at: string;
  updated_at: string;
}
