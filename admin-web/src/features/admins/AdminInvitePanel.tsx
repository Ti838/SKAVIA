'use client';

import type React from 'react';
import { useState } from 'react';
import { ShieldPlus } from 'lucide-react';
import {
  ADMIN_WORKSPACE_KEYS,
  INVITABLE_ROLE_WORKSPACE_CEILINGS,
  type InvitableAdminRole,
  type AdminWorkspaceKey,
} from '@/lib/contracts';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import type { AdminInvitationDto, BranchSummary } from '@/lib/types';

export function AdminInvitePanel({
  branches,
  invitableRoles,
  allowedWorkspaces,
  forceApproval,
  onCreated,
  onError,
}: {
  branches: BranchSummary[];
  invitableRoles: readonly InvitableAdminRole[];
  allowedWorkspaces: readonly AdminWorkspaceKey[];
  forceApproval: boolean;
  onCreated: (outcome: { message: string; manualUrl?: string }) => Promise<void> | void;
  onError: (message: string) => void;
}) {
  const [invFullName, setInvFullName] = useState('');
  const [invEmail, setInvEmail] = useState('');
  const [invRole, setInvRole] = useState<InvitableAdminRole>(invitableRoles[0] ?? 'Branch Manager');
  const [invBranchIds, setInvBranchIds] = useState<string[]>([]);
  const [invWorkspaceKeys, setInvWorkspaceKeys] = useState<AdminWorkspaceKey[]>(
    invitableRoles[0] === 'Branch Manager'
      ? ['dashboard', 'branches', 'hr', 'finance', 'payments', 'support', 'verifications', 'services', 'projects', 'reports']
      : ['dashboard', 'companies', 'branches', 'admins', 'hr', 'finance', 'payments', 'support', 'verifications', 'services', 'projects', 'reports']
  );
  const [invDefaultWorkspace, setInvDefaultWorkspace] = useState<AdminWorkspaceKey>('dashboard');
  const [invHours, setInvHours] = useState(24);
  const [invRequireApproval, setInvRequireApproval] = useState(true);
  const [invNote, setInvNote] = useState('');
  const [submitting, setSubmitting] = useState(false);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setSubmitting(true);
    try {
      const res = await apiFetch<{
        invitation: AdminInvitationDto;
        emailDelivery: { status: string; provider: string; error: string | null };
        manualActivationUrl?: string;
      }>('/api/admin/invitations', {
        method: 'POST',
        body: JSON.stringify({
          fullName: invFullName.trim(),
          email: invEmail.trim().toLowerCase(),
          roleName: invRole,
          branchIds: invBranchIds,
          workspaceKeys: invWorkspaceKeys,
          defaultWorkspace: invDefaultWorkspace,
          expiresInHours: invHours,
          requireApproval: invRequireApproval,
          note: invNote.trim() || undefined,
        }),
      });

      setInvFullName('');
      setInvEmail('');
      setInvBranchIds([]);
      setInvWorkspaceKeys(['dashboard']);
      setInvDefaultWorkspace('dashboard');
      setInvNote('');

      await onCreated({
        message:
          res.emailDelivery.status === 'Sent'
            ? `Invitation created and dispatched via ${res.emailDelivery.provider}.`
            : `Invitation recorded (Email transport status: ${res.emailDelivery.status}). Use the one-time activation link below for secure manual handoff:`,
        manualUrl: res.manualActivationUrl,
      });
    } catch (err) {
      onError(err instanceof AdminApiError ? err.message : 'Failed issuing admin invitation.');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <form
      onSubmit={handleSubmit}
      className="rounded-2xl border p-5 space-y-4"
      style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
    >
      <div className="flex items-center justify-between">
        <h2 className="text-base font-semibold flex items-center gap-2">
          <ShieldPlus className="h-4 w-4 text-blue-700" />
          Issue Official Admin Invitation
        </h2>
        <span className="text-[11px]" style={{ color: 'var(--text-muted)' }}>
          Single-use SHA-256 hashed token &middot; Step-Up MFA required
        </span>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
        <input
          type="text"
          required
          value={invFullName}
          onChange={(e) => setInvFullName(e.target.value)}
          placeholder="Full Name"
          className="rounded-lg border px-3 py-2 text-sm"
          style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
        />
        <input
          type="email"
          required
          value={invEmail}
          onChange={(e) => setInvEmail(e.target.value)}
          placeholder="invitee@skavia.com"
          className="rounded-lg border px-3 py-2 text-sm"
          style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
        />
        <select
          value={invRole}
          onChange={(e) => {
            const role = e.target.value as InvitableAdminRole;
            const workspaces: AdminWorkspaceKey[] =
              role === 'Branch Manager'
                ? ['dashboard', 'branches', 'hr', 'finance', 'payments', 'support', 'verifications', 'services', 'projects', 'reports']
                : ['dashboard', 'companies', 'branches', 'admins', 'hr', 'finance', 'payments', 'support', 'verifications', 'services', 'projects', 'reports'];
            setInvRole(role);
            setInvBranchIds([]);
            setInvWorkspaceKeys(workspaces);
            setInvDefaultWorkspace('dashboard');
          }}
          className="rounded-lg border px-3 py-2 text-sm"
          style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
        >
          {invitableRoles.map((r) => (
            <option key={r} value={r}>
              {r}
            </option>
          ))}
        </select>
      </div>

      {invRole === 'Branch Manager' && (
        <div>
          <p className="text-xs font-semibold mb-1.5">
            Assign exactly one branch:
          </p>
          <div className="flex flex-wrap gap-2">
            {branches.map((b) => {
              const checked = invBranchIds.includes(b.branch_id);
              return (
                <label
                  key={b.branch_id}
                  className={`inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs cursor-pointer ${
                    checked
                      ? 'border-blue-600 bg-blue-50 dark:bg-blue-950/60 text-blue-900 dark:text-blue-100'
                      : ''
                  }`}
                  style={!checked ? { borderColor: 'var(--border-subtle)' } : undefined}
                >
                  <input
                    type="checkbox"
                    checked={checked}
                    onChange={(e) =>
                      setInvBranchIds((prev) =>
                        e.target.checked
                          ? [b.branch_id]
                          : prev.filter((id) => id !== b.branch_id)
                      )
                    }
                  />
                  {b.name} ({b.code})
                </label>
              );
            })}
          </div>
        </div>
      )}

      <div>
        <p className="text-xs font-semibold mb-1.5">Assign Management Workspaces:</p>
        <div className="grid grid-cols-2 md:grid-cols-3 gap-2">
          {ADMIN_WORKSPACE_KEYS.filter(
            (workspace) =>
              allowedWorkspaces.includes(workspace) &&
              INVITABLE_ROLE_WORKSPACE_CEILINGS[invRole].includes(workspace)
          ).map((workspace) => {
            const checked = invWorkspaceKeys.includes(workspace);
            return (
              <label key={workspace} className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs cursor-pointer" style={{ borderColor: 'var(--border-subtle)' }}>
                <input
                  type="checkbox"
                  checked={checked}
                  onChange={(event) => {
                    const next = event.target.checked
                      ? [...invWorkspaceKeys, workspace]
                      : invWorkspaceKeys.filter((key) => key !== workspace);
                    if (next.length === 0) return;
                    setInvWorkspaceKeys(next);
                    if (!next.includes(invDefaultWorkspace)) {
                      setInvDefaultWorkspace(next[0] ?? 'dashboard');
                    }
                  }}
                />
                {workspace}
              </label>
            );
          })}
        </div>
        <label className="block mt-3 text-xs font-semibold">
          Default workspace
          <select
            required
            value={invDefaultWorkspace}
            onChange={(event) => setInvDefaultWorkspace(event.target.value as AdminWorkspaceKey)}
            className="ml-2 rounded-lg border px-2 py-1.5"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          >
            {invWorkspaceKeys.map((workspace) => <option key={workspace} value={workspace}>{workspace}</option>)}
          </select>
        </label>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-3 items-center">
        <div>
          <label className="block text-[11px] font-semibold uppercase mb-1">
            Token Expiry (Hours)
          </label>
          <input
            type="number"
            min={1}
            max={168}
            value={invHours}
            onChange={(e) => setInvHours(Number(e.target.value) || 24)}
            className="w-full rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          />
        </div>

        <div className="md:col-span-2">
          <label className="block text-[11px] font-semibold uppercase mb-1">
            Internal Note (Optional)
          </label>
          <input
            type="text"
            value={invNote}
            onChange={(e) => setInvNote(e.target.value)}
            placeholder="Reason for role delegation or territory note"
            className="w-full rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-canvas)', borderColor: 'var(--border-subtle)' }}
          />
        </div>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3">
        <label className="flex items-center gap-2 text-xs cursor-pointer">
          <input
            type="checkbox"
            checked={invRequireApproval}
            disabled={forceApproval}
            onChange={(e) => setInvRequireApproval(e.target.checked)}
          />
          <span>
            {forceApproval
              ? 'Final Super Admin approval is required for Branch Manager invitations'
              : 'Require final Super Admin approval before invited admin can sign in'}
          </span>
        </label>

        <button
          type="submit"
          disabled={submitting || (invRole === 'Branch Manager' && invBranchIds.length !== 1)}
          className="rounded-lg px-4 py-2 text-xs font-semibold text-white"
          style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
        >
          {submitting ? 'Issuing Invitation...' : 'Create & Send Official Invitation'}
        </button>
      </div>
    </form>
  );
}

