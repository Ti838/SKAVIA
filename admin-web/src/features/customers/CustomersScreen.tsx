'use client';

import { useCallback, useEffect, useState } from 'react';
import { Search } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import type { CustomerDirectoryDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { SideDrawer } from '@/components/ui/SideDrawer';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ConfirmModal } from '@/components/ui/ConfirmModal';
import { useRecordFromUrl } from '@/components/ui/use-record-from-url';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import OrganizationsGovernancePanel from './OrganizationsGovernancePanel';

const CUSTOMER_TYPES = ['All', 'Individual', 'Business Client', 'Organization'] as const;

export default function CustomersScreen() {
  const { session, selectedBranchId } = useAdminSession();
  const [customers, setCustomers] = useState<CustomerDirectoryDto[]>([]);
  const [viewMode, setViewMode] = useState<'customers' | 'organizations'>('customers');
  const [customerType, setCustomerType] = useState<string>('All');
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [selected, setSelected] = useState<CustomerDirectoryDto | null>(null);
  const [editFullName, setEditFullName] = useState('');
  const [editLocation, setEditLocation] = useState('');
  const [confirmSuspend, setConfirmSuspend] = useState<'suspend' | 'activate' | null>(null);
  const [mutating, setMutating] = useState(false);

  const canSuspend = session.effectivePermissions.includes('customer.suspend');
  const canUpdate = session.effectivePermissions.includes('customer.update');

  const loadCustomers = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = new URLSearchParams();
      if (selectedBranchId) qs.set('branchId', selectedBranchId);
      if (customerType !== 'All') qs.set('type', customerType);
      if (search.trim()) qs.set('search', search.trim());
      const res = await apiFetch<{ customers: CustomerDirectoryDto[] }>(
        `/api/admin/customers?${qs.toString()}`
      );
      setCustomers(res.customers);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading customers.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, customerType, search]);

  useEffect(() => {
    void loadCustomers();
  }, [loadCustomers]);

  function openCustomer(customer: CustomerDirectoryDto) {
    setError(null);
    setSelected(customer);
    setEditFullName(customer.full_name);
    setEditLocation(customer.location || '');
  }

  useRecordFromUrl(async (id) => {
    try {
      const res = await apiFetch<{ customers: CustomerDirectoryDto[] }>(`/api/admin/customers?id=${encodeURIComponent(id)}`);
      const found = res.customers.find((c) => c.user_id === id);
      if (found) openCustomer(found);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not open that customer.');
    }
  });

  async function handleAccountStatusChange(reason: string) {
    if (!selected || !confirmSuspend) return;
    setMutating(true);
    try {
      const nextStatus = confirmSuspend === 'suspend' ? 'suspended' : 'active';
      const res = await apiFetch<{ customer: CustomerDirectoryDto }>(
        `/api/admin/customers/${selected.user_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify({
            accountStatus: nextStatus,
            reason,
          }),
        }
      );
      setSelected(res.customer);
      setConfirmSuspend(null);
      await loadCustomers();
    } catch (err) {
      setConfirmSuspend(null);
      setError(err instanceof AdminApiError ? err.message : 'Failed updating customer.');
    } finally {
      setMutating(false);
    }
  }

  async function handleSaveCustomerDetails(e: React.FormEvent) {
    e.preventDefault();
    if (!selected) return;
    setMutating(true);
    setError(null);
    try {
      const res = await apiFetch<{ customer: CustomerDirectoryDto }>(
        `/api/admin/customers/${selected.user_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify({
            fullName: editFullName.trim() || undefined,
            location: editLocation.trim() || undefined,
          }),
        }
      );
      setSelected(res.customer);
      await loadCustomers();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed updating customer profile.');
    } finally {
      setMutating(false);
    }
  }

  const columns: TableColumn<CustomerDirectoryDto>[] = [
    {
      key: 'name',
      header: 'Customer',
      render: (r) => (
        <div>
          <p className="font-medium">{r.full_name}</p>
          <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
            {r.email || r.phone || r.user_id}
          </p>
        </div>
      ),
    },
    {
      key: 'segment',
      header: 'Segment',
      render: (r) => <StatusBadge status={r.customer_type} variant="info" />,
    },
    {
      key: 'company',
      header: 'Company / Org',
      render: (r) => r.company_name || '—',
    },
    {
      key: 'bookings',
      header: 'Bookings',
      align: 'right',
      render: (r) => r.booking_count,
    },
    {
      key: 'status',
      header: 'Status',
      render: (r) => <StatusBadge status={r.account_status || r.status} />,
    },
  ];

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-heading text-3xl font-extrabold tracking-tight">Customers</h1>
        <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
          People, businesses, and organizations on SKAVIA.
        </p>
        <div className="flex gap-2 mt-3">
          <button
            type="button"
            onClick={() => setViewMode('customers')}
            className={`rounded-lg px-3 py-1.5 text-xs font-semibold border transition ${
              viewMode === 'customers' ? 'bg-blue-700 text-white border-blue-700' : ''
            }`}
          >
            Customers Directory
          </button>
          <button
            type="button"
            onClick={() => setViewMode('organizations')}
            className={`rounded-lg px-3 py-1.5 text-xs font-semibold border transition ${
              viewMode === 'organizations' ? 'bg-blue-700 text-white border-blue-700' : ''
            }`}
          >
            Organization Governance
          </button>
        </div>
      </div>

      {viewMode === 'organizations' ? (
        <OrganizationsGovernancePanel />
      ) : (
        <>

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          {CUSTOMER_TYPES.map((type) => (
            <button
              key={type}
              type="button"
              onClick={() => setCustomerType(type)}
              className={`rounded-lg px-3 py-1.5 text-xs font-semibold border transition ${
                customerType === type
                  ? 'bg-blue-700 text-white border-blue-700'
                  : 'hover:bg-slate-100 dark:hover:bg-slate-800'
              }`}
              style={
                customerType !== type
                  ? { borderColor: 'var(--border-subtle)', color: 'var(--text-secondary)' }
                  : undefined
              }
            >
              {type}
            </button>
          ))}
        </div>

        <div className="relative w-full sm:w-72">
          <Search className="h-4 w-4 absolute left-3 top-2.5" style={{ color: 'var(--text-muted)' }} />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search name, email, company..."
            className="w-full rounded-lg border pl-9 pr-3 py-2 text-sm outline-none focus:ring-2 focus:ring-blue-500"
            style={{
              backgroundColor: 'var(--bg-surface)',
              borderColor: 'var(--border-subtle)',
            }}
          />
        </div>
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadCustomers()} />}
      {loading ? (
        <LoadingPanel />
      ) : (
        <DataTable
          columns={columns}
          rows={customers}
          rowKey={(r) => r.user_id}
          onRowClick={openCustomer}
        />
      )}

      <SideDrawer
        error={error}
        open={Boolean(selected)}
        title={selected?.full_name || 'Customer'}
        subtitle={selected ? `${selected.customer_type} · ${selected.user_id}` : undefined}
        onClose={() => setSelected(null)}
        footer={
          selected &&
          canSuspend && (
            <button
              type="button"
              onClick={() =>
                setConfirmSuspend(
                  selected.account_status === 'suspended' ? 'activate' : 'suspend'
                )
              }
              className="rounded-lg px-4 py-2 text-xs font-semibold text-white"
              style={{
                backgroundColor:
                  selected.account_status === 'suspended' ? '#16A34A' : '#DC2626',
              }}
            >
              {selected.account_status === 'suspended'
                ? 'Reactivate Customer'
                : 'Suspend Customer'}
            </button>
          )
        }
      >
        {selected && (
          <dl className="space-y-3 text-sm">
            <div>
              <dt className="text-xs uppercase" style={{ color: 'var(--text-muted)' }}>
                Email & Phone
              </dt>
              <dd className="font-medium mt-0.5">
                {selected.email || '—'} &middot; {selected.phone || '—'}
              </dd>
            </div>
            <div>
              <dt className="text-xs uppercase" style={{ color: 'var(--text-muted)' }}>
                Location
              </dt>
              <dd className="font-medium mt-0.5">{selected.location || 'Not set'}</dd>
            </div>
            <div>
              <dt className="text-xs uppercase" style={{ color: 'var(--text-muted)' }}>
                Business / Organization Info
              </dt>
              <dd className="font-medium mt-0.5">
                {selected.company_name || 'Personal Account'}{' '}
                {selected.trade_license ? `(Trade License: ${selected.trade_license})` : ''}
              </dd>
            </div>
            <div>
              <dt className="text-xs uppercase" style={{ color: 'var(--text-muted)' }}>
                Joined SKAVIA
              </dt>
              <dd className="font-medium mt-0.5">{formatDateTime(selected.created_at)}</dd>
            </div>

            {canUpdate && (
              <form
                onSubmit={(e) => void handleSaveCustomerDetails(e)}
                className="pt-3 border-t space-y-2.5"
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                <p className="text-xs font-semibold uppercase" style={{ color: 'var(--text-muted)' }}>
                  Update Customer Details
                </p>
                <input
                  type="text"
                  required
                  minLength={2}
                  value={editFullName}
                  onChange={(e) => setEditFullName(e.target.value)}
                  placeholder="Full Name"
                  className="w-full rounded-lg border px-3 py-1.5 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                />
                <input
                  type="text"
                  value={editLocation}
                  onChange={(e) => setEditLocation(e.target.value)}
                  placeholder="Location / Address"
                  className="w-full rounded-lg border px-3 py-1.5 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                />
                <button
                  type="submit"
                  disabled={mutating}
                  className="rounded-lg px-3.5 py-1.5 text-xs font-semibold text-white"
                  style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                >
                  {mutating ? 'Saving...' : 'Save Customer Details'}
                </button>
              </form>
            )}
          </dl>
        )}
      </SideDrawer>

      <ConfirmModal
        open={Boolean(confirmSuspend)}
        danger={confirmSuspend === 'suspend'}
        requireReason
        loading={mutating}
        title={
          confirmSuspend === 'suspend'
            ? 'Suspend Customer Account'
            : 'Reactivate Customer Account'
        }
        description="This action immediately updates the customer's access status and writes an immutable entry to audit_logs (Step-Up MFA verified)."
        confirmLabel={confirmSuspend === 'suspend' ? 'Suspend Account' : 'Reactivate'}
        onCancel={() => setConfirmSuspend(null)}
        onConfirm={(reason) => void handleAccountStatusChange(reason)}
      />
        </>
      )}
    </div>
  );
}
