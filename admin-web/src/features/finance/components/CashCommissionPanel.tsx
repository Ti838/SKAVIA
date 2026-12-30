'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { CASH_COMMISSION_METHODS, type CashCommissionDue } from '@/lib/contracts';
import { formatBdt } from '@/lib/formatters';

interface Draft {
  amount: string;
  method: (typeof CASH_COMMISSION_METHODS)[number];
  reference: string;
}

const EMPTY_DRAFT: Draft = { amount: '', method: 'bKash', reference: '' };

const fieldStyle = { backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' };

/** Cash-job commission still owed, and recording what was sent to the company by hand. */
export function CashCommissionPanel({
  selectedBranchId,
  canRecord,
}: {
  selectedBranchId: string | null;
  canRecord: boolean;
}) {
  const [dues, setDues] = useState<CashCommissionDue[] | null>(null);
  const [drafts, setDrafts] = useState<Record<string, Draft>>({});
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  const load = useCallback(async () => {
    const qs = selectedBranchId ? `?branchId=${encodeURIComponent(selectedBranchId)}` : '';
    try {
      const res = await apiFetch<{ dues: CashCommissionDue[] }>(`/api/admin/finance/commissions${qs}`);
      setDues(res.dues);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not load commission dues.');
    }
  }, [selectedBranchId]);

  useEffect(() => {
    void load();
  }, [load]);

  async function record(due: CashCommissionDue) {
    const draft = drafts[due.worker_profile_id] ?? EMPTY_DRAFT;
    const amount = Number(draft.amount);
    const reference = draft.reference.trim();
    setMessage(null);
    if (!(amount > 0) || amount > due.outstanding) {
      setError(`Enter an amount up to ${formatBdt(due.outstanding)}.`);
      return;
    }
    if (reference.length < 4) {
      setError('Enter the bKash transaction ID or cash receipt number (min 4 characters).');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      const res = await apiFetch<{ receipt: { already_recorded: boolean } }>(
        '/api/admin/finance/commissions',
        {
          method: 'POST',
          body: JSON.stringify({
            workerProfileId: due.worker_profile_id,
            amount,
            method: draft.method,
            reference,
          }),
        }
      );
      setDrafts((prev) => ({ ...prev, [due.worker_profile_id]: EMPTY_DRAFT }));
      setMessage(
        res.receipt.already_recorded
          ? `Reference ${reference} was already recorded. Nothing changed.`
          : `Recorded ${formatBdt(amount)} from ${due.worker_name}.`
      );
      await load();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not record the payment.');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <section className="space-y-3">
      <h2 className="text-base font-semibold">Cash-job commission due</h2>
      {error && (
        <p role="alert" className="text-xs font-semibold text-red-600">
          {error}
        </p>
      )}
      {message && <p className="text-xs font-semibold">{message}</p>}
      {dues === null || dues.length === 0 ? (
        <div
          className="rounded-2xl border p-5 text-xs"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}
        >
          {dues === null ? (error ? 'Not loaded.' : 'Loading…') : 'No specialist owes commission.'}
        </div>
      ) : (
        <div className="space-y-2.5">
          {dues.map((due) => {
            const draft = drafts[due.worker_profile_id] ?? EMPTY_DRAFT;
            const update = (patch: Partial<Draft>) =>
              setDrafts((prev) => ({ ...prev, [due.worker_profile_id]: { ...draft, ...patch } }));
            return (
              <div
                key={due.worker_profile_id}
                className="rounded-2xl border p-4 flex flex-wrap items-center justify-between gap-3"
                style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
              >
                <div>
                  <p className="text-sm font-semibold">
                    {due.worker_name} &middot; {formatBdt(due.outstanding)} due
                  </p>
                  <p className="text-xs font-mono-code" style={{ color: 'var(--text-muted)' }}>
                    {due.worker_profile_id.slice(0, 8)}
                  </p>
                </div>
                {canRecord && (
                  <div className="flex flex-wrap items-center gap-2">
                    <input
                      type="number"
                      min="0.01"
                      step="0.01"
                      max={due.outstanding}
                      aria-label={`Amount received from ${due.worker_name}`}
                      placeholder="Amount"
                      value={draft.amount}
                      onChange={(e) => update({ amount: e.target.value })}
                      className="rounded-lg border px-2.5 py-1 text-xs w-24"
                      style={fieldStyle}
                    />
                    <select
                      aria-label={`Payment method for ${due.worker_name}`}
                      value={draft.method}
                      onChange={(e) => update({ method: e.target.value as Draft['method'] })}
                      className="rounded-lg border px-2 py-1 text-xs"
                      style={fieldStyle}
                    >
                      {CASH_COMMISSION_METHODS.map((method) => (
                        <option key={method} value={method}>
                          {method}
                        </option>
                      ))}
                    </select>
                    <input
                      type="text"
                      aria-label={`Payment reference for ${due.worker_name}`}
                      placeholder="TrxID / receipt no."
                      value={draft.reference}
                      onChange={(e) => update({ reference: e.target.value })}
                      className="rounded-lg border px-2.5 py-1 text-xs w-44"
                      style={fieldStyle}
                    />
                    <button
                      type="button"
                      disabled={submitting}
                      onClick={() => void record(due)}
                      className="rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white"
                    >
                      Record payment received
                    </button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}
    </section>
  );
}
