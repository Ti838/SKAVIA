import Link from 'next/link';
import { getServerEnvConfig } from '@/server/config/env';
import { createFinancialEcosystemServiceFromEnv } from '@/server/finance/financial-ecosystem-service';

export const dynamic = 'force-dynamic';

export default async function PublicDocumentVerifyPage({
  params,
}: {
  params: Promise<{ token: string }>;
}) {
  const { token } = await params;
  const decoded = decodeURIComponent(token);
  let result: Awaited<ReturnType<ReturnType<typeof createFinancialEcosystemServiceFromEnv>['verifyPublicDocument']>> = {
    verified: false,
  };

  try {
    const cfg = getServerEnvConfig();
    if (cfg.supabaseUrl && cfg.supabaseServiceRoleKey) {
      const svc = createFinancialEcosystemServiceFromEnv(cfg.supabaseUrl, cfg.supabaseServiceRoleKey);
      result = await svc.verifyPublicDocument(decoded);
    }
  } catch {
    result = { verified: false };
  }

  return (
    <main
      className="min-h-screen px-4 py-14"
      style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-primary)' }}
    >
      <div
        className="mx-auto max-w-xl rounded-2xl border p-6 sm:p-8 shadow-sm"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <p className="text-xs font-semibold uppercase tracking-widest" style={{ color: 'var(--brand-primary)' }}>
          SKAVIA Document Authenticity Portal
        </p>
        <h1 className="mt-2 text-2xl font-bold tracking-tight">
          {result.verified ? 'Verified SKAVIA Financial Document' : 'Document Not Found or Unverified'}
        </h1>
        <p className="mt-2 text-sm" style={{ color: 'var(--text-secondary)' }}>
          {result.verified
            ? 'This document matches an official record in SKAVIA. Personal customer/worker contact details are hidden for privacy protection.'
            : 'No verified financial document matched this reference number or verification code.'}
        </p>

        {result.verified && (
          <dl
            className="mt-6 divide-y divide-[var(--border-subtle)] rounded-xl border px-4 text-sm"
            style={{ backgroundColor: 'var(--bg-surface-subtle)', borderColor: 'var(--border-subtle)' }}
          >
            <div className="flex justify-between gap-3 py-3">
              <dt style={{ color: 'var(--text-muted)' }}>Document Number</dt>
              <dd className="font-mono font-semibold text-right break-all">{result.documentNumber}</dd>
            </div>
            <div className="flex justify-between gap-3 py-3">
              <dt style={{ color: 'var(--text-muted)' }}>Type</dt>
              <dd className="font-medium capitalize text-right">{String(result.documentType).replace(/_/g, ' ')}</dd>
            </div>
            <div className="flex justify-between gap-3 py-3">
              <dt style={{ color: 'var(--text-muted)' }}>Status</dt>
              <dd className="font-semibold text-emerald-700 dark:text-emerald-300 text-right">{result.status}</dd>
            </div>
            <div className="flex justify-between gap-3 py-3">
              <dt style={{ color: 'var(--text-muted)' }}>Verified Amount</dt>
              <dd className="font-semibold text-right">{result.currency} {Number(result.totalBdt ?? 0).toFixed(2)}</dd>
            </div>
            <div className="flex justify-between gap-3 py-3">
              <dt style={{ color: 'var(--text-muted)' }}>Issued At</dt>
              <dd className="text-right">{result.issuedAt ? new Date(result.issuedAt).toUTCString() : 'N/A'}</dd>
            </div>
            {result.branchName && (
              <div className="flex justify-between gap-3 py-3">
                <dt style={{ color: 'var(--text-muted)' }}>Branch</dt>
                <dd className="text-right">{result.branchName}</dd>
              </div>
            )}
          </dl>
        )}

        <div className="mt-6 flex items-center justify-between gap-3 text-xs" style={{ color: 'var(--text-muted)' }}>
          <span>Every Skill. Every Opportunity.</span>
          <Link href="/" className="font-semibold hover:underline" style={{ color: 'var(--brand-primary)' }}>
            Return to SKAVIA
          </Link>
        </div>
      </div>
    </main>
  );
}
