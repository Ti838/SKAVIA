'use client';

import dynamic from 'next/dynamic';
import {
  CheckCircle2,
  Copy,
  Fingerprint,
  MailPlus,
  RefreshCw,
  XCircle,
} from 'lucide-react';
import { ADMIN_WORKSPACE_KEYS, type AdminWorkspaceKey } from '@/lib/contracts';
import { formatDateTime } from '@/lib/formatters';
import type { AdminAccountDto, AdminInvitationDto } from '@/lib/types';
import { DataTable, type TableColumn } from '@/components/ui/DataTable';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { AdminDetailDrawer } from './AdminDetailDrawer';
import { useAdmins } from './use-admins';

const AdminInvitePanel = dynamic(
  () => import('./AdminInvitePanel').then((m) => m.AdminInvitePanel),
  { ssr: false }
);

export default function AdminsScreen() {
  const {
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
  } = useAdmins();

  const adminColumns: TableColumn<AdminAccountDto>[] = [
    {
      key: 'name',
      header: 'Administrator',
      render: (r) => (
        <div>
          <div className="flex items-center gap-1.5">
            <p className="font-medium">{r.full_name}</p>
            {r.isPrimarySuperAdmin && (
              <span className="rounded bg-indigo-100 dark:bg-indigo-950/70 px-1.5 py-0.5 text-[11px] font-bold text-indigo-800 dark:text-indigo-200">
                PRIMARY ROOT
              </span>
            )}
          </div>
          <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
            {r.email} &middot; v{r.permissionVersion}
          </p>
        </div>
      ),
    },
    {
      key: 'roles',
      header: 'Role',
      render: (r) => (
        <div className="flex flex-wrap gap-1">
          {r.roles.map((role) => (
            <StatusBadge key={role} status={role} variant="info" />
          ))}
        </div>
      ),
    },
    {
      key: 'branches',
      header: 'Branch Scope',
      render: (r) =>
        r.assignedBranches.length > 0 && r.roles.includes('Branch Manager')
          ? r.assignedBranches.map((b) => b.code).join(', ')
          : r.roles.includes('Branch Manager')
            ? 'Unassigned'
            : 'All branches',
    },
    {
      key: 'passkey',
      header: 'Passkey / MFA',
      render: (r) => (
        <span className="inline-flex items-center gap-1 text-xs">
          <Fingerprint className={`h-3.5 w-3.5 ${r.passkeyEnrolled ? 'text-emerald-600' : 'text-slate-400'}`} />
          {r.passkeyEnrolled ? 'Enrolled' : r.mfaEnforced ? 'MFA Enforced' : 'Standard'}
        </span>
      ),
    },
    {
      key: 'lastLogin',
      header: 'Last Login',
      render: (r) => (
        <div className="text-xs">
          <p>{formatDateTime(r.lastLoginAt)}</p>
          {r.lastLoginIp && <p style={{ color: 'var(--text-muted)' }}>{r.lastLoginIp}</p>}
        </div>
      ),
    },
    {
      key: 'status',
      header: 'Status',
      render: (r) => <StatusBadge status={r.account_status || r.status} />,
    },
  ];

  const inviteColumns: TableColumn<AdminInvitationDto>[] = [
    {
      key: 'recipient',
      header: 'Invited Admin',
      render: (r) => (
        <div>
          <p className="font-medium">{r.full_name}</p>
          <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
            {r.email}
          </p>
        </div>
      ),
    },
    {
      key: 'role',
      header: 'Role & Scope',
      render: (r) => (
        <div className="space-y-1">
          <StatusBadge status={r.role_name} variant="info" />
          <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
            {r.assigned_branch_names.length > 0
              ? r.assigned_branch_names.join(', ')
              : 'All Branches'}
          </p>
          <p className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
            Workspaces: {r.assigned_workspace_keys.join(', ')}
          </p>
        </div>
      ),
    },
    {
      key: 'delivery',
      header: 'Email Delivery',
      render: (r) => (
        <div>
          <StatusBadge status={r.delivery_status} />
          {r.delivery_error && (
            <p className="text-[11px] mt-0.5 max-w-[180px] truncate" title={r.delivery_error}>
              {r.delivery_error}
            </p>
          )}
        </div>
      ),
    },
    {
      key: 'status',
      header: 'Lifecycle State',
      render: (r) => <StatusBadge status={r.status} />,
    },
    {
      key: 'expires',
      header: 'Expires',
      render: (r) => <span className="text-xs">{formatDateTime(r.expires_at)}</span>,
    },
    {
      key: 'actions',
      header: 'Actions',
      sortable: false,
      align: 'right',
      render: (r) => (
        <div className="flex justify-end gap-1.5">
          {!archivedInvitationsOnly && isPrimarySuperAdmin && r.status === 'PendingApproval' && (
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleInvitationAction(r.invitation_id, 'approve')}
              className="inline-flex items-center gap-1 rounded-md bg-emerald-600 px-2.5 py-1 text-[11px] font-semibold text-white"
            >
              <CheckCircle2 className="h-3 w-3" />
              Approve
            </button>
          )}
          {!archivedInvitationsOnly && !['Active', 'Revoked', 'PendingApproval', 'SetupInProgress'].includes(r.status) && (
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleInvitationAction(r.invitation_id, 'resend')}
              className="inline-flex items-center gap-1 rounded-md border px-2 py-1 text-[11px] font-medium"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              <RefreshCw className="h-3 w-3" />
              Resend
            </button>
          )}
          {!archivedInvitationsOnly && r.status !== 'Active' && r.status !== 'Revoked' && (
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleInvitationAction(r.invitation_id, 'revoke')}
              className="inline-flex items-center gap-1 rounded-md bg-red-600 px-2 py-1 text-[11px] font-semibold text-white"
            >
              <XCircle className="h-3 w-3" />
              Revoke
            </button>
          )}
          {archivedInvitationsOnly ? (
            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleInvitationAction(r.invitation_id, 'restore')}
              className="rounded-md border px-2.5 py-1 text-[11px] font-semibold"
              style={{ borderColor: 'var(--border-subtle)' }}
            >
              Restore
            </button>
          ) : (
            (r.status === 'Revoked' ||
              r.status === 'Expired' ||
              r.status === 'Suspended' ||
              (r.status === 'Active' && Boolean(r.activated_user_id))) && (
              <button
                type="button"
                disabled={submitting}
                onClick={() => void handleInvitationAction(r.invitation_id, 'archive')}
                className="rounded-md border px-2 py-1 text-[11px] font-semibold"
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                Archive
              </button>
            )
          )}
        </div>
      ),
    },
  ];

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight">{isPrimarySuperAdmin ? 'Admins and invitations' : 'Branch Manager Invitations'}</h1>
          <p className="text-sm mt-1" style={{ color: 'var(--text-secondary)' }}>
            {isPrimarySuperAdmin
              ? 'Invite Company Admins and review organization-wide access governance.'
              : 'Assign a Branch Manager to one SKAVIA branch and track invitations you created.'}
          </p>
        </div>

        {invitableRoles.length > 0 && <button
          type="button"
          onClick={() => setShowInviteForm((v) => !v)}
          className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-semibold text-white"
          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
        >
          <MailPlus className="h-4 w-4" />
          {isPrimarySuperAdmin ? 'Invite Company Admin' : 'Invite Branch Manager'}
        </button>}
      </div>

      {inviteOutcomeBanner && (
        <div className="rounded-2xl border border-blue-300 dark:border-blue-800/70 bg-blue-50 dark:bg-blue-950/40 p-4 text-xs text-blue-950 dark:text-blue-100 space-y-2">
          <p className="font-semibold">{inviteOutcomeBanner.message}</p>
          {inviteOutcomeBanner.manualUrl && (
            <div className="flex flex-wrap items-center gap-2 rounded-lg bg-white dark:bg-[var(--bg-surface-subtle)] border border-blue-200 dark:border-blue-800/70 p-2.5 font-mono-code text-[11px] break-all">
              <span className="flex-1">{inviteOutcomeBanner.manualUrl}</span>
              <button
                type="button"
                onClick={() => void navigator.clipboard.writeText(inviteOutcomeBanner.manualUrl!)}
                className="inline-flex items-center gap-1 rounded bg-blue-700 px-2.5 py-1 text-white font-sans font-semibold shrink-0"
              >
                <Copy className="h-3 w-3" />
                Copy Link
              </button>
            </div>
          )}
        </div>
      )}

      {showInviteForm && (
        <AdminInvitePanel
          branches={branches}
          invitableRoles={invitableRoles}
          allowedWorkspaces={allowedInviteWorkspaces}
          forceApproval={!isPrimarySuperAdmin}
          onCreated={handleInvitationCreated}
          onError={(msg) => setError(msg)}
        />
      )}

      <div className="flex gap-2">
        <button
          type="button"
          onClick={() => setTab('directory')}
          className={`rounded-lg border px-3.5 py-2 text-xs font-semibold ${
            tab === 'directory' ? 'bg-blue-700 text-white border-blue-700' : ''
          }`}
          style={tab !== 'directory' ? { borderColor: 'var(--border-subtle)' } : undefined}
        >
          Admin Directory ({admins.length})
        </button>
        <button
          type="button"
          onClick={() => setTab('invitations')}
          className={`rounded-lg border px-3.5 py-2 text-xs font-semibold ${
            tab === 'invitations' ? 'bg-blue-700 text-white border-blue-700' : ''
          }`}
          style={tab !== 'invitations' ? { borderColor: 'var(--border-subtle)' } : undefined}
        >
          Invitations &amp; Approvals ({invitations.length})
        </button>
      </div>

      {tab === 'invitations' && (
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-lg border p-3 text-xs" style={{ borderColor: 'var(--border-subtle)' }}>
          <p style={{ color: 'var(--text-secondary)' }}>
            Archived invitations are hidden here, not deleted. Only inactive or already activated invitations can be archived.
          </p>
          <button
            type="button"
            disabled={loading || submitting}
            onClick={() => setArchivedInvitationsOnly((value) => !value)}
            className="rounded-lg border px-3 py-1.5 font-semibold"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            {archivedInvitationsOnly ? 'Show Active Invitations' : 'Show Archived Invitations'}
          </button>
        </div>
      )}

      {tab === 'invitations' && archivedInvitationsOnly && (
        <div className="rounded-lg border px-3 py-2 text-xs" style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-muted)' }}>
          Archived invitations ({invitations.length}) — restore any record to return it to the active list.
        </div>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadData()} />}

      {loading ? (
        <LoadingPanel />
      ) : tab === 'directory' ? (
        <DataTable
          columns={adminColumns}
          rows={admins}
          searchLabel="Search admins"
          rowKey={(r) => r.user_id}
          onRowClick={isPrimarySuperAdmin ? (r) => {
            setError(null);
            setOvPermission('');
            setOvReason('');
            setSelected(r);
            setWorkspaceKeys(r.assignedWorkspaces ?? []);
            setDefaultWorkspace(r.defaultWorkspace ?? '');
            setEditRole(r.roles[0] || 'Branch Manager');
          } : undefined}
        />
      ) : (
        <DataTable
          columns={inviteColumns}
          rows={invitations}
          searchLabel="Search invitations"
          rowKey={(r) => r.invitation_id}
          emptyTitle="No invitations issued yet"
          emptyDescription={
            isPrimarySuperAdmin
              ? 'Use Invite Company Admin to begin the internal delegation hierarchy.'
              : 'Use Invite Branch Manager to assign a branch and create an approval-ready invitation.'
          }
        />
      )}

      <AdminDetailDrawer
        selected={isPrimarySuperAdmin ? selected : null}
        currentUserId={session.userId}
        submitting={submitting}
        error={error}
        ovExpiresDays={ovExpiresDays}
        onChangeOvExpiresDays={setOvExpiresDays}
        editRole={editRole}
        ovPermission={ovPermission}
        ovEffect={ovEffect}
        ovReason={ovReason}
        workspaceKeys={workspaceKeys}
        defaultWorkspace={defaultWorkspace}
        onClose={() => setSelected(null)}
        onToggleSuspend={(admin) => void handleToggleSuspend(admin)}
        onChangeRole={setEditRole}
        onChangeOvPermission={setOvPermission}
        onChangeOvEffect={setOvEffect}
        onChangeOvReason={setOvReason}
        onSubmitOverride={(e) => void handleSaveOverride(e)}
        onChangeWorkspaceKeys={(keys) => {
          const valid = keys.filter((key): key is AdminWorkspaceKey =>
            (ADMIN_WORKSPACE_KEYS as readonly string[]).includes(key)
          );
          setWorkspaceKeys(valid);
          if (defaultWorkspace && !valid.includes(defaultWorkspace as AdminWorkspaceKey)) {
            setDefaultWorkspace('');
          }
        }}
        onChangeDefaultWorkspace={setDefaultWorkspace}
        onSubmitWorkspaces={(e) => void handleSaveWorkspaces(e)}
      />
    </div>
  );
}
