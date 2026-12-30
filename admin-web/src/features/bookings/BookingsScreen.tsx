'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatBdt, formatDateTime, isoToLocalInput, localInputToIso } from '@/lib/formatters';
import { isClosedBooking } from '@/lib/booking-status';
import { useRecordFromUrl } from '@/components/ui/use-record-from-url';
import type { BookingListDto, WorkerDirectoryDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { SideDrawer } from '@/components/ui/SideDrawer';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

export default function BookingsScreen() {
  const { session, selectedBranchId } = useAdminSession();
  const [bookings, setBookings] = useState<BookingListDto[]>([]);
  const [workers, setWorkers] = useState<WorkerDirectoryDto[]>([]);
  const [statusFilter, setStatusFilter] = useState('');
  const [searchQuery, setSearchQuery] = useState('');
  const [selected, setSelected] = useState<BookingListDto | null>(null);
  const [actionType, setActionType] = useState<'assign_worker' | 'reschedule' | 'cancel'>('assign_worker');
  const [workerProfileId, setWorkerProfileId] = useState('');
  const [scheduledAtInput, setScheduledAtInput] = useState('');
  const [reason, setReason] = useState('');
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [workersDenied, setWorkersDenied] = useState(false);

  const canManage = session.effectivePermissions.includes('booking.manage');

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = new URLSearchParams();
      if (selectedBranchId) qs.set('branchId', selectedBranchId);
      if (statusFilter) qs.set('status', statusFilter);
      const [bRes, wRes] = await Promise.all([
        apiFetch<{ bookings: BookingListDto[] }>(`/api/admin/bookings?${qs.toString()}`),
        apiFetch<{ workers: WorkerDirectoryDto[] }>(
          selectedBranchId
            ? `/api/admin/workers?branchId=${encodeURIComponent(selectedBranchId)}`
            : '/api/admin/workers'
        ).catch((err) => {
          if (!(err instanceof AdminApiError) || err.status !== 403) throw err;
          setWorkersDenied(true);
          return { workers: [] as WorkerDirectoryDto[] };
        }),
      ]);
      setBookings(bRes.bookings);
      setWorkers(wRes.workers);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Failed loading bookings.');
    } finally {
      setLoading(false);
    }
  }, [selectedBranchId, statusFilter]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  async function handleBookingMutation(e: React.FormEvent) {
    e.preventDefault();
    if (!selected) return;
    setSubmitting(true);
    setError(null);
    try {
      const res = await apiFetch<{ booking: BookingListDto }>(
        `/api/admin/bookings/${selected.service_request_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify({
            action: actionType,
            workerProfileId: actionType === 'assign_worker' ? workerProfileId : undefined,
            scheduledAt:
              actionType === 'reschedule' ? localInputToIso(scheduledAtInput) : undefined,
            reason: reason.trim(),
          }),
        }
      );
      setSelected(res.booking);
      setReason('');
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Booking update failed.');
    } finally {
      setSubmitting(false);
    }
  }

  function openBooking(booking: BookingListDto) {
    setError(null);
    setSelected(booking);
    setWorkerProfileId(booking.worker_profile_id);
    setScheduledAtInput(isoToLocalInput(booking.scheduled_at));
  }

  useRecordFromUrl(async (id) => {
    try {
      const res = await apiFetch<{ bookings: BookingListDto[] }>(`/api/admin/bookings?id=${encodeURIComponent(id)}`);
      const found = res.bookings.find((b) => b.service_request_id === id);
      if (found) openBooking(found);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Could not open that booking.');
    }
  });

  const columns: TableColumn<BookingListDto>[] = [
    {
      key: 'id',
      header: 'Booking',
      render: (r) => (
        <div>
          <p className="font-medium">{r.client_name}</p>
          <p className="text-xs font-mono-code" style={{ color: 'var(--text-muted)' }}>
            {r.service_request_id.slice(0, 8)}... &middot; {r.branch_name || 'No Branch'}
          </p>
        </div>
      ),
    },
    { key: 'worker', header: 'Assigned Specialist', render: (r) => r.worker_name },
    {
      key: 'schedule',
      header: 'Scheduled',
      render: (r) => formatDateTime(r.scheduled_at),
    },
    {
      key: 'price',
      header: 'Agreed Price',
      align: 'right',
      render: (r) => formatBdt(r.agreed_price),
    },
    {
      key: 'negotiation',
      header: 'Negotiation',
      render: (r) => <StatusBadge status={r.negotiation_status || 'None'} />,
    },
    {
      key: 'status',
      header: 'Status',
      render: (r) => <StatusBadge status={r.status} />,
    },
  ];

  const filteredBookings = bookings.filter((b) => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;
    return (
      b.service_request_id.toLowerCase().includes(q) ||
      b.client_name.toLowerCase().includes(q) ||
      b.worker_name.toLowerCase().includes(q) ||
      (b.branch_name || '').toLowerCase().includes(q) ||
      (b.negotiation_status || '').toLowerCase().includes(q)
    );
  });

  const negotiatingCount = bookings.filter((b) =>
    ['PendingWorkerQuote', 'AwaitingCustomerAcceptance', 'CounteredByCustomer'].includes(
      b.negotiation_status || ''
    )
  ).length;
  const awaitingPaymentCount = bookings.filter((b) => b.status === 'AwaitingPayment').length;
  const completedCount = bookings.filter((b) => b.status === 'Completed').length;

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight">Bookings</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            Track scheduled service requests, reassign specialists, or intervene on stalled orders.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <input
            type="search"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search client, specialist, branch..."
            aria-label="Search bookings"
            className="w-64 rounded-lg border px-3 py-2 text-sm outline-none"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          />
          <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-lg border px-3 py-2 text-sm outline-none"
          style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
        >
          <option value="">All Statuses</option>
          <option value="Requested">Requested</option>
          <option value="AwaitingPayment">Awaiting Payment</option>
          <option value="Accepted">Accepted</option>
          <option value="In Progress">In Progress</option>
          <option value="Completed">Completed</option>
          <option value="Canceled">Canceled (Admin)</option>
          <option value="Cancelled">Cancelled (App)</option>
          <option value="Rejected">Rejected</option>
        </select>
        </div>
      </div>

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <div className="rounded-2xl border p-3.5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <p className="text-[11px] " style={{ color: 'var(--text-muted)' }}>Total Bookings</p>
          <p className="text-xl font-bold mt-1">{bookings.length}</p>
        </div>
        <div className="rounded-2xl border p-3.5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <p className="text-[11px] " style={{ color: 'var(--text-muted)' }}>In Negotiation</p>
          <p className="text-xl font-bold mt-1">{negotiatingCount}</p>
        </div>
        <div className="rounded-2xl border p-3.5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <p className="text-[11px] " style={{ color: 'var(--text-muted)' }}>Awaiting Payment</p>
          <p className="text-xl font-bold mt-1">{awaitingPaymentCount}</p>
        </div>
        <div className="rounded-2xl border p-3.5" style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}>
          <p className="text-[11px] " style={{ color: 'var(--text-muted)' }}>Completed</p>
          <p className="text-xl font-bold mt-1">{completedCount}</p>
        </div>
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadData()} />}
      {loading ? (
        <LoadingPanel />
      ) : (
        <DataTable
          columns={columns}
          rows={filteredBookings}
          exportName="skavia-bookings"
          rowKey={(r) => r.service_request_id}
          onRowClick={openBooking}
        />
      )}

      <SideDrawer
        error={error}
        open={Boolean(selected)}
        title={`Booking · ${selected?.client_name || ''}`}
        subtitle={selected ? `${selected.branch_name || 'SKAVIA'} · ${selected.status}` : undefined}
        onClose={() => setSelected(null)}
      >
        {selected && (
          <div className="space-y-5 text-sm">
            <dl className="space-y-2">
              <div>
                <dt className="text-xs uppercase" style={{ color: 'var(--text-muted)' }}>
                  Service Notes
                </dt>
                <dd className="mt-0.5">{selected.service_notes || 'No client notes.'}</dd>
              </div>
              {selected.cancellation_reason && (
                <div>
                  <dt className="text-xs uppercase text-red-700">Cancellation Reason</dt>
                  <dd className="mt-0.5 text-red-700">{selected.cancellation_reason}</dd>
                </div>
              )}
            </dl>

            <div
              className="rounded-2xl border p-4 space-y-2.5"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              <div className="flex items-center justify-between gap-2">
                <p className="text-xs font-semibold uppercase" style={{ color: 'var(--text-muted)' }}>
                  Price Agreement &amp; Quote History
                </p>
                {selected.negotiation_status && (
                  <StatusBadge status={selected.negotiation_status} />
                )}
              </div>
              <div className="grid grid-cols-2 gap-2 text-xs">
                <div>
                  <span style={{ color: 'var(--text-muted)' }}>Estimated: </span>
                  <span className="font-medium">
                    {selected.estimated_price != null ? formatBdt(selected.estimated_price) : 'N/A'}
                  </span>
                </div>
                <div>
                  <span style={{ color: 'var(--text-muted)' }}>Agreed: </span>
                  <span className="font-semibold">
                    {selected.agreed_price > 0 ? formatBdt(selected.agreed_price) : 'Pending'}
                  </span>
                </div>
              </div>
              {selected.agreed_price_accepted_at && (
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                  Accepted at {formatDateTime(selected.agreed_price_accepted_at)}
                </p>
              )}
              {selected.quotes && selected.quotes.length > 0 ? (
                <ul className="space-y-2 pt-1">
                  {selected.quotes.map((q) => (
                    <li
                      key={q.quote_id}
                      className="rounded-lg border p-2.5 text-xs space-y-1"
                      style={{ borderColor: 'var(--border-subtle)', backgroundColor: 'var(--bg-canvas)' }}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-semibold">
                          {q.proposer_role} · {formatBdt(q.amount_bdt)}
                        </span>
                        <StatusBadge status={q.status} />
                      </div>
                      {q.breakdown && <p>{q.breakdown}</p>}
                      {q.terms && (
                        <p style={{ color: 'var(--text-muted)' }}>Terms: {q.terms}</p>
                      )}
                      <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
                        {formatDateTime(q.created_at)}
                      </p>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                  No structured quote history recorded yet.
                </p>
              )}
            </div>

            <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
              A booking is completed only when the specialist enters the customer&apos;s completion code in the app.
              Admins cannot mark it completed.
            </p>

            {canManage && isClosedBooking(selected.status) && (
              <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                This booking is closed, so it cannot be reassigned, rescheduled or cancelled.
              </p>
            )}

            {canManage && !isClosedBooking(selected.status) && (
              <form
                onSubmit={handleBookingMutation}
                className="rounded-2xl border p-4 space-y-3"
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                <p className="text-xs font-semibold uppercase" style={{ color: 'var(--text-muted)' }}>
                  Operational Action
                </p>
                  <select
                  value={actionType}
                  onChange={(e) =>
                    setActionType(
                      e.target.value as 'assign_worker' | 'reschedule' | 'cancel'
                    )
                  }
                  className="w-full rounded-lg border px-3 py-2 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                >
                  <option value="assign_worker">Reassign Specialist</option>
                  <option value="reschedule">Reschedule Date &amp; Time</option>
                  <option value="cancel">Cancel Booking</option>
                </select>

                {actionType === 'assign_worker' && workersDenied && (
                  <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                    Choosing a specialist needs the Verifications workspace. Ask the Super Admin for it.
                  </p>
                )}

                {actionType === 'assign_worker' && (
                    <select
                    value={workerProfileId}
                    onChange={(e) => setWorkerProfileId(e.target.value)}
                    className="w-full rounded-lg border px-3 py-2 text-sm"
                    style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                  >
                    {workers.map((w) => (
                      <option key={w.worker_profile_id} value={w.worker_profile_id}>
                        {w.full_name} ({w.title})
                      </option>
                    ))}
                  </select>
                )}

                {actionType === 'reschedule' && (
                  <input
                    type="datetime-local"
                    required
                    value={scheduledAtInput}
                    onChange={(e) => setScheduledAtInput(e.target.value)}
                    className="w-full rounded-lg border px-3 py-2 text-sm"
                    style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                  />
                )}

                <textarea
                  rows={2}
                  required
                  minLength={5}
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                  placeholder="Document reason for reassignment/cancellation..."
                  className="w-full rounded-lg border p-2.5 text-sm"
                  style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
                />

                <button
                  type="submit"
                  disabled={submitting}
                  className="rounded-lg px-4 py-2 text-xs font-semibold text-white"
                  style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
                >
                  {submitting ? 'Applying...' : 'Apply Booking Action'}
                </button>
              </form>
            )}
          </div>
        )}
      </SideDrawer>
    </div>
  );
}

