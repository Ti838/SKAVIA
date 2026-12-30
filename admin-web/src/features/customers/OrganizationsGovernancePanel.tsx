'use client';

import { useCallback, useEffect, useState } from 'react';
import { Search } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { SideDrawer } from '@/components/ui/SideDrawer';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ConfirmModal } from '@/components/ui/ConfirmModal';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

export interface AdminOrgMemberDto {
  member_id: string;
  user_id: string;
  org_role: string;
  status: string;
  joined_at: string;
}

export interface AdminOrganizationDto {
  organization_id: string;
  owner_user_id: string;
  name: string;
  legal_name: string | null;
  trade_license: string | null;
  tax_bin: string | null;
  branch_id: string | null;
  verification_status: 'Pending' | 'Verified' | 'Rejected' | 'Suspended';
  is_active: boolean;
  created_at: string;
  organization_members?: AdminOrgMemberDto[];
}

const ORG_STATUSES = ['All', 'Pending', 'Verified', 'Rejected', 'Suspended'] as const;

export default function OrganizationsGovernancePanel() {
  const { session, selectedBranchId } = useAdminSession();
  const [orgs, setOrgs] = useState<AdminOrganizationDto[]>([]);
  const [statusFilter, setStatusFilter] = useState<string>('All');
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [selected, setSelected] = useState<AdminOrganizationDto | null>(null);
  const [pendingAction, setPendingAction] = useState<'verify' | 'reject' | 'suspend' | 'reactivate' | null>(null);
  const [mutating, setMutating] = useState(false);

  const canUpdate = session.effectivePermissions.includes('customer.update');
  const canSuspend = session.effectivePermissions.includes('customer.suspend');

  const loadOrganizations = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = new URLSearchParams();
      if (selectedBranchId) qs.set('branchId', selectedBranchId);
      if (statusFilter !== 'All') qs.set('status', statusFilter);
      if (search.trim()) qs.set('search', search.trim());
      const res = await apiFetch<{ organizations: AdminOrganizationDto[] }>(
        `/api/admin/organizations?${qs.toString()}`
      );
      setOrgs(res.organizations);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading organizations.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, statusFilter, search]);

  useEffect(() => {
    void loadOrganizations();
  }, [loadOrganizations]);

  async function applyAction(reason: string) {
    if (!selected || !pendingAction) return;
    setMutating(true);
    try {
      const payload: Record<string, unknown> = { reason };
      if (pendingAction === 'verify') payload.verificationStatus = 'Verified';
      if (pendingAction === 'reject') payload.verificationStatus = 'Rejected';
      if (pendingAction === 'suspend') {
        payload.isActive = false;
        payload.verificationStatus = 'Suspended';
      }
      if (pendingAction === 'reactivate') {
        payload.isActive = true;
        payload.verificationStatus = 'Verified';
      }

      const res = await apiFetch<{ organization: AdminOrganizationDto }>(
        `/api/admin/organizations/${selected.organization_id}`,
        { method: 'PATCH', body: JSON.stringify(payload) }
      );
      setSelected({ ...selected, ...res.organization });
      setPendingAction(null);
      await loadOrganizations();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed updating organization.');
    } finally {
      setMutating(false);
    }
  }

  const columns: TableColumn<AdminOrganizationDto>[] = [
    {
      key: 'name',
      header: 'Organization',
      render: (r) => (
        <div>
          <p className="font-semibold">{r.name}</p>
          <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
            {r.trade_license || r.legal_name || r.organization_id.slice(0, 8)}
          </p>
        </div>
      ),
    },
    {
      key: 'members',
      header: 'Members',
      render: (r) => <span>{r.organization_members?.length ?? 0}</span>,
    },
    {
      key: 'verification',
      header: 'Verification',
      render: (r) => <StatusBadge status={r.verification_status} />,
    },
    {
      key: 'active',
      header: 'State',
      render: (r) => <StatusBadge status={r.is_active ? 'active' : 'suspended'} />,
    },
    {
      key: 'created',
      header: 'Created',
      render: (r) => <span className="text-xs">{formatDateTime(r.created_at)}</span>,
    },
  ];

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {ORG_STATUSES.map((st) => (
            <button
              key={st}
              type="button"
              onClick={() => setStatusFilter(st)}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold border transition ${
                statusFilter === st
                  ? 'bg-blue-700 text-white border-blue-700'
                  : 'hover:bg-slate-100 dark:hover:bg-slate-800'
              }`}
              style={
                statusFilter !== st
                  ? { borderColor: 'var(--border-subtle)', color: 'var(--text-secondary)' }
                  : undefined
              }
            >
              {st}
            </button>
          ))}
        </div>

        <div className="relative w-full sm:w-72">
          <Search className="h-4 w-4 absolute left-3 top-2.5" style={{ color: 'var(--text-muted)' }} />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search org name, license..."
            className="w-full rounded-lg border pl-9 pr-3 py-2 text-sm outline-none focus:ring-2 focus:ring-blue-500"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          />
        </div>
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadOrganizations()} />}
      {loading ? (
        <LoadingPanel />
      ) : (
        <DataTable
          columns={columns}
          rows={orgs}
          rowKey={(r) => r.organization_id}
          onRowClick={(r) => setSelected(r)}
        />
      )}

      <SideDrawer
        error={error}
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title={selected?.name ?? 'Organization'}
        subtitle={selected ? `${selected.verification_status} · ${selected.organization_id}` : undefined}
      >
        {selected && (
          <div className="space-y-4 text-sm">
            <div className="grid grid-cols-2 gap-3">
              <div>
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Legal Name</p>
                <p className="font-semibold">{selected.legal_name ?? '—'}</p>
              </div>
              <div>
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Trade License</p>
                <p className="font-semibold">{selected.trade_license ?? '—'}</p>
              </div>
              <div>
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Tax BIN</p>
                <p className="font-semibold">{selected.tax_bin ?? '—'}</p>
              </div>
              <div>
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>Status</p>
                <StatusBadge status={selected.is_active ? 'active' : 'suspended'} />
              </div>
            </div>

            <div>
              <p className="text-xs font-semibold mb-2" style={{ color: 'var(--text-muted)' }}>
                Organization Members ({selected.organization_members?.length ?? 0})
              </p>
              <div className="space-y-1.5">
                {(selected.organization_members ?? []).map((m) => (
                  <div
                    key={m.member_id}
                    className="flex items-center justify-between rounded-lg border px-3 py-2"
                    style={{ borderColor: 'var(--border-subtle)' }}
                  >
                    <span className="font-mono text-xs">{m.user_id}</span>
                    <span className="text-xs font-semibold">{m.org_role} · {m.status}</span>
                  </div>
                ))}
              </div>
            </div>

            <div className="flex flex-wrap gap-2 pt-2">
              {canUpdate && selected.verification_status !== 'Verified' && (
                <button
                  type="button"
                  onClick={() => setPendingAction('verify')}
                  className="rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Verify Organization
                </button>
              )}
              {canUpdate && selected.verification_status !== 'Rejected' && (
                <button
                  type="button"
                  onClick={() => setPendingAction('reject')}
                  className="rounded-lg bg-amber-600 px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Reject
                </button>
              )}
              {canSuspend && selected.is_active && (
                <button
                  type="button"
                  onClick={() => setPendingAction('suspend')}
                  className="rounded-lg bg-rose-600 px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Suspend
                </button>
              )}
              {canSuspend && !selected.is_active && (
                <button
                  type="button"
                  onClick={() => setPendingAction('reactivate')}
                  className="rounded-lg bg-blue-700 px-3 py-1.5 text-xs font-semibold text-white"
                >
                  Reactivate
                </button>
              )}
            </div>
          </div>
        )}
      </SideDrawer>

      <ConfirmModal
        open={Boolean(pendingAction)}
        title={`Confirm Organization ${pendingAction ?? ''}`}
        description="This administrative decision is recorded in the immutable audit log."
        requireReason
        loading={mutating}
        onCancel={() => setPendingAction(null)}
        onConfirm={(reason) => void applyAction(reason ?? 'Admin governance review')}
      />
    </div>
  );
}
