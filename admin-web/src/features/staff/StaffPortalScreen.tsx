'use client';

import {
  Briefcase,
  Calendar,
  CalendarDays,
  CheckCircle2,
  Clock,
  LogOut,
  Megaphone,
  RefreshCw,
  ShieldCheck,
} from 'lucide-react';
import { EmptyPanel, ErrorPanel, LoadingPanel } from '@/components/ui/StatePanels';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { VercelThemeToggle } from '@/components/theme/VercelThemeToggle';
import HrPortalScreen from '@/features/hr/HrPortalScreen';
import { useStaffPortal } from './use-staff-portal';

export default function StaffPortalScreen({
  initialTab = 'workspace',
}: {
  initialTab?: 'workspace' | 'hr';
}) {
  const {
    isBengali,
    toggleLanguage,
    themeMode,
    setThemeMode,
    data,
    loading,
    busy,
    error,
    notice,
    setActiveTab,
    leaveType,
    setLeaveType,
    startDate,
    setStartDate,
    endDate,
    setEndDate,
    leaveReason,
    setLeaveReason,
    loadStaff,
    postStaffAction,
    permissionKeys,
    hasHrAccess,
    effectiveTab,
    categoryInfo,
  } = useStaffPortal({ initialTab });

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <span className="font-mono-code text-xs font-bold px-2.5 py-0.5 rounded-full bg-blue-500/10 text-[var(--brand-primary)]">
              {data?.profile.employeeCode || 'SKV-STF'}
            </span>
            {data && (
              <span className="font-mono-code text-xs font-semibold px-2.5 py-0.5 rounded-full bg-teal-500/10 text-teal-700 dark:text-teal-300 border border-teal-500/20">
                {data.profile.employeeCategory}
              </span>
            )}
          </div>
          <h1 className="font-heading text-3xl font-extrabold tracking-tight mt-2">
            {isBengali ? 'স্টাফ পোর্টাল' : 'Staff portal'}
          </h1>
          {data && (
            <p className="text-xs text-neutral-500 dark:text-neutral-400 mt-0.5">
              {data.profile.fullName} &middot; {data.profile.designation} ({data.profile.staffRole}) &middot;{' '}
              {data.profile.departmentName || (isBengali ? 'কর্পোরেট অপারেশনস' : 'Corporate Operations')}
            </p>
          )}
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <VercelThemeToggle
            themeMode={themeMode}
            onSelectTheme={setThemeMode}
            labels={{
              system: isBengali ? 'সিস্টেম' : 'System',
              light: isBengali ? 'লাইট' : 'Light',
              dark: isBengali ? 'ডার্ক' : 'Dark',
            }}
            compact
          />
          <button
            type="button"
            onClick={toggleLanguage}
            aria-label={isBengali ? 'Switch language to English' : 'Switch language to Bengali'}
            className="rounded-full border border-[var(--border-subtle)] px-2.5 py-1.5 text-xs font-semibold"
          >
            {isBengali ? 'EN' : 'বাংলা'}
          </button>
          <button
            type="button"
            onClick={() => void loadStaff()}
            disabled={loading || busy}
            className="inline-flex items-center gap-1.5 rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
          >
            <RefreshCw className="h-3.5 w-3.5" />
            {isBengali ? 'রিফ্রেশ' : 'Refresh'}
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
            {isBengali ? 'সাইন আউট' : 'Sign Out'}
          </button>
        </div>
      </div>

      {data && (
        <div className="rounded-2xl border border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
          <div className="space-y-1">
            <div className="flex items-center gap-2 text-xs font-bold">
              <Briefcase className="h-4 w-4 text-blue-600" />
              <span>
                {isBengali ? 'কর্মক্ষেত্রের ধরন:' : 'Work Area:'} {data.profile.employeeCategory}
              </span>
            </div>
            <p className="text-xs text-neutral-500 dark:text-neutral-400">
              {isBengali ? categoryInfo.bn : categoryInfo.en}
            </p>
            <div className="flex flex-wrap items-center gap-1.5 pt-1">
              <ShieldCheck className="h-3.5 w-3.5 text-emerald-600 shrink-0" />
              {permissionKeys.map((perm) => (
                <span
                  key={perm}
                  className="font-mono-code text-[11px] rounded-md border border-[var(--border-subtle)] bg-[var(--bg-surface-subtle)] px-2 py-0.5"
                >
                  {perm}
                </span>
              ))}
            </div>
          </div>

          {hasHrAccess && (
            <div className="inline-flex rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface-subtle)] p-1 shrink-0 self-start sm:self-center">
              <button
                type="button"
                onClick={() => setActiveTab('workspace')}
                className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                  effectiveTab === 'workspace'
                    ? 'bg-white dark:bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-xs'
                    : 'text-[var(--text-secondary)]'
                }`}
              >
                {isBengali ? 'আমার ওয়ার্কস্পেস' : 'My Workspace'}
              </button>
              <button
                type="button"
                onClick={() => setActiveTab('hr')}
                className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                  effectiveTab === 'hr'
                    ? 'bg-white dark:bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-xs'
                    : 'text-[var(--text-secondary)]'
                }`}
              >
                {isBengali ? 'এইচআর ও নিয়োগ' : 'HR & Recruitment'}
              </button>
            </div>
          )}
        </div>
      )}

      {error && <ErrorPanel message={error} onRetry={() => void loadStaff()} />}
      {notice && (
        <div className="rounded-2xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-xs text-emerald-700 dark:text-emerald-300">
          {notice}
        </div>
      )}

      {loading || !data ? (
        <LoadingPanel label={isBengali ? 'উপস্থিতি, ছুটি, কাজ ও নোটিশ লোড হচ্ছে...' : 'Loading staff attendance, leave, tasks, and notices...'} />
      ) : effectiveTab === 'hr' ? (
        <HrPortalScreen
          actorLabel={data.profile.employeeCategory}
          canInviteStaff={false}
          canManageDepartments={permissionKeys.includes('hr.staff.manage')}
          canManageRecruitment={permissionKeys.includes('hr.recruitment.manage')}
          canManageLeave={permissionKeys.includes('hr.leave.manage')}
          canOffboardStaff={permissionKeys.includes('hr.staff.manage')}
          canManageStaffPermissions={permissionKeys.includes('hr.staff.manage')}
          staffPermissionKeys={permissionKeys}
          branchManager={false}
          assignedBranchId={data.profile.branchId}
          embedded
        />
      ) : (
        <div className="space-y-6">
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2 font-bold text-sm">
                  <Clock className="h-4 w-4 text-blue-600" />
                  {isBengali ? 'দৈনিক উপস্থিতি' : 'Daily Attendance'}
                </div>
                <div className="flex gap-2">
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() =>
                      void postStaffAction(
                        { action: 'check_in', status: 'Present' },
                        isBengali ? 'আজকের উপস্থিতি নথিভুক্ত হয়েছে।' : 'Checked in for today.'
                      )
                    }
                    className="rounded-lg bg-emerald-600 text-white px-3 py-1.5 text-xs font-semibold"
                  >
                    {isBengali ? 'চেক ইন' : 'Check In'}
                  </button>
                  <button
                    type="button"
                    disabled={busy}
                    onClick={() =>
                      void postStaffAction(
                        { action: 'check_out' },
                        isBengali ? 'আজকের চেক-আউট নথিভুক্ত হয়েছে।' : 'Checked out for today.'
                      )
                    }
                    className="rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-1.5 text-xs font-semibold"
                  >
                    {isBengali ? 'চেক আউট' : 'Check Out'}
                  </button>
                </div>
              </div>
              {data.attendance.length === 0 ? (
                <EmptyPanel
                  title={isBengali ? 'এখনও উপস্থিতির তথ্য নেই' : 'No Attendance Entries Yet'}
                  description={isBengali ? 'আপনার দৈনিক চেক-ইন ও চেক-আউট এখানে দেখা যাবে।' : 'Your daily check-ins and check-outs will appear here.'}
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.attendance.slice(0, 7).map((a) => (
                    <div
                      key={a.attendance_id}
                      className="flex items-center justify-between rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2"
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
                  isBengali ? 'ছুটির আবেদন এইচআর অনুমোদনের জন্য পাঠানো হয়েছে।' : 'Leave request submitted for HR approval.'
                ).then((saved) => {
                  if (!saved) return;
                  setStartDate('');
                  setEndDate('');
                  setLeaveReason('');
                });
              }}
              className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3 text-xs"
            >
              <div className="flex items-center gap-2 font-bold text-sm">
                <Calendar className="h-4 w-4 text-blue-600" />
                {isBengali ? 'ছুটির আবেদন করুন' : 'Request Leave'}
              </div>
              <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
                <select
                  value={leaveType}
                  onChange={(e) => setLeaveType(e.target.value as typeof leaveType)}
                  aria-label={isBengali ? 'ছুটির ধরন' : 'Leave type'}
                  className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] px-2.5 py-2"
                >
                  <option value="Casual">{isBengali ? 'নৈমিত্তিক' : 'Casual'}</option>
                  <option value="Sick">{isBengali ? 'অসুস্থতা' : 'Sick'}</option>
                  <option value="Annual">{isBengali ? 'বার্ষিক' : 'Annual'}</option>
                  <option value="Unpaid">{isBengali ? 'বিনা বেতনে' : 'Unpaid'}</option>
                </select>
                <input
                  required
                  type="date"
                  aria-label={isBengali ? 'ছুটির শুরুর তারিখ' : 'Leave start date'}
                  value={startDate}
                  onChange={(e) => setStartDate(e.target.value)}
                  className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-2"
                />
                <input
                  required
                  type="date"
                  min={startDate || undefined}
                  aria-label={isBengali ? 'ছুটির শেষ তারিখ' : 'Leave end date'}
                  value={endDate}
                  onChange={(e) => setEndDate(e.target.value)}
                  className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2.5 py-2"
                />
              </div>
              <textarea
                required
                minLength={5}
                aria-label={isBengali ? 'ছুটির কারণ' : 'Reason for leave request'}
                rows={2}
                value={leaveReason}
                onChange={(e) => setLeaveReason(e.target.value)}
                placeholder={isBengali ? 'ছুটির কারণ লিখুন...' : 'Reason for leave request...'}
                className="w-full rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-3 py-2"
              />
              <button
                type="submit"
                disabled={busy}
                className="rounded-xl bg-blue-600 text-white px-4 py-2 font-semibold disabled:opacity-50"
              >
                {isBengali ? 'ছুটির আবেদন জমা দিন' : 'Submit Leave Request'}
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

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3">
              <div className="flex items-center gap-2 font-bold text-sm">
                <CheckCircle2 className="h-4 w-4 text-blue-600" />
                {isBengali ? 'নির্ধারিত কাজ' : 'Assigned Tasks'}
              </div>
              {data.tasks.length === 0 ? (
                <EmptyPanel
                  title={isBengali ? 'কোনো অভ্যন্তরীণ কাজ নির্ধারিত নেই' : 'No Assigned Internal Tasks'}
                  description={isBengali ? 'বিভাগীয় ব্যবস্থাপকের নির্ধারিত কাজ এখানে দেখা যাবে।' : 'Tasks assigned by department managers appear here.'}
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.tasks.map((tk) => (
                    <div
                      key={tk.staff_task_id}
                      className="flex items-center justify-between gap-2 rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2.5"
                    >
                      <div className="min-w-0">
                        <p className="font-bold truncate">{tk.title}</p>
                        <p className="text-neutral-500 dark:text-neutral-400">
                          {isBengali ? 'অগ্রাধিকার:' : 'Priority:'} {tk.priority}
                        </p>
                      </div>
                      <select
                        value={tk.status}
                        disabled={busy}
                        onChange={(e) =>
                          void postStaffAction(
                            { action: 'update_task', taskId: tk.staff_task_id, status: e.target.value },
                            isBengali ? 'কাজ আপডেট হয়েছে।' : 'Task updated.'
                          )
                        }
                        className="rounded-lg border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-transparent px-2 py-1"
                      >
                        <option value="Pending">{isBengali ? 'অপেক্ষমাণ' : 'Pending'}</option>
                        <option value="InProgress">{isBengali ? 'চলমান' : 'InProgress'}</option>
                        <option value="Completed">{isBengali ? 'সম্পন্ন' : 'Completed'}</option>
                      </select>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3">
              <div className="flex items-center gap-2 font-bold text-sm">
                <CalendarDays className="h-4 w-4 text-blue-600" />
                {isBengali ? 'নির্ধারিত শিফট ও সময়সূচি' : 'Shift Schedules'}
              </div>
              {data.schedules.length === 0 ? (
                <EmptyPanel
                  title={isBengali ? 'কোনো শিফট নির্ধারিত নেই' : 'No Scheduled Shifts'}
                  description={isBengali ? 'নির্ধারিত ডিউটি ও শিফটের সময় এখানে দেখা যাবে।' : 'Assigned shifts and duty locations appear here.'}
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.schedules.slice(0, 7).map((sch) => (
                    <div
                      key={sch.schedule_id}
                      className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] px-3 py-2 space-y-0.5"
                    >
                      <div className="flex items-center justify-between font-semibold">
                        <span>{sch.shift_date}</span>
                        <span className="font-mono-code text-[11px] text-[var(--brand-primary)]">
                          {sch.start_time.slice(0, 5)} – {sch.end_time.slice(0, 5)}
                        </span>
                      </div>
                      <p className="text-neutral-500 dark:text-neutral-400">{sch.location}</p>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 space-y-3">
              <div className="flex items-center gap-2 font-bold text-sm">
                <Megaphone className="h-4 w-4 text-blue-600" />
                {isBengali ? 'অভ্যন্তরীণ ঘোষণা' : 'Internal Announcements'}
              </div>
              {data.announcements.length === 0 ? (
                <EmptyPanel
                  title={isBengali ? 'কোনো সক্রিয় নোটিশ নেই' : 'No Active Notices'}
                  description={isBengali ? 'কোম্পানি ও বিভাগের নোটিশ এখানে দেখা যাবে।' : 'Company-wide and department notices appear here.'}
                />
              ) : (
                <div className="space-y-2 text-xs">
                  {data.announcements.map((ann) => (
                    <div
                      key={ann.announcement_id}
                      className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] p-3 space-y-1"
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
