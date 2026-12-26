'use client';

import { useCallback, useEffect, useState } from 'react';
import { Building2, Plus } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import type { BranchSummary } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

export default function BranchesScreen() {
  const { session, openStepUp } = useAdminSession();
  const [branches, setBranches] = useState<BranchSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [showCreate, setShowCreate] = useState(false);
  const [name, setName] = useState('');
  const [code, setCode] = useState('');
  const [description, setDescription] = useState('');
  const [editingBranchId, setEditingBranchId] = useState<string | null>(null);
  const [editName, setEditName] = useState('');
  const [editDescription, setEditDescription] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const canManage = session.effectivePermissions.includes('branch.manage');

  const loadBranches = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await apiFetch<{ branches: BranchSummary[] }>('/api/admin/branches');
      setBranches(res.branches);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading branches.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadBranches();
  }, [loadBranches]);

  async function handleCreateBranch(e: React.FormEvent) {
    e.preventDefault();
    setSubmitting(true);
    setError(null);
    try {
      await apiFetch('/api/admin/branches', {
        method: 'POST',
        body: JSON.stringify({
          name: name.trim(),
          code: code.trim().toUpperCase(),
          description: description.trim() || undefined,
        }),
      });
      setName('');
      setCode('');
      setDescription('');
      setShowCreate(false);
      await loadBranches();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed creating branch.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleToggleActive(b: BranchSummary) {
    if (b.is_active && !window.confirm(`Deactivate ${b.name}? Customers will no longer be able to use this branch.`)) {
      return;
    }
    setError(null);
    try {
      await apiFetch(`/api/admin/branches/${b.branch_id}`, {
        method: 'PATCH',
        body: JSON.stringify({ isActive: !b.is_active }),
      });
      await loadBranches();
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        openStepUp();
      }
      setError(err instanceof AdminApiError ? err.message : 'Failed updating branch.');
    }
  }

  function startEditing(b: BranchSummary) {
    setEditingBranchId(b.branch_id);
    setEditName(b.name);
    setEditDescription(b.description || '');
  }

  async function handleSaveEdit(e: React.FormEvent, branchId: string) {
    e.preventDefault();
    setSubmitting(true);
    setError(null);
    try {
      await apiFetch(`/api/admin/branches/${branchId}`, {
        method: 'PATCH',
        body: JSON.stringify({
          name: editName.trim(),
          description: editDescription.trim() || null,
        }),
      });
      setEditingBranchId(null);
      await loadBranches();
    } catch (err) {
      if (err instanceof AdminApiError && err.code === 'STEP_UP_REQUIRED') {
        openStepUp();
      }
      setError(err instanceof AdminApiError ? err.message : 'Failed updating branch.');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight">Branches</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            The eight SKAVIA branches and their managers.
          </p>
        </div>
        {canManage && (
          <button
            type="button"
            onClick={() => setShowCreate((v) => !v)}
            className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
            style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
          >
            <Plus className="h-4 w-4" />
            New branch
          </button>
        )}
      </div>

      {showCreate && canManage && (
        <form
          onSubmit={handleCreateBranch}
          className="rounded-2xl border p-5 grid grid-cols-1 md:grid-cols-3 gap-4"
          style={{
            backgroundColor: 'var(--bg-surface)',
            borderColor: 'var(--border-subtle)',
          }}
        >
          <input
            type="text"
            required
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Branch Name (e.g. SKAVIA Logistics)"
            className="rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          />
          <input
            type="text"
            required
            value={code}
            onChange={(e) => setCode(e.target.value.toUpperCase())}
            placeholder="Code (e.g. LOG)"
            className="rounded-lg border px-3 py-2 text-sm font-mono-code"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          />
          <div className="flex gap-2">
            <input
              type="text"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Optional description"
              className="flex-1 rounded-lg border px-3 py-2 text-sm"
              style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
            />
            <button
              type="submit"
              disabled={submitting}
              className="rounded-lg px-4 py-2 text-xs font-semibold text-white"
              style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
            >
              {submitting ? 'Saving...' : 'Create'}
            </button>
          </div>
        </form>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadBranches()} />}

      {loading ? (
        <LoadingPanel />
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {branches.map((b) => (
            <div
              key={b.branch_id}
              className="rounded-2xl border p-5 space-y-3"
              style={{
                backgroundColor: 'var(--bg-surface)',
                borderColor: 'var(--border-subtle)',
              }}
            >
              <div className="flex items-start justify-between gap-2">
                <div className="flex items-center gap-2.5">
                  <div className="h-9 w-9 rounded-lg bg-blue-50 dark:bg-blue-950/60 text-[var(--brand-primary)] flex items-center justify-center">
                    <Building2 className="h-4 w-4" />
                  </div>
                  <div>
                    <h2 className="text-base font-semibold">{b.name}</h2>
                    <p className="text-xs font-mono-code" style={{ color: 'var(--text-muted)' }}>
                      Code: {b.code}
                    </p>
                  </div>
                </div>
                <StatusBadge status={b.is_active ? 'Active' : 'Suspended'} />
              </div>

              <p className="text-xs leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
                {b.description || 'Internal SKAVIA operational branch unit.'}
              </p>

              {editingBranchId === b.branch_id && (
                <form
                  onSubmit={(e) => void handleSaveEdit(e, b.branch_id)}
                  className="space-y-2 rounded-lg border p-3"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <input
                    type="text"
                    required
                    minLength={3}
                    value={editName}
                    onChange={(e) => setEditName(e.target.value)}
                    placeholder="Branch name"
                    className="w-full rounded border px-2.5 py-1.5 text-xs"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                  />
                  <input
                    type="text"
                    value={editDescription}
                    onChange={(e) => setEditDescription(e.target.value)}
                    placeholder="Description"
                    className="w-full rounded border px-2.5 py-1.5 text-xs"
                    style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                  />
                  <div className="flex justify-end gap-2">
                    <button
                      type="button"
                      onClick={() => setEditingBranchId(null)}
                      className="text-xs font-medium"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      disabled={submitting}
                      className="rounded px-2.5 py-1 text-xs font-semibold text-white"
                      style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                    >
                      Save
                    </button>
                  </div>
                </form>
              )}

              <div className="pt-2 border-t flex items-center justify-between text-xs" style={{ borderColor: 'var(--border-subtle)' }}>
                <span style={{ color: 'var(--text-muted)' }}>
                  Created {formatDateTime(b.created_at)}
                </span>
                {canManage && (
                  <div className="flex items-center gap-3">
                    <button
                      type="button"
                      onClick={() => startEditing(b)}
                      className="font-semibold text-slate-700 dark:text-slate-300 hover:underline"
                    >
                      Edit
                    </button>
                    <button
                      type="button"
                      onClick={() => void handleToggleActive(b)}
                      className="font-semibold text-[var(--brand-primary)] hover:underline"
                    >
                      {b.is_active ? 'Deactivate' : 'Activate'}
                    </button>
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

