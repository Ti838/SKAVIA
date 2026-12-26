'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { Briefcase, Building, LogOut, RefreshCw, UserCheck, UserPlus, UserX } from 'lucide-react';
import { formatDateTime } from '@/lib/formatters';
import type { HrOverviewDto } from '@/lib/types';
import { ListSearch, NoSearchMatch, matchesSearch } from '@/components/ui/ListSearch';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import {
  EMPLOYEE_CATEGORIES,
  STAFF_PERMISSION_KEYS,
  type EmployeeCategory,
  type StaffPermissionKey,
} from '@/lib/contracts';

export default function HrPortalScreen({
  actorLabel,
  canInviteStaff,
  canManageDepartments,
  canManageRecruitment,
  canManageLeave,
  canOffboardStaff,
  canManageStaffPermissions,
  staffPermissionKeys,
  branchManager,
  assignedBranchId,
  embedded = false,
}: {
  actorLabel: string;
  canInviteStaff: boolean;
  canManageDepartments: boolean;
  canManageRecruitment: boolean;
  canManageLeave: boolean;
  canOffboardStaff: boolean;
  canManageStaffPermissions: boolean;
  staffPermissionKeys: StaffPermissionKey[];
  branchManager: boolean;
  assignedBranchId: string | null;
  embedded?: boolean;
}) {
  const [data, setData] = useState<HrOverviewDto | null>(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [staffQuery, setStaffQuery] = useState('');
  const [applicantQuery, setApplicantQuery] = useState('');

  // Department creation
  const [deptCode, setDeptCode] = useState('');
  const [deptName, setDeptName] = useState('');

  // Job posting creation
  const [jobTitle, setJobTitle] = useState('');
  const [jobDeptId, setJobDeptId] = useState('');
  const [jobDesc, setJobDesc] = useState('');

  // Staff invite
  const [inviteName, setInviteName] = useState('');
  const [inviteEmail, setInviteEmail] = useState('');
  const [inviteDeptId, setInviteDeptId] = useState('');
  const [inviteDesignation, setInviteDesignation] = useState('');
  const [inviteCategory, setInviteCategory] = useState<EmployeeCategory>('Operations');
  const [invitePermissionKeys, setInvitePermissionKeys] = useState<StaffPermissionKey[]>(['staff.self']);
  const [inviteRole, setInviteRole] = useState<
    'Staff' | 'HR Manager' | 'Support Agent' | 'Finance Officer' | 'Operations Coordinator'
  >('Staff');

  const loadOverview = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch('/api/hr/overview', { cache: 'no-store' });
      const body = (await res.json().catch(() => ({}))) as {
        overview?: HrOverviewDto;
        error?: string;
      };
      if (!res.ok || !body.overview) {
        throw new Error(body.error || 'Unable to load HR portal.');
      }
      setData(body.overview);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to load HR overview.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadOverview();
  }, [loadOverview]);

  async function postHrAction(payload: Record<string, unknown>, successMsg: string) {
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const body = await apiFetch<{
        manualActivationUrl?: string;
      }>('/api/hr/overview', {
        method: 'POST',
        body: JSON.stringify(payload),
      });
      setNotice(
        body.manualActivationUrl
          ? `${successMsg} Onboarding Link: ${body.manualActivationUrl}`
          : successMsg
      );
      await loadOverview();
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : err instanceof Error ? err.message : 'HR action failed.');
    } finally {
      setBusy(false);
    }
  }

  const visibleStaff = (data?.staff ?? []).filter((s) =>
    matchesSearch(
      staffQuery,
      s.full_name,
      s.employee_code,
      s.email,
      s.designation,
      s.department_name
    )
  );
  const visibleApplications = (data?.applications ?? []).filter((app) =>
    matchesSearch(applicantQuery, app.applicant_name, app.applicant_email, app.posting_title, app.stage)
  );

  return (
    <div className="space-y-6">
      {!embedded ? (
        <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 flex flex-wrap items-center justify-between gap-4">
          <div>
            <span className="text-[11px] font-medium px-2.5 py-0.5 rounded-full bg-blue-500/10 text-[var(--brand-primary)]">
              {actorLabel}
            </span>
            <h1 className="font-heading text-3xl font-extrabold tracking-tight mt-2">
              {branchManager ? 'Branch Staff Operations' : 'SKAVIA HR, Recruitment & Internal Staff Management'}
            </h1>
            <p className="text-xs text-neutral-500 dark:text-neutral-400">
              Manage internal departments, job postings, candidate pipeline, single-use staff onboarding invitations, leave approvals, attendance, and offboarding.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <Link
              href="/careers"
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
            >
              Public Careers Board
            </Link>
            <button
              type="button"
              onClick={() => void loadOverview()}
              className="inline-flex items-center gap-1.5 rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </button>
            <button
              type="button"
              onClick={async () => {
                await fetch('/api/staff/auth/logout', { method: 'POST' });
                window.location.href = '/staff-login';
              }}
              className="inline-flex items-center gap-1 rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
            >
              <LogOut className="h-3.5 w-3.5" />
              Sign Out
            </button>
          </div>
        </div>
      ) : (
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-lg font-bold tracking-tight">
              {branchManager ? 'Branch Staff Operations' : 'HR, Recruitment & Staff Operations'}
            </h2>
            <p className="text-xs text-neutral-500 dark:text-neutral-400">
              Permission-gated internal HR directory, recruitment pipeline, leave approvals, and staff governance.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <Link
              href="/careers"
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
            >
              Public Careers Board
            </Link>
            <button
              type="button"
              onClick={() => void loadOverview()}
              className="inline-flex items-center gap-1.5 rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </button>
          </div>
        </div>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadOverview()} />}
      {notice && (
        <div className="rounded-2xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-xs text-emerald-700 dark:text-emerald-300 break-all">
          {notice}
        </div>
      )}

      {loading || !data ? (
        <LoadingPanel label="Loading HR operations & internal staff directory..." />
      ) : (
        <div className="space-y-6">
          <div className={`grid grid-cols-1 ${[canManageDepartments, canManageRecruitment, canInviteStaff].filter(Boolean).length >= 3 ? 'lg:grid-cols-3' : [canManageDepartments, canManageRecruitment, canInviteStaff].filter(Boolean).length === 2 ? 'md:grid-cols-2' : ''} gap-5 items-start`}>
            {canManageDepartments && <form
              onSubmit={(e) => {
                e.preventDefault();
                void postHrAction(
                  { action: 'create_department', code: deptCode, name: deptName },
                  `Department ${deptName} created.`
                ).then(() => {
                  setDeptCode('');
                  setDeptName('');
                });
              }}
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 space-y-3 text-xs"
            >
              <div className="flex items-center gap-2 font-bold text-sm">
                <Building className="h-4 w-4 text-blue-600" />
                Create Department
              </div>
              <input
                required
                value={deptCode}
                onChange={(e) => setDeptCode(e.target.value)}
                placeholder="Code (e.g. SUPP, FIN, OPS)"
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <input
                required
                value={deptName}
                onChange={(e) => setDeptName(e.target.value)}
                placeholder="Department Name"
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Add Department
              </button>
            </form>}

            {canManageRecruitment && <form
              onSubmit={(e) => {
                e.preventDefault();
                void postHrAction(
                  {
                    action: 'create_posting',
                    title: jobTitle,
                    departmentId: jobDeptId || null,
                    description: jobDesc,
                    status: 'Published',
                  },
                  `Job posting "${jobTitle}" published.`
                ).then(() => {
                  setJobTitle('');
                  setJobDesc('');
                });
              }}
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 space-y-3 text-xs"
            >
              <div className="flex items-center gap-2 font-bold text-sm">
                <Briefcase className="h-4 w-4 text-blue-600" />
                Publish Career Opening
              </div>
              <input
                required
                value={jobTitle}
                onChange={(e) => setJobTitle(e.target.value)}
                placeholder="Job Title (e.g. Support Executive)"
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <select
                value={jobDeptId}
                onChange={(e) => setJobDeptId(e.target.value)}
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2"
              >
                <option value="">Select Department (Optional)</option>
                {data.departments.map((d) => (
                  <option key={d.department_id} value={d.department_id}>
                    {d.name} ({d.code})
                  </option>
                ))}
              </select>
              <textarea
                required
                minLength={10}
                rows={2}
                value={jobDesc}
                onChange={(e) => setJobDesc(e.target.value)}
                placeholder="Role responsibilities and expectations..."
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Publish Opening
              </button>
            </form>}

            {canInviteStaff && (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  void postHrAction(
                    {
                      action: 'invite_staff',
                      fullName: inviteName,
                      email: inviteEmail,
                      departmentId: inviteDeptId || null,
                      designation: inviteDesignation,
                      staffRole: inviteRole,
                      employeeCategory: inviteCategory,
                      permissionKeys: invitePermissionKeys,
                      branchId: assignedBranchId,
                    },
                    `Staff onboarding invitation issued to ${inviteEmail}.`
                  ).then(() => {
                    setInviteName('');
                    setInviteEmail('');
                    setInviteDesignation('');
                  });
                }}
                className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 space-y-3 text-xs"
              >
              <div className="flex items-center gap-2 font-bold text-sm">
                <UserPlus className="h-4 w-4 text-blue-600" />
                Invite Internal Staff by Email
              </div>
              <input
                required
                value={inviteName}
                onChange={(e) => setInviteName(e.target.value)}
                placeholder="Full Name"
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <input
                required
                type="email"
                value={inviteEmail}
                onChange={(e) => setInviteEmail(e.target.value)}
                placeholder="Employee Email"
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <div className="grid grid-cols-2 gap-2">
                <input
                  required
                  value={inviteDesignation}
                  onChange={(e) => setInviteDesignation(e.target.value)}
                  placeholder="Designation"
                  className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
                />
                <select
                  value={inviteRole}
                  onChange={(e) => setInviteRole(e.target.value as typeof inviteRole)}
                  className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-2 py-2"
                >
                  <option value="Staff">Staff</option>
                  {!branchManager && <option value="HR Manager">HR Manager</option>}
                  {!branchManager && <option value="Support Agent">Support Agent</option>}
                  {!branchManager && <option value="Finance Officer">Finance Officer</option>}
                  {!branchManager && <option value="Operations Coordinator">Operations Coordinator</option>}
                </select>
              </div>
              <label className="block">
                Employee category
                <select
                  value={inviteCategory}
                  onChange={(e) => setInviteCategory(e.target.value as EmployeeCategory)}
                  className="mt-1 w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2"
                >
                  {EMPLOYEE_CATEGORIES.map((category) => (
                    <option key={category} value={category}>{category}</option>
                  ))}
                </select>
              </label>
              <fieldset className="rounded-2xl border border-[var(--border-subtle)] p-3 space-y-2">
                <legend className="px-1 font-semibold">Explicit permissions</legend>
                <p className="text-[11px] text-neutral-500">
                  Category labels do not grant access. Select each permission explicitly.
                </p>
                {STAFF_PERMISSION_KEYS
                  .filter((permission) => !branchManager || permission === 'staff.self')
                  .map((permission) => (
                    <label key={permission} className="flex items-center gap-2">
                      <input
                        type="checkbox"
                        checked={invitePermissionKeys.includes(permission)}
                        disabled={permission === 'staff.self'}
                        onChange={(e) => setInvitePermissionKeys((current) =>
                          e.target.checked
                            ? [...current, permission]
                            : current.filter((item) => item !== permission)
                        )}
                      />
                      <span>{permission}</span>
                    </label>
                  ))}
              </fieldset>
              <select
                value={inviteDeptId}
                onChange={(e) => setInviteDeptId(e.target.value)}
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2"
              >
                <option value="">Department (Optional)</option>
                {data.departments.map((d) => (
                  <option key={d.department_id} value={d.department_id}>
                    {d.name}
                  </option>
                ))}
              </select>
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Send Onboarding Invite
              </button>
              </form>
            )}
          </div>

          <section className="space-y-3">
            <h2 className="text-base font-semibold">
              Internal Staff Directory ({data.staff.length})
            </h2>
            {data.staff.length === 0 ? (
              <EmptyPanel
                title="No Internal Staff Activated Yet"
                description="Invited employees appear here with their SKV-STF employee ID once they complete single-use onboarding."
              />
            ) : (
              <>
              <ListSearch value={staffQuery} onChange={setStaffQuery} label="Search name, ID or department" />
              {visibleStaff.length === 0 && <NoSearchMatch query={staffQuery} />}
              <div className={`grid grid-cols-1 ${data.staff.length > 1 ? 'md:grid-cols-2' : ''} gap-3`}>
                {visibleStaff.map((s) => (
                  <div key={s.staff_id} className="space-y-2">
                  <div
                    className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 flex items-center justify-between gap-3 text-xs"
                  >
                    <div>
                      <p className="font-bold">
                        <span className="font-mono-code text-[var(--brand-primary)] mr-1.5">
                          {s.employee_code}
                        </span>
                        {s.full_name}
                      </p>
                      <p className="text-neutral-500 dark:text-neutral-400 mt-0.5">
                        {s.designation} ({s.staff_role}) &middot; {s.employee_category} &middot; {s.department_name || 'Corporate'} &middot; {s.email}
                      </p>
                      <div className="mt-2 flex flex-wrap gap-1">
                        {s.permission_keys.map((permission) => (
                          <span key={permission} className="rounded-md bg-blue-50 dark:bg-blue-950/40 px-2 py-1 text-[11px] font-mono-code">
                            {permission}
                          </span>
                        ))}
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <StatusBadge status={s.employment_status} />
                      {canOffboardStaff && s.employment_status === 'Active' && (
                        <button
                          type="button"
                          disabled={busy}
                          onClick={() => {
                            if (!window.confirm(`Offboard ${s.full_name}? They will be signed out and lose access.`)) return;
                            void postHrAction(
                              {
                                action: 'offboard_staff',
                                staffId: s.staff_id,
                                reason: 'Offboarded by HR Administration',
                              },
                              `${s.employee_code} offboarded and portal sessions revoked.`
                            );
                          }}
                          className="inline-flex items-center gap-1 rounded-lg border border-red-500/40 text-red-600 dark:text-red-400 px-2 py-1 font-semibold"
                        >
                          <UserX className="h-3.5 w-3.5" />
                          Offboard
                        </button>
                      )}
                    </div>
                  </div>
                  {canManageStaffPermissions && (
                    <StaffPermissionEditor
                      key={s.staff_id}
                      staffId={s.staff_id}
                      currentPermissions={s.permission_keys}
                      availablePermissions={
                        branchManager
                          ? ['staff.self']
                          : staffPermissionKeys.length > 0
                            ? staffPermissionKeys
                            : STAFF_PERMISSION_KEYS
                      }
                      busy={busy}
                      onSave={(permissionKeys, reason) =>
                        postHrAction(
                          { action: 'set_staff_permissions', staffId: s.staff_id, permissionKeys, reason },
                          s.employee_code + ' permissions updated.'
                        )
                      }
                    />
                  )}
                  </div>
                ))}
              </div>
              </>
            )}
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            {canManageRecruitment && <section className="space-y-3">
              <h2 className="text-base font-semibold">
                Job Applications ({data.applications.length})
              </h2>
              {data.applications.length === 0 ? (
                <EmptyPanel
                  title="No Applications Received Yet"
                  description="Candidates applying through /careers appear here for shortlisting and hiring."
                />
              ) : (
                <div className="space-y-2">
                  <ListSearch value={applicantQuery} onChange={setApplicantQuery} label="Search applicant or job" />
                  {visibleApplications.length === 0 && <NoSearchMatch query={applicantQuery} />}
                  {visibleApplications.map((app) => (
                    <div
                      key={app.application_id}
                      className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-3.5 text-xs space-y-2"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <div>
                          <p className="font-bold">
                            {app.applicant_name} &middot; {app.posting_title}
                          </p>
                          <p className="text-neutral-500 dark:text-neutral-400">
                            {app.applicant_email} &middot; Applied {formatDateTime(app.created_at)}
                          </p>
                        </div>
                        <StatusBadge status={app.stage} />
                      </div>
                      <select
                        value={app.stage}
                        disabled={busy}
                        onChange={(e) =>
                          void postHrAction(
                            {
                              action: 'advance_application',
                              applicationId: app.application_id,
                              stage: e.target.value,
                            },
                            `Candidate stage updated to ${e.target.value}.`
                          )
                        }
                        className="rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-1"
                      >
                        {(['Applied', 'Shortlisted', 'Interview', 'Offered', 'Hired', 'Rejected'] as const).map(
                          (st) => (
                            <option key={st} value={st}>
                              {st}
                            </option>
                          )
                        )}
                      </select>
                    </div>
                  ))}
                </div>
              )}
            </section>}

            <section className="space-y-3">
              <h2 className="text-base font-semibold">
                Staff Leave Requests ({data.leaveRequests.length})
              </h2>
              {data.leaveRequests.length === 0 ? (
                <EmptyPanel
                  title="No Leave Requests"
                  description="Staff leave submissions from /staff appear here for HR approval."
                />
              ) : (
                <div className="space-y-2">
                  {data.leaveRequests.map((lv) => (
                    <div
                      key={lv.leave_id}
                      className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-3.5 text-xs flex items-center justify-between gap-2"
                    >
                      <div>
                        <p className="font-bold">
                          {lv.staff_name} ({lv.employee_code}) &middot; {lv.leave_type}
                        </p>
                        <p className="text-neutral-500 dark:text-neutral-400">
                          {lv.start_date} to {lv.end_date} &middot; {lv.reason}
                        </p>
                      </div>
                      <div className="flex items-center gap-1.5">
                        <StatusBadge status={lv.status} />
                        {canManageLeave && lv.status === 'Pending' && (
                          <>
                            <button
                              type="button"
                              disabled={busy}
                              onClick={() =>
                                void postHrAction(
                                  { action: 'decide_leave', leaveId: lv.leave_id, status: 'Approved' },
                                  'Leave request approved.'
                                )
                              }
                              className="px-2 py-1 rounded bg-emerald-600 text-white font-semibold"
                            >
                              <UserCheck className="h-3.5 w-3.5" />
                            </button>
                            <button
                              type="button"
                              disabled={busy}
                              onClick={() =>
                                void postHrAction(
                                  { action: 'decide_leave', leaveId: lv.leave_id, status: 'Rejected' },
                                  'Leave request rejected.'
                                )
                              }
                              className="px-2 py-1 rounded bg-red-600 text-white font-semibold"
                            >
                              Deny
                            </button>
                          </>
                        )}
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </section>
          </div>
        </div>
      )}
    </div>
  );
}

function StaffPermissionEditor({
  staffId,
  currentPermissions,
  availablePermissions,
  busy,
  onSave,
}: {
  staffId: string;
  currentPermissions: StaffPermissionKey[];
  availablePermissions: readonly StaffPermissionKey[];
  busy: boolean;
  onSave: (permissions: StaffPermissionKey[], reason: string) => Promise<void>;
}) {
  const [selected, setSelected] = useState<StaffPermissionKey[]>(
    currentPermissions.filter((permission) => availablePermissions.includes(permission))
  );
  const [reason, setReason] = useState('');

  useEffect(() => {
    setSelected(currentPermissions.filter((permission) => availablePermissions.includes(permission)));
  }, [staffId, currentPermissions, availablePermissions]);

  return (
    <form
      onSubmit={async (event) => {
        event.preventDefault();
        await onSave(selected, reason.trim());
        setReason('');
      }}
      className="rounded-2xl border border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-3 space-y-2 text-xs"
    >
      <p className="font-semibold">Assigned permissions</p>
      <div className="flex flex-wrap gap-x-4 gap-y-2">
        {availablePermissions.map((permission) => (
          <label key={permission} className="inline-flex items-center gap-1.5">
            <input
              type="checkbox"
              checked={selected.includes(permission)}
              disabled={permission === 'staff.self'}
              onChange={(event) =>
                setSelected((current) =>
                  event.target.checked
                    ? Array.from(new Set([...current, permission]))
                    : current.filter((item) => item !== permission)
                )
              }
            />
            {permission}
          </label>
        ))}
      </div>
      <div className="flex flex-col sm:flex-row gap-2">
        <input
          required
          minLength={5}
          maxLength={500}
          value={reason}
          onChange={(event) => setReason(event.target.value)}
          placeholder="Reason for changing access"
          className="min-w-0 flex-1 rounded-lg border border-[var(--border-subtle)] bg-transparent px-3 py-2"
        />
        <button
          type="submit"
          disabled={busy || reason.trim().length < 5}
          className="rounded-lg bg-blue-600 px-3 py-2 font-semibold text-white disabled:opacity-50"
        >
          Save Permissions
        </button>
      </div>
    </form>
  );
}
