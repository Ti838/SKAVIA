'use client';

import { useEffect, useState } from 'react';
import { PolicyBody } from './PolicyBody';

type PublishedPolicy = {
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
  effective_at: string;
};

export function PublishedPolicyPage({
  policyCode,
  fallbackTitle,
  fallbackSummary,
}: {
  policyCode: string;
  fallbackTitle: string;
  fallbackSummary?: string;
}) {
  const [policy, setPolicy] = useState<PublishedPolicy | null>(null);
  const [state, setState] = useState<'loading' | 'ready' | 'empty' | 'error'>('loading');

  useEffect(() => {
    const abort = new AbortController();
    const languageCode = navigator.language.toLowerCase().startsWith('bn') ? 'bn' : 'en';
    fetch(`/api/public/legal/policies?policyCode=${encodeURIComponent(policyCode)}&languageCode=${languageCode}`, { signal: abort.signal, cache: 'no-store' })
      .then(async (response) => {
        if (!response.ok) throw new Error('Policy request failed.');
        return response.json() as Promise<{ policies: PublishedPolicy[] }>;
      })
      .then((result) => {
        const current = result.policies[0];
        setPolicy(current ?? null);
        setState(current ? 'ready' : 'empty');
      })
      .catch((error: unknown) => {
        if (error instanceof DOMException && error.name === 'AbortError') return;
        setState('error');
      });
    return () => abort.abort();
  }, [policyCode]);

  return (
    <main className="mx-auto min-h-[70vh] max-w-4xl px-5 py-12 md:py-20">
      <p className="text-sm font-medium" style={{ color: 'var(--text-secondary)' }}>Legal</p>
      {state === 'loading' && (
        <div className="mt-4">
          <h1 className="text-2xl font-bold">{fallbackTitle}</h1>
          <p className="mt-3 text-sm text-neutral-500" role="status">Loading current policy…</p>
        </div>
      )}
      {state === 'empty' && (
        <section className="mt-6 space-y-4 rounded-2xl border border-amber-300 bg-amber-50 p-6 text-amber-950 dark:border-amber-900 dark:bg-amber-950/30 dark:text-amber-100">
          <h1 className="text-2xl font-bold">{fallbackTitle}</h1>
          {fallbackSummary && <p className="text-sm leading-relaxed">{fallbackSummary}</p>}
          <p className="text-xs opacity-80">
            The full policy has not been published yet. If you have a question about it, contact SKAVIA support.
          </p>
        </section>
      )}
      {state === 'error' && (
        <section className="mt-6 rounded-2xl border border-red-300 bg-red-50 p-4 text-red-800 dark:bg-red-950/30 dark:text-red-200" role="alert">
          <h1 className="text-2xl font-bold">{fallbackTitle}</h1>
          <p className="mt-2 text-sm">The current policy could not be loaded. Please retry later.</p>
        </section>
      )}
      {policy && (
        <article className="mt-6 rounded-2xl border bg-white p-6 shadow-sm dark:border-[var(--border-subtle)] dark:bg-[var(--bg-surface)] md:p-10">
          <h1 className="text-3xl font-bold">{policy.title}</h1>
          <p className="mt-3 text-sm text-neutral-500">
            Version {policy.version}, in effect from{' '}
            {new Date(policy.effective_at).toLocaleDateString(policy.language_code === 'bn' ? 'bn-BD' : 'en-GB', {
              dateStyle: 'long',
            })}
          </p>
          {policy.summary && (
            <p className="mt-6 rounded-xl bg-[var(--bg-surface-subtle)] p-4 text-sm dark:bg-[var(--bg-surface-subtle)]">
              {policy.summary}
            </p>
          )}
          <PolicyBody markdown={policy.body_markdown} />
          <details className="mt-10 border-t pt-4 text-xs text-neutral-500">
            <summary className="cursor-pointer">Document details</summary>
            <p className="mt-2 break-all">
              {policy.policy_code}, {policy.jurisdiction}. SHA-256: {policy.content_sha256}
            </p>
          </details>
        </article>
      )}
    </main>
  );
}
