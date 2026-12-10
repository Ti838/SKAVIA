'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { Briefcase, Building, LogOut, RefreshCw, UserCheck, UserPlus, UserX } from 'lucide-react';
import { formatDateTime } from '@/lib/formatters';
import type { HrOverviewDto } from '@/lib/types';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { StatusBadge } from '@/components/ui/StatusBadge';

export default function HrPortalScreen({ actorLabel, canInviteStaff }: {
  actorLabel: string;
  canInviteStaff: boolean;
}) {
  const [data, setData] = useState<HrOverviewDto | null>(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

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
      const res = await fetch('/api/hr/overview', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const body = (await res.json().catch(() => ({}))) as {
        error?: string;
        manualActivationUrl?: string;
      };
      if (!res.ok) throw new Error(body.error || 'HR action failed');
      setNotice(
        body.manualActivationUrl
          ? `${successMsg} Onboarding Link: ${body.manualActivationUrl}`
          : successMsg
      );
      await loadOverview();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'HR action failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <span className="text-[11px] font-mono uppercase tracking-widest px-2.5 py-0.5 rounded-full bg-blue-500/10 text-blue-600 dark:text-blue-400">
            {actorLabel}
          </span>
          <h1 className="text-2xl font-bold tracking-tight mt-2">
            SKAVIA HR, Recruitment &amp; Internal Staff Portal
          </h1>
          <p className="text-xs text-neutral-500 dark:text-neutral-400">
            Manage internal departments, job postings, candidate pipeline, single-use staff onboarding invitations, leave approvals, attendance, and offboarding.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Link
            href="/careers"
            className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
          >
            Public Careers Board
          </Link>
          <button
            type="button"
            onClick={() => void loadOverview()}
            className="inline-flex items-center gap-1.5 rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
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
            className="inline-flex items-center gap-1 rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
          >
            <LogOut className="h-3.5 w-3.5" />
            Sign Out
          </button>
        </div>
      </div>

      {error && <ErrorPanel message={error} onRetry={() => void loadOverview()} />}
      {notice && (
        <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-xs text-emerald-700 dark:text-emerald-300 break-all">
          {notice}
        </div>
      )}

      {loading || !data ? (
        <LoadingPanel label="Loading HR operations & internal staff directory..." />
      ) : (
        <div className="space-y-6">
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
            <form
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
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <input
                required
                value={deptName}
                onChange={(e) => setDeptName(e.target.value)}
                placeholder="Department Name"
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Add Department
              </button>
            </form>

            <form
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
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <select
                value={jobDeptId}
                onChange={(e) => setJobDeptId(e.target.value)}
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2"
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
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Publish Opening
              </button>
            </form>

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
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <input
                required
                type="email"
                value={inviteEmail}
                onChange={(e) => setInviteEmail(e.target.value)}
                placeholder="Employee Email"
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <div className="grid grid-cols-2 gap-2">
                <input
                  required
                  value={inviteDesignation}
                  onChange={(e) => setInviteDesignation(e.target.value)}
                  placeholder="Designation"
                  className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
                />
                <select
                  value={inviteRole}
                  onChange={(e) => setInviteRole(e.target.value as typeof inviteRole)}
                  className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-2 py-2"
                >
                  <option value="Staff">Staff</option>
                  <option value="HR Manager">HR Manager</option>
                  <option value="Support Agent">Support Agent</option>
                  <option value="Finance Officer">Finance Officer</option>
                  <option value="Operations Coordinator">Operations Coordinator</option>
                </select>
              </div>
              <select
                value={inviteDeptId}
                onChange={(e) => setInviteDeptId(e.target.value)}
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-3 py-2"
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
              <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                {data.staff.map((s) => (
                  <div
                    key={s.staff_id}
                    className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 flex items-center justify-between gap-3 text-xs"
                  >
                    <div>
                      <p className="font-bold">
                        <span className="font-mono-code text-blue-600 dark:text-blue-400 mr-1.5">
                          {s.employee_code}
                        </span>
                        {s.full_name}
                      </p>
                      <p className="text-neutral-500 dark:text-neutral-400 mt-0.5">
                        {s.designation} ({s.staff_role}) &middot; {s.department_name || 'Corporate'} &middot; {s.email}
                      </p>
                    </div>
                    <div className="flex items-center gap-2">
                      <StatusBadge status={s.employment_status} />
                      {s.employment_status === 'Active' && (
                        <button
                          type="button"
                          disabled={busy}
                          onClick={() =>
                            void postHrAction(
                              {
                                action: 'offboard_staff',
                                staffId: s.staff_id,
                                reason: 'Offboarded by HR Administration',
                              },
                              `${s.employee_code} offboarded and portal sessions revoked.`
                            )
                          }
                          className="inline-flex items-center gap-1 rounded-lg border border-red-500/40 text-red-600 dark:text-red-400 px-2 py-1 font-semibold"
                        >
                          <UserX className="h-3.5 w-3.5" />
                          Offboard
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <section className="space-y-3">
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
                  {data.applications.map((app) => (
                    <div
                      key={app.application_id}
                      className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-3.5 text-xs space-y-2"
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
            </section>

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
                      className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-3.5 text-xs flex items-center justify-between gap-2"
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
                        {lv.status === 'Pending' && (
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
