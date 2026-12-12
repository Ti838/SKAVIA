'use client';

import { useCallback, useEffect, useState } from 'react';
import { Headphones, MessageSquare, RefreshCw, ShieldAlert } from 'lucide-react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { formatDateTime } from '@/lib/formatters';
import type { ContactInquiryDto, SupportTicketDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';

const STATUS_OPTIONS = ['OPEN', 'ASSIGNED', 'IN_PROGRESS', 'WAITING_FOR_USER', 'RESOLVED', 'CLOSED'] as const;

export default function SupportDeskScreen() {
  const { session, selectedBranchId } = useAdminSession();
  const [tickets, setTickets] = useState<SupportTicketDto[]>([]);
  const [inquiries, setInquiries] = useState<ContactInquiryDto[]>([]);
  const [statusFilter, setStatusFilter] = useState<string>('');
  const [roleFilter, setRoleFilter] = useState<string>('');
  const [archivedTicketsOnly, setArchivedTicketsOnly] = useState(false);
  const [search, setSearch] = useState<string>('');
  const [replyTextById, setReplyTextById] = useState<Record<string, string>>({});
  const [internalModeById, setInternalModeById] = useState<Record<string, boolean>>({});
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const canManage = session.effectivePermissions.includes('complaint.manage');

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const qs = new URLSearchParams();
      if (selectedBranchId) qs.set('branchId', selectedBranchId);
      if (statusFilter) qs.set('status', statusFilter);
      if (roleFilter) qs.set('requesterRole', roleFilter);
      if (search.trim()) qs.set('search', search.trim());
      if (archivedTicketsOnly) qs.set('archived', 'true');

      const [tRes, iRes] = await Promise.all([
        apiFetch<{ tickets: SupportTicketDto[] }>(`/api/admin/support/tickets?${qs.toString()}`),
        apiFetch<{ inquiries: ContactInquiryDto[] }>('/api/admin/support/inquiries'),
      ]);
      setTickets(tRes.tickets ?? []);
      setInquiries(iRes.inquiries ?? []);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Unable to load support desk.');
    } finally {
      setLoading(false);
    }

  }, [selectedBranchId, statusFilter, roleFilter, search, archivedTicketsOnly]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  async function archiveTicket(ticketId: string, action: 'archive' | 'restore') {
    setBusyId(ticketId);
    setError(null);
    try {
      await apiFetch(`/api/admin/support/tickets/${ticketId}/archive`, {
        method: 'POST',
        body: JSON.stringify({ action }),
      });
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Unable to update ticket archive.');
    } finally {
      setBusyId(null);
    }
  }

  async function mutateTicket(
    ticketId: string,
    payload: Record<string, unknown>
  ) {
    setBusyId(ticketId);
    setError(null);
    try {
      await apiFetch(`/api/admin/support/tickets/${ticketId}`, {
        method: 'PATCH',
        body: JSON.stringify(payload),
      });
      setReplyTextById((prev) => ({ ...prev, [ticketId]: '' }));
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Unable to update ticket.');
    } finally {
      setBusyId(null);
    }
  }

  async function updateInquiryStatus(inquiryId: string, status: string) {
    setBusyId(inquiryId);
    setError(null);
    try {
      await apiFetch('/api/admin/support/inquiries', {
        method: 'PATCH',
        body: JSON.stringify({ inquiryId, status }),
      });
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Unable to update inquiry status.');
    } finally {
      setBusyId(null);
    }
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <Headphones className="h-5 w-5 text-blue-600 dark:text-blue-400" />
          <div>
            <h1 className="text-xl font-bold tracking-tight">SKAVIA Support &amp; Helpline Desk</h1>
            <p className="text-xs text-neutral-500 dark:text-neutral-400">
              Manage Customer &amp; Worker 6-stage helpline tickets, internal investigation notes, SLAs, and website contact inquiries.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={() => void loadData()}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border border-[var(--border-subtle)] dark:border-[var(--border-subtle)]"
        >
          <RefreshCw className="h-3.5 w-3.5" />
          Refresh
        </button>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
        <input
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Search ticket #, subject, user..."
          className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2 text-xs"
        />
        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2 text-xs"
        >
          <option value="">All Statuses</option>
          {STATUS_OPTIONS.map((st) => (
            <option key={st} value={st}>
              {st}
            </option>
          ))}
        </select>
        <select
          value={roleFilter}
          onChange={(e) => setRoleFilter(e.target.value)}
          className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2 text-xs"
        >
          <option value="">All Requesters</option>
          <option value="customer">Customer</option>
          <option value="worker">Worker</option>
          <option value="business">Business</option>
          <option value="team_leader">Team Leader</option>
          <option value="staff">Internal Staff</option>
        </select>
        <div className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2 text-xs flex items-center justify-between">
          <span>{archivedTicketsOnly ? 'Archived' : 'Open / Escalated'}</span>
          <div className="flex items-center gap-2">
            <strong className="font-mono-code">
              {tickets.filter((t) => t.status !== 'CLOSED' && t.status !== 'RESOLVED').length}
            </strong>
            <button
              type="button"
              disabled={loading || Boolean(busyId)}
              onClick={() => setArchivedTicketsOnly((value) => !value)}
              className="rounded-lg border px-2.5 py-1 font-semibold"
            >
              {archivedTicketsOnly ? 'Active' : 'Archived'}
            </button>
          </div>
        </div>
      </div>

      {archivedTicketsOnly && (
        <p className="rounded-lg border px-3 py-2 text-xs text-neutral-600 dark:text-neutral-300">
          Archived conversations remain available here with their full message history. Restore a ticket to return it to the active desk.
        </p>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadData()} />}

      {loading ? (
        <LoadingPanel label="Loading support tickets and helpline inquiries..." />
      ) : (
        <div className="space-y-6">
          <section className="space-y-3">
            <h2 className="text-base font-semibold">Support Tickets ({tickets.length})</h2>
            {tickets.length === 0 ? (
              <EmptyPanel
                title="No Matching Support Tickets"
                description="Tickets filed by customers, workers, businesses, and staff will appear here."
              />
            ) : (
              <div className="space-y-3">
                {tickets.map((t) => (
                  <div
                    key={t.ticket_id}
                    className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 space-y-3"
                  >
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <div>
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="font-mono-code text-xs font-bold px-2 py-0.5 rounded bg-blue-500/10 text-blue-600 dark:text-blue-400">
                            {t.ticket_number}
                          </span>
                          <span className="text-xs font-semibold uppercase px-2 py-0.5 rounded bg-neutral-100 dark:bg-[var(--bg-surface-subtle)]">
                            {t.requester_role}
                          </span>
                          <span className="text-xs font-semibold">{t.subject}</span>
                        </div>
                        <p className="text-xs text-neutral-500 dark:text-neutral-400 mt-1">
                          {t.requester_name} ({t.requester_email || t.requester_id}) &middot; Category: {t.category} &middot; Priority: {t.priority} &middot; Created {formatDateTime(t.created_at)}
                        </p>
                      </div>
                      <div className="flex items-center gap-2">
                        {t.escalated_to_admin && (
                          <span className="inline-flex items-center gap-1 text-[11px] font-semibold px-2 py-0.5 rounded bg-red-500/15 text-red-600 dark:text-red-400">
                            <ShieldAlert className="h-3 w-3" />
                            Escalated
                          </span>
                        )}
                        <StatusBadge status={t.status} />
                      </div>
                    </div>

                    <p className="text-xs text-neutral-700 dark:text-neutral-300">{t.description}</p>

                    {t.messages.length > 0 && (
                      <div className="space-y-1.5 border-t border-[var(--border-subtle)] dark:border-[var(--border-subtle)] pt-2">
                        {t.messages.map((m) => (
                          <div
                            key={m.message_id}
                            className={`rounded-xl px-3 py-2 text-xs ${
                              m.is_internal_note
                                ? 'bg-amber-500/10 border border-amber-500/30'
                                : 'bg-[var(--bg-surface-subtle)] dark:bg-[var(--bg-surface-subtle)]'
                            }`}
                          >
                            <span className="font-semibold uppercase text-[10px]">
                              {m.sender_role} {m.is_internal_note ? '(Internal Note)' : ''}
                            </span>
                            <span className="ml-2 text-[10px] opacity-60">{formatDateTime(m.created_at)}</span>
                            <p className="mt-0.5">{m.body}</p>
                          </div>
                        ))}
                      </div>
                    )}

                    {canManage && (
                      <div className="flex flex-wrap items-center gap-2 border-t border-[var(--border-subtle)] dark:border-[var(--border-subtle)] pt-3">
                        {archivedTicketsOnly ? (
                          <button
                            type="button"
                            disabled={busyId === t.ticket_id}
                            onClick={() => void archiveTicket(t.ticket_id, 'restore')}
                            className="rounded-xl border border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
                          >
                            Restore Ticket
                          </button>
                        ) : (
                          <>
                        <input
                          value={replyTextById[t.ticket_id] ?? ''}
                          onChange={(e) =>
                            setReplyTextById((prev) => ({ ...prev, [t.ticket_id]: e.target.value }))
                          }
                          placeholder={
                            internalModeById[t.ticket_id]
                              ? 'Add private internal investigation note...'
                              : 'Send official support reply to user...'
                          }
                          className="flex-1 min-w-[220px] rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-1.5 text-xs"
                        />
                        <label className="inline-flex items-center gap-1 text-[11px]">
                          <input
                            type="checkbox"
                            checked={Boolean(internalModeById[t.ticket_id])}
                            onChange={(e) =>
                              setInternalModeById((prev) => ({
                                ...prev,
                                [t.ticket_id]: e.target.checked,
                              }))
                            }
                          />
                          Internal Note
                        </label>
                        <button
                          type="button"
                          disabled={busyId === t.ticket_id || !(replyTextById[t.ticket_id] ?? '').trim()}
                          onClick={() =>
                            void mutateTicket(t.ticket_id, {
                              replyBody: replyTextById[t.ticket_id],
                              isInternalNote: Boolean(internalModeById[t.ticket_id]),
                            })
                          }
                          className="inline-flex items-center gap-1 rounded-xl bg-blue-600 text-white px-3 py-1.5 text-xs font-semibold disabled:opacity-50"
                        >
                          <MessageSquare className="h-3.5 w-3.5" />
                          Send
                        </button>
                        <select
                          value={t.status}
                          disabled={busyId === t.ticket_id}
                          onChange={(e) => void mutateTicket(t.ticket_id, { status: e.target.value })}
                          className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-1.5 text-xs"
                        >
                          {STATUS_OPTIONS.map((st) => (
                            <option key={st} value={st}>
                              {st}
                            </option>
                          ))}
                        </select>
                        {!t.assigned_to && (
                          <button
                            type="button"
                            disabled={busyId === t.ticket_id}
                            onClick={() =>
                              void mutateTicket(t.ticket_id, {
                                assignedTo: session.userId,
                                status: 'ASSIGNED',
                              })
                            }
                            className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold"
                          >
                            Assign to Me
                          </button>
                        )}
                        {!t.escalated_to_admin && (
                          <button
                            type="button"
                            disabled={busyId === t.ticket_id}
                            onClick={() =>
                              void mutateTicket(t.ticket_id, {
                                escalate: true,
                                priority: 'Urgent',
                              })
                            }
                            className="rounded-xl border border-red-500/40 text-red-600 dark:text-red-400 px-2.5 py-1.5 text-xs font-semibold"
                          >
                            Escalate
                          </button>
                        )}
                        {(t.status === 'RESOLVED' || t.status === 'CLOSED') && (
                          <button
                            type="button"
                            disabled={busyId === t.ticket_id}
                            onClick={() => void archiveTicket(t.ticket_id, 'archive')}
                            className="rounded-xl border border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
                          >
                            Archive Ticket
                          </button>
                        )}
                          </>
                        )}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>

          <section className="space-y-3">
            <h2 className="text-base font-semibold">Public Contact Inquiries ({inquiries.length})</h2>
            {inquiries.length === 0 ? (
              <EmptyPanel
                title="No Contact Form Inquiries"
                description="Submissions from the public /contact desk will appear here."
              />
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                {inquiries.map((inq) => (
                  <div
                    key={inq.inquiry_id}
                    className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 space-y-2 text-xs"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-semibold">
                        {inq.name} ({inq.branch_code})
                      </span>
                      <StatusBadge status={inq.status || 'New'} />
                    </div>
                    <p className="text-neutral-500 dark:text-neutral-400">
                      Contact: {inq.contact} &middot; Type: {inq.inquiry_type} &middot; {formatDateTime(inq.created_at)}
                    </p>
                    <p>{inq.message}</p>
                    {canManage && (
                      <div className="flex gap-2 pt-1">
                        {(['InReview', 'Responded', 'Closed'] as const).map((nextSt) => (
                          <button
                            key={nextSt}
                            type="button"
                            disabled={busyId === inq.inquiry_id}
                            onClick={() => void updateInquiryStatus(inq.inquiry_id, nextSt)}
                            className="px-2.5 py-1 rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] text-[11px] font-semibold"
                          >
                            Mark {nextSt}
                          </button>
                        ))}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>
        </div>
      )}
    </div>
  );
}
