'use client';

import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { LoadingPanel } from '@/components/ui/StatePanels';

type Policy = {
  policy_document_id: string; policy_code: string; version: string; language_code: string;
  audience: string; jurisdiction: string; title: string; summary: string; body_markdown: string;
  content_sha256: string; is_mandatory: boolean; requires_reacceptance: boolean; status: 'Draft' | 'LegalReview' | 'Approved' | 'Published' | 'Retired';
  legal_review_reference: string | null; effective_at: string | null;
};

const audiences = ['all', 'customer', 'worker', 'business', 'team_leader', 'admin', 'staff'];
const inputClass = 'mt-1 w-full rounded-lg border border-neutral-300 bg-transparent px-3 py-2 text-sm dark:border-neutral-700';

export function LegalPoliciesScreen() {
  const [policies, setPolicies] = useState<Policy[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [reviewRefs, setReviewRefs] = useState<Record<string, string>>({});
  const [effectiveDates, setEffectiveDates] = useState<Record<string, string>>({});
  const [editingId, setEditingId] = useState<string | null>(null);
  const [form, setForm] = useState({ policyCode: '', version: '1.0', languageCode: 'en', audience: 'all', jurisdiction: 'unspecified', title: '', summary: '', bodyMarkdown: '', isMandatory: true, requiresReacceptance: true });

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const result = await apiFetch<{ policies: Policy[] }>('/api/admin/legal/policies');
      setPolicies(result.policies);
      setError('');
    } catch (cause) {
      setError(cause instanceof AdminApiError ? cause.message : 'Could not load the policy registry.');
    } finally {
      setLoading(false);
    }
  }, []);
  useEffect(() => { void load(); }, [load]);

  async function createDraft(event: FormEvent) {
    event.preventDefault(); setBusy(true); setError(''); setNotice('');
    try {
      if (editingId) {
        await apiFetch(`/api/admin/legal/policies/${editingId}`, { method: 'PATCH', body: JSON.stringify({ action: 'update_draft', ...form }) });
      } else {
        await apiFetch('/api/admin/legal/policies', { method: 'POST', body: JSON.stringify(form) });
      }
      setEditingId(null);
      setForm((value) => ({ ...value, policyCode: '', title: '', summary: '', bodyMarkdown: '' }));
      setNotice('Draft saved. Users cannot see it until legal review and publication.');
      await load();
    } catch (cause) { setError(cause instanceof Error ? cause.message : 'Could not save the draft.'); }
    finally { setBusy(false); }
  }

  async function transition(policy: Policy, action: string) {
    setBusy(true); setError(''); setNotice('');
    try {
      await apiFetch(`/api/admin/legal/policies/${policy.policy_document_id}`, {
        method: 'PATCH',
        body: JSON.stringify({ action, legalReviewReference: reviewRefs[policy.policy_document_id], effectiveAt: effectiveDates[policy.policy_document_id] }),
      });
      setNotice(`${policy.policy_code} moved to the next policy lifecycle state.`);
      await load();
    } catch (cause) { setError(cause instanceof Error ? cause.message : 'Policy transition failed.'); }
    finally { setBusy(false); }
  }

  function editDraft(policy: Policy) {
    setEditingId(policy.policy_document_id);
    setForm({
      policyCode: policy.policy_code, version: policy.version, languageCode: policy.language_code,
      audience: policy.audience, jurisdiction: policy.jurisdiction, title: policy.title,
      summary: policy.summary, bodyMarkdown: policy.body_markdown, isMandatory: policy.is_mandatory,
      requiresReacceptance: policy.requires_reacceptance,
    });
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  return <main className="mx-auto max-w-6xl space-y-6 p-4 md:p-8">
    <header><p className="text-xs font-semibold uppercase tracking-widest text-indigo-600">Super Admin · Governance</p><h1 className="mt-2 text-2xl font-bold">Legal Policy Registry</h1><p className="mt-2 max-w-3xl text-sm text-neutral-600 dark:text-neutral-300">Create versioned drafts, record qualified counsel review, and publish only approved text. Published content is immutable; changes require a new version.</p></header>
    <aside className="rounded-xl border border-amber-300 bg-amber-50 p-4 text-sm text-amber-950 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-100">Do not enter fabricated legal approvals or publish unreviewed policy text. Approval requires a counsel review reference and an effective date.</aside>
    {error && <p role="alert" className="rounded-lg bg-red-50 p-3 text-sm text-red-800 dark:bg-red-950/40 dark:text-red-200">{error}</p>}
    {notice && <p role="status" className="rounded-lg bg-emerald-50 p-3 text-sm text-emerald-800 dark:bg-emerald-950/40 dark:text-emerald-200">{notice}</p>}
    <section className="rounded-2xl border bg-white p-5 dark:border-[var(--border-subtle)] dark:bg-[var(--bg-surface)]">
      <h2 className="font-semibold">{editingId ? 'Edit draft' : 'New draft'}</h2>
      <form onSubmit={createDraft} className="mt-4 grid gap-4 md:grid-cols-2">
        <label className="text-sm">Policy ID<input required pattern="[A-Z0-9_-]{2,80}" value={form.policyCode} onChange={(e) => setForm({ ...form, policyCode: e.target.value.toUpperCase() })} className={inputClass} /></label>
        <label className="text-sm">Version<input required maxLength={40} value={form.version} onChange={(e) => setForm({ ...form, version: e.target.value })} className={inputClass} /></label>
        <label className="text-sm">Language<select value={form.languageCode} onChange={(e) => setForm({ ...form, languageCode: e.target.value })} className={inputClass}><option value="en">English</option><option value="bn">বাংলা</option></select></label>
        <label className="text-sm">Audience<select value={form.audience} onChange={(e) => setForm({ ...form, audience: e.target.value })} className={inputClass}>{audiences.map((audience) => <option key={audience}>{audience}</option>)}</select></label>
        <label className="text-sm">Jurisdiction<input required maxLength={80} value={form.jurisdiction} onChange={(e) => setForm({ ...form, jurisdiction: e.target.value })} className={inputClass} /></label>
        <label className="text-sm">Title<input required maxLength={240} value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} className={inputClass} /></label>
        <label className="text-sm md:col-span-2">Summary<textarea maxLength={4000} value={form.summary} onChange={(e) => setForm({ ...form, summary: e.target.value })} rows={2} className={inputClass} /></label>
        <label className="text-sm md:col-span-2">Full text<textarea required minLength={20} maxLength={200000} value={form.bodyMarkdown} onChange={(e) => setForm({ ...form, bodyMarkdown: e.target.value })} rows={8} className={`${inputClass} font-mono text-xs`} /></label>
        <div className="flex flex-wrap gap-5 text-sm md:col-span-2"><label className="flex items-center gap-2"><input type="checkbox" checked={form.isMandatory} onChange={(e) => setForm({ ...form, isMandatory: e.target.checked })} />Mandatory</label><label className="flex items-center gap-2"><input type="checkbox" checked={form.requiresReacceptance} onChange={(e) => setForm({ ...form, requiresReacceptance: e.target.checked })} />Re-accept on new version</label></div>
        <div className="flex gap-2 md:col-span-2"><button disabled={busy} className="rounded-lg bg-indigo-700 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50">{editingId ? 'Save changes' : 'Save draft'}</button>{editingId && <button type="button" onClick={() => { setEditingId(null); setForm({ policyCode: '', version: '1.0', languageCode: 'en', audience: 'all', jurisdiction: 'unspecified', title: '', summary: '', bodyMarkdown: '', isMandatory: true, requiresReacceptance: true }); }} className="rounded-lg border px-4 py-2 text-sm">Cancel edit</button>}</div>
      </form>
    </section>
    <section className="space-y-3"><div className="flex items-center justify-between"><h2 className="text-lg font-semibold">Policy versions</h2><button onClick={() => void load()} className="rounded-lg border px-3 py-2 text-xs">Refresh</button></div>
      {loading ? <LoadingPanel /> : !policies.length ? <p className="rounded-xl border p-6 text-sm text-neutral-500">No policies recorded.</p> : policies.map((policy) => <article key={policy.policy_document_id} className="rounded-xl border bg-white p-4 dark:border-[var(--border-subtle)] dark:bg-[var(--bg-surface)]">
        <div className="flex flex-wrap justify-between gap-3"><div><div className="flex items-center gap-2"><h3 className="font-semibold">{policy.title}</h3><span className="rounded-full bg-neutral-100 px-2 py-1 text-xs dark:bg-neutral-800">{policy.status}</span></div><p className="mt-1 text-xs text-neutral-500">{policy.policy_code} · v{policy.version} · {policy.language_code} · {policy.audience} · {policy.jurisdiction}</p><p className="mt-2 text-sm text-neutral-600 dark:text-neutral-300">{policy.summary || 'No summary.'}</p></div><span className="text-xs text-neutral-500">{policy.is_mandatory ? 'Mandatory' : 'Optional'}</span></div>
        <details className="mt-3"><summary className="cursor-pointer text-xs text-indigo-700 dark:text-indigo-300">View text and content hash</summary><pre className="mt-2 max-h-48 overflow-auto whitespace-pre-wrap rounded-lg bg-[var(--bg-surface-subtle)] p-3 text-xs dark:bg-[var(--bg-surface-subtle)]">{policy.body_markdown}{'\n\nSHA-256: '}{policy.content_sha256}</pre></details>
        <div className="mt-4 flex flex-wrap items-end gap-2">
          {policy.status === 'Draft' && <button disabled={busy} onClick={() => editDraft(policy)} className="rounded-lg border px-3 py-2 text-xs">Edit draft</button>}
          {policy.status === 'Draft' && <button disabled={busy} onClick={() => void transition(policy, 'submit_for_review')} className="rounded-lg border px-3 py-2 text-xs">Submit for legal review</button>}
          {policy.status === 'LegalReview' && <><button disabled={busy} onClick={() => void transition(policy, 'return_to_draft')} className="rounded-lg border px-3 py-2 text-xs">Return to draft</button><label className="text-xs">Counsel reference<input value={reviewRefs[policy.policy_document_id] ?? ''} onChange={(e) => setReviewRefs({ ...reviewRefs, [policy.policy_document_id]: e.target.value })} className={inputClass} /></label><button disabled={busy || !(reviewRefs[policy.policy_document_id] ?? '').trim()} onClick={() => void transition(policy, 'approve')} className="rounded-lg bg-blue-700 px-3 py-2 text-xs text-white disabled:opacity-50">Record approval</button></>}
          {policy.status === 'Approved' && <><label className="text-xs">Effective date/time<input type="datetime-local" value={effectiveDates[policy.policy_document_id] ?? ''} onChange={(e) => setEffectiveDates({ ...effectiveDates, [policy.policy_document_id]: e.target.value })} className={inputClass} /></label><button disabled={busy || !effectiveDates[policy.policy_document_id]} onClick={() => void transition(policy, 'publish')} className="rounded-lg bg-emerald-700 px-3 py-2 text-xs text-white disabled:opacity-50">Publish</button></>}
          {policy.status === 'Published' && <button disabled={busy} onClick={() => void transition(policy, 'retire')} className="rounded-lg border border-amber-400 px-3 py-2 text-xs text-amber-800">Retire</button>}
        </div>
      </article>)}
    </section>
  </main>;
}
