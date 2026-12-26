'use client';

import { useCallback, useEffect, useState } from 'react';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { ContactInquiryDto, SupportTicketDto } from '@/lib/types';
import { useAdminSession } from '@/components/shell/SessionProvider';

/** What SupportDeskScreen knows and does; the screen itself only lays it out. */
export function useSupportDesk() {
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

  return {
    session,
    tickets,
    inquiries,
    statusFilter,
    setStatusFilter,
    roleFilter,
    setRoleFilter,
    archivedTicketsOnly,
    setArchivedTicketsOnly,
    search,
    setSearch,
    replyTextById,
    setReplyTextById,
    internalModeById,
    setInternalModeById,
    loading,
    busyId,
    error,
    canManage,
    loadData,
    archiveTicket,
    mutateTicket,
    updateInquiryStatus,
  };
}
