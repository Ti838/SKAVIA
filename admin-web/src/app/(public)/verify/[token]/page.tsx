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
    <main className="min-h-screen bg-slate-50 px-4 py-14 text-slate-900">
      <div className="mx-auto max-w-xl rounded-2xl border border-slate-200 bg-white p-8 shadow-sm">
        <p className="text-xs font-semibold uppercase tracking-widest text-blue-700">
          SKAVIA Document Authenticity Portal
        </p>
        <h1 className="mt-2 text-2xl font-bold tracking-tight">
          {result.verified ? 'Verified SKAVIA Financial Document' : 'Document Not Found or Unverified'}
        </h1>
        <p className="mt-2 text-sm text-slate-600">
          {result.verified
            ? 'This document matches an official record in SKAVIA. Personal customer/worker contact details are hidden for privacy protection.'
            : 'No verified financial document matched this reference number or verification code.'}
        </p>

        {result.verified && (
          <dl className="mt-6 divide-y divide-slate-100 rounded-xl border border-slate-200 bg-slate-50/60 px-4 text-sm">
            <div className="flex justify-between py-3">
              <dt className="text-slate-500">Document Number</dt>
              <dd className="font-mono font-semibold">{result.documentNumber}</dd>
            </div>
            <div className="flex justify-between py-3">
              <dt className="text-slate-500">Type</dt>
              <dd className="font-medium capitalize">{String(result.documentType).replace(/_/g, ' ')}</dd>
            </div>
            <div className="flex justify-between py-3">
              <dt className="text-slate-500">Status</dt>
              <dd className="font-semibold text-emerald-700">{result.status}</dd>
            </div>
            <div className="flex justify-between py-3">
              <dt className="text-slate-500">Verified Amount</dt>
              <dd className="font-semibold">{result.currency} {Number(result.totalBdt ?? 0).toFixed(2)}</dd>
            </div>
            <div className="flex justify-between py-3">
              <dt className="text-slate-500">Issued At</dt>
              <dd>{result.issuedAt ? new Date(result.issuedAt).toUTCString() : 'N/A'}</dd>
            </div>
            {result.branchName && (
              <div className="flex justify-between py-3">
                <dt className="text-slate-500">Branch</dt>
                <dd>{result.branchName}</dd>
              </div>
            )}
          </dl>
        )}

        <div className="mt-6 flex items-center justify-between text-xs text-slate-500">
          <span>Every Skill. Every Opportunity.</span>
          <Link href="/" className="font-semibold text-blue-700 hover:underline">
            Return to SKAVIA
          </Link>
        </div>
      </div>
    </main>
  );
}
