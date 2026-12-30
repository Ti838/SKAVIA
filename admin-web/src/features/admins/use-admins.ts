'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  ADMIN_WORKSPACE_KEYS,
  type AdminRoleName,
  type AdminWorkspaceKey,
  type InvitableAdminRole,
  type PermissionKey,
} from '@/lib/contracts';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { AdminAccountDto, AdminInvitationDto, BranchSummary } from '@/lib/types';
import { buildAdminUpdate, workspaceUpdate } from './admin-update';
import { useAdminSession } from '@/components/shell/SessionProvider';

/** What AdminsScreen knows and does; the screen itself only lays it out. */
export function useAdmins() {
  const { session } = useAdminSession();

  const isPrimarySuperAdmin = Boolean(session?.isPrimarySuperAdmin);

  const canInviteBranchManagers = session?.primaryRole === 'Company Admin';

  const invitableRoles: readonly InvitableAdminRole[] = isPrimarySuperAdmin
    ? ['Company Admin']
    : canInviteBranchManagers ? ['Branch Manager'] : [];

  const allowedInviteWorkspaces: readonly AdminWorkspaceKey[] = isPrimarySuperAdmin
    ? ADMIN_WORKSPACE_KEYS
    : ['dashboard', 'branches', 'hr', 'finance', 'payments', 'support', 'verifications', 'services', 'projects', 'reports'];

  const [tab, setTab] = useState<'directory' | 'invitations'>('directory');

  const [archivedInvitationsOnly, setArchivedInvitationsOnly] = useState(false);

  const [admins, setAdmins] = useState<AdminAccountDto[]>([]);

  const [invitations, setInvitations] = useState<AdminInvitationDto[]>([]);

  const [branches, setBranches] = useState<BranchSummary[]>([]);

  const [selected, setSelected] = useState<AdminAccountDto | null>(null);

  const [showInviteForm, setShowInviteForm] = useState(false);

  const [inviteOutcomeBanner, setInviteOutcomeBanner] = useState<{
    message: string;
    manualUrl?: string;
  } | null>(null);

  // Edit drawer state
  const [editRole, setEditRole] = useState<AdminRoleName>('Branch Manager');

  const [ovPermission, setOvPermission] = useState<PermissionKey | ''>('');

  const [ovExpiresDays, setOvExpiresDays] = useState('');

  const [ovEffect, setOvEffect] = useState<'ALLOW' | 'DENY'>('DENY');

  const [ovReason, setOvReason] = useState('');

  const [workspaceKeys, setWorkspaceKeys] = useState<AdminWorkspaceKey[]>([]);

  const [defaultWorkspace, setDefaultWorkspace] = useState('');

  const [loading, setLoading] = useState(true);

  const [submitting, setSubmitting] = useState(false);

  const [error, setError] = useState<string | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [aRes, bRes, iRes] = await Promise.all([
        apiFetch<{ admins: AdminAccountDto[] }>('/api/admin/admins'),
        apiFetch<{ branches: BranchSummary[] }>('/api/admin/branches'),
        apiFetch<{ invitations: AdminInvitationDto[] }>(
          `/api/admin/invitations${archivedInvitationsOnly ? '?archived=true' : ''}`
        ),
      ]);
      setAdmins(aRes.admins);
      setBranches(bRes.branches);
      setInvitations(iRes.invitations);
    } catch (err) {
      setError(
        err instanceof AdminApiError
          ? err.message
          : 'Failed loading Super Admin governance console.'
      );
    } finally {
      setLoading(false);
    }
  }, [archivedInvitationsOnly]);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  async function handleInvitationCreated(outcome: {
    message: string;
    manualUrl?: string;
  }) {
    setError(null);
    setShowInviteForm(false);
    setTab('invitations');
    setInviteOutcomeBanner(outcome);
    await loadData();
  }

  async function handleInvitationAction(
    invitationId: string,
    action: 'resend' | 'revoke' | 'approve' | 'archive' | 'restore'
  ) {
    setSubmitting(true);
    setError(null);
    setInviteOutcomeBanner(null);
    try {
      const res = await apiFetch<{
        invitation: AdminInvitationDto;
        emailDelivery?: { status: string; provider: string };
        manualActivationUrl?: string;
      }>(`/api/admin/invitations/${invitationId}`, {
        method: 'POST',
        body: JSON.stringify({ action }),
      });

      if (action === 'resend') {
        setInviteOutcomeBanner({
          message:
            res.emailDelivery?.status === 'Sent'
              ? 'Fresh single-use invitation link dispatched via email.'
              : `Token rotated cleanly (Email status: ${res.emailDelivery?.status || 'NotConfigured'}). Share the new one-time link:`,
          manualUrl: res.manualActivationUrl,
        });
      }
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : `Invitation ${action} failed.`);
    } finally {
      setSubmitting(false);
    }
  }

  async function handleSaveOverride(e: React.FormEvent) {
    e.preventDefault();
    if (!selected) return;
    const patch = buildAdminUpdate({
      currentRole: selected.roles[0],
      role: editRole,
      permissionKey: ovPermission,
      effect: ovEffect,
      reason: ovReason,
      expiresDays: ovExpiresDays,
    });
    if (!patch) {
      setError('Choose a different role or a permission to change.');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      const res = await apiFetch<{ admin: AdminAccountDto }>(
        `/api/admin/admins/${selected.user_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify(patch),
        }
      );
      setSelected(res.admin);
      setOvPermission('');
      setOvReason('');
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Permission update failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleToggleSuspend(admin: AdminAccountDto) {
    setSubmitting(true);
    setError(null);
    try {
      const suspending = admin.account_status !== 'suspended';
      const res = await apiFetch<{ admin: AdminAccountDto }>(
        `/api/admin/admins/${admin.user_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify(
            suspending
              ? { suspendReason: 'Administrative access suspended by Primary Super Admin' }
              : { reactivate: true }
          ),
        }
      );
      setSelected(res.admin);
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Status update failed.');
    } finally {
      setSubmitting(false);
    }
  }

  async function handleSaveWorkspaces(e: React.FormEvent) {
    e.preventDefault();
    if (!selected) return;
    setSubmitting(true);
    setError(null);
    try {
      const res = await apiFetch<{ admin: AdminAccountDto }>(
        `/api/admin/admins/${selected.user_id}`,
        {
          method: 'PATCH',
          body: JSON.stringify(workspaceUpdate(editRole, workspaceKeys, defaultWorkspace)),        }
      );
      setSelected(res.admin);
      await loadData();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : 'Workspace assignment update failed.');
    } finally {
      setSubmitting(false);
    }
  }

  return {
    session,
    isPrimarySuperAdmin,
    invitableRoles,
    allowedInviteWorkspaces,
    tab,
    setTab,
    archivedInvitationsOnly,
    setArchivedInvitationsOnly,
    admins,
    invitations,
    branches,
    selected,
    setSelected,
    showInviteForm,
    setShowInviteForm,
    inviteOutcomeBanner,
    editRole,
    setEditRole,
    ovPermission,
    setOvPermission,
    ovEffect,
    setOvEffect,
    ovReason,
    setOvReason,
    ovExpiresDays,
    setOvExpiresDays,
    workspaceKeys,
    setWorkspaceKeys,
    defaultWorkspace,
    setDefaultWorkspace,
    loading,
    submitting,
    error,
    setError,
    loadData,
    handleInvitationCreated,
    handleInvitationAction,
    handleSaveOverride,
    handleToggleSuspend,
    handleSaveWorkspaces,
  };
}
