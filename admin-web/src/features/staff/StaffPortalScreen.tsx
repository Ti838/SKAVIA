'use client';

import { useCallback, useEffect, useState } from 'react';
import { Calendar, CheckCircle2, Clock, LogOut, Megaphone, RefreshCw } from 'lucide-react';
import type { StaffSessionContext } from '@/server/auth/staff-session';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { StatusBadge } from '@/components/ui/StatusBadge';

interface StaffPortalPayload {
  profile: StaffSessionContext;
  attendance: Array<{
    attendance_id: string;
    work_date: string;
    check_in_at: string;
    check_out_at: string | null;
    status: string;
  }>;
  leaveRequests: Array<{
    leave_id: string;
    leave_type: string;
    start_date: string;
    end_date: string;
    reason: string;
    status: string;
  }>;
  schedules: Array<{
    schedule_id: string;
    shift_date: string;
    start_time: string;
    end_time: string;
    location: string;
  }>;
  tasks: Array<{
    staff_task_id: string;
    title: string;
    priority: string;
    status: string;
    due_at: string | null;
  }>;
  announcements: Array<{
    announcement_id: string;
    title: string;
    body: string;
    priority: string;
    created_at: string;
  }>;
}

export default function StaffPortalScreen() {
  const [data, setData] = useState<StaffPortalPayload | null>(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const [leaveType, setLeaveType] = useState<'Annual' | 'Sick' | 'Casual' | 'Unpaid'>('Casual');
  const [startDate, setStartDate] = useState('');
  const [endDate, setEndDate] = useState('');
  const [leaveReason, setLeaveReason] = useState('');

  const loadStaff = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch('/api/staff/portal', { cache: 'no-store' });
      const body = (await res.json().catch(() => ({}))) as StaffPortalPayload & { error?: string };
      if (!res.ok || !body.profile) {
        throw new Error(body.error || 'Unable to load staff portal.');
      }
      setData(body);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to load staff workspace.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadStaff();
  }, [loadStaff]);

  async function postStaffAction(payload: Record<string, unknown>, successMsg: string) {
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const res = await fetch('/api/staff/portal', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const body = (await res.json().catch(() => ({}))) as { error?: string };
      if (!res.ok) throw new Error(body.error || 'Action failed.');
      setNotice(successMsg);
      await loadStaff();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Action failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <span className="font-mono-code text-xs font-bold px-2.5 py-0.5 rounded-full bg-blue-500/10 text-blue-600 dark:text-blue-400">
            {data?.profile.employeeCode || 'SKV-STF'}
          </span>
          <h1 className="text-2xl font-bold tracking-tight mt-2">
            SKAVIA Internal Staff Workspace
          </h1>
          {data && (
            <p className="text-xs text-neutral-500 dark:text-neutral-400 mt-0.5">
              {data.profile.fullName} &middot; {data.profile.designation} ({data.profile.staffRole}) &middot;{' '}
              {data.profile.departmentName || 'Corporate Operations'}
            </p>
          )}
        </div>
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => void loadStaff()}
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

      {error && <ErrorPanel message={error} onRetry={() => void loadStaff()} />}
      {notice && (
        <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-xs text-emerald-700 dark:text-emerald-300">
          {notice}
        </div>
      )}

      {loading || !data ? (
        <LoadingPanel label="Loading staff attendance, leave, tasks, and notices..." />
      ) : (
        <div className="space-y-6">
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2 font-bold text-sm">
                  <Clock className="h-4 w-4 text-blue-600" />
                  Daily Attendance
                </div>
                <div className="flex gap-2">
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() =>
                      void postStaffAction(
                        { action: 'check_in', status: 'Present' },
                        'Checked in for today.'
                      )
                    }
                    className="rounded-lg bg-emerald-600 text-white px-3 py-1.5 text-xs font-semibold"
                  >
                    Check In
                  </button>
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() =>
                      void postStaffAction({ action: 'check_out' }, 'Checked out for today.')
                    }
                    className="rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
                  >
                    Check Out
                  </button>
                </div>
              </div>
              {data.attendance.length === 0 ? (
                <EmptyPanel
                  title="No Attendance Entries Yet"
                  description="Your daily check-ins and check-outs will appear here."
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.attendance.slice(0, 7).map((a) => (
                    <div
                      key={a.attendance_id}
                      className="flex items-center justify-between rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2"
                    >
                      <span>
                        <strong>{a.work_date}</strong> &middot; In: {a.check_in_at.slice(11, 16)}
                        {a.check_out_at ? ` · Out: ${a.check_out_at.slice(11, 16)}` : ''}
                      </span>
                      <StatusBadge status={a.status} />
                    </div>
                  ))}
                </div>
              )}
            </div>

            <form
              onSubmit={(e) => {
                e.preventDefault();
                void postStaffAction(
                  { action: 'submit_leave', leaveType, startDate, endDate, reason: leaveReason },
                  'Leave request submitted for HR approval.'
                ).then(() => {
                  setStartDate('');
                  setEndDate('');
                  setLeaveReason('');
                });
              }}
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3 text-xs"
            >
              <div className="flex items-center gap-2 font-bold text-sm">
                <Calendar className="h-4 w-4 text-blue-600" />
                Request Leave
              </div>
              <div className="grid grid-cols-3 gap-2">
                <select
                  value={leaveType}
                  onChange={(e) => setLeaveType(e.target.value as typeof leaveType)}
                  className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-2.5 py-2"
                >
                  <option value="Casual">Casual</option>
                  <option value="Sick">Sick</option>
                  <option value="Annual">Annual</option>
                  <option value="Unpaid">Unpaid</option>
                </select>
                <input
                  required
                  type="date"
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                  className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-2"
                />
                <input
                  required
                  type="date"
                  value={endDate}
                  onChange={(e) => setEndDate(e.target.value)}
                  className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-2"
                />
              </div>
              <textarea
                required
                minLength={5}
                rows={2}
                value={leaveReason}
                onChange={(e) => setLeaveReason(e.target.value)}
                placeholder="Reason for leave request..."
                className="w-full rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                Submit Leave Request
              </button>
              {data.leaveRequests.length > 0 && (
                <div className="space-y-1.5 pt-2">
                  {data.leaveRequests.slice(0, 4).map((l) => (
                    <div
                      key={l.leave_id}
                      className="flex items-center justify-between rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-2.5 py-1.5"
                    >
                      <span>
                        {l.leave_type}: {l.start_date} – {l.end_date}
                      </span>
                      <StatusBadge status={l.status} />
                    </div>
                  ))}
                </div>
              )}
            </form>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3">
              <div className="flex items-center gap-2 font-bold text-sm">
                <CheckCircle2 className="h-4 w-4 text-blue-600" />
                Assigned Tasks
              </div>
              {data.tasks.length === 0 ? (
                <EmptyPanel
                  title="No Assigned Internal Tasks"
                  description="Tasks assigned by department managers appear here."
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.tasks.map((tk) => (
                    <div
                      key={tk.staff_task_id}
                      className="flex items-center justify-between rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2.5"
                    >
                      <div>
                        <p className="font-bold">{tk.title}</p>
                        <p className="text-neutral-500 dark:text-neutral-400">
                          Priority: {tk.priority}
                        </p>
                      </div>
                      <select
                        value={tk.status}
                        disabled={busy}
                        onChange={(e) =>
                          void postStaffAction(
                            { action: 'update_task', taskId: tk.staff_task_id, status: e.target.value },
                            'Task updated.'
                          )
                        }
                        className="rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2 py-1"
                      >
                        <option value="Pending">Pending</option>
                        <option value="InProgress">InProgress</option>
                        <option value="Completed">Completed</option>
                      </select>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3">
              <div className="flex items-center gap-2 font-bold text-sm">
                <Megaphone className="h-4 w-4 text-blue-600" />
                Internal Announcements
              </div>
              {data.announcements.length === 0 ? (
                <EmptyPanel
                  title="No Active Notices"
                  description="Company-wide and department notices appear here."
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.announcements.map((ann) => (
                    <div
                      key={ann.announcement_id}
                      className="rounded-xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] p-3 space-y-1"
                    >
                      <div className="flex items-center justify-between">
                        <strong>{ann.title}</strong>
                        <StatusBadge status={ann.priority} />
                      </div>
                      <p className="text-neutral-600 dark:text-neutral-300">{ann.body}</p>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
