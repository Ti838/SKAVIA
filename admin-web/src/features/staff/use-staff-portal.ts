'use client';

import { useCallback, useEffect, useState } from 'react';
import type { StaffSessionContext } from '@/server/auth/staff-session';
import type { EmployeeCategory, StaffPermissionKey } from '@/lib/contracts';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import { usePublicTheme } from '@/features/public-website/components/PublicThemeProvider';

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

const CATEGORY_WORK_AREA_DESC: Record<EmployeeCategory, { en: string; bn: string }> = {
  'Customer Support': {
    en: 'Ticket triage, client communications, and resolution follow-up within assigned permissions.',
    bn: 'অনুমতি অনুযায়ী টিকেট যাচাই, গ্রাহক যোগাযোগ ও সমাধান অনুসরণ।',
  },
  'Finance and Accounts': {
    en: 'Settlement coordination, invoice audit support, and reconciliation tasks.',
    bn: 'পেমেন্ট সেটেলমেন্ট, ইনভয়েস অডিট ও হিসাব সমন্বয় কার্যক্রম।',
  },
  Operations: {
    en: 'Branch dispatch coordination, field readiness checks, and service execution support.',
    bn: 'শাখা ডিসপ্যাচ সমন্বয়, ফিল্ড প্রস্তুতি ও সার্ভিস পরিচালনা সহায়তা।',
  },
  'HR and Recruitment': {
    en: 'Employee directory, recruitment pipeline, leave approvals, and staff onboarding workflows.',
    bn: 'কর্মী ডিরেক্টরি, নিয়োগ প্রক্রিয়া, ছুটি অনুমোদন ও অনবোর্ডিং পরিচালনা।',
  },
  'Technical Support': {
    en: 'Technical diagnostics, specialist tooling verification, and issue escalation.',
    bn: 'টেকনিক্যাল ডায়াগনস্টিকস, টুলিং যাচাই ও সমস্যা সমাধান সহায়তা।',
  },
  Marketing: {
    en: 'Public awareness campaigns, partner outreach, and brand coordination tasks.',
    bn: 'সচেতনতা ক্যাম্পেইন, পার্টনার যোগাযোগ ও ব্র্যান্ড সমন্বয় কার্যক্রম।',
  },
};

/** What StaffPortalScreen knows and does; the screen itself only lays it out. */
export function useStaffPortal({
  initialTab = 'workspace',
}: {
  initialTab?: 'workspace' | 'hr';
}) {
  const { isBengali, toggleLanguage } = useTranslation();

  const { themeMode, setThemeMode } = usePublicTheme();

  const [data, setData] = useState<StaffPortalPayload | null>(null);

  const [loading, setLoading] = useState(true);

  const [busy, setBusy] = useState(false);

  const [error, setError] = useState<string | null>(null);

  const [notice, setNotice] = useState<string | null>(null);

  const [activeTab, setActiveTab] = useState<'workspace' | 'hr'>(initialTab);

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
        throw new Error(body.error || (isBengali ? 'স্টাফ পোর্টাল লোড করা যায়নি।' : 'Unable to load staff portal.'));
      }
      setData(body);
    } catch (err) {
      setError(err instanceof Error ? err.message : (isBengali ? 'স্টাফ ওয়ার্কস্পেস লোড করা যায়নি।' : 'Unable to load staff workspace.'));
    } finally {
      setLoading(false);
    }
  }, [isBengali]);

  useEffect(() => {
    void loadStaff();
  }, [loadStaff]);

  async function postStaffAction(payload: Record<string, unknown>, successMsg: string): Promise<boolean> {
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
      if (!res.ok) throw new Error(body.error || (isBengali ? 'কাজটি সম্পন্ন হয়নি।' : 'Action failed.'));
      setNotice(successMsg);
      await loadStaff();
      return true;
    } catch (err) {
      setError(err instanceof Error ? err.message : (isBengali ? 'কাজটি সম্পন্ন হয়নি।' : 'Action failed.'));
      return false;
    } finally {
      setBusy(false);
    }
  }

  const permissionKeys: StaffPermissionKey[] = data?.profile.permissionKeys ?? [];

  const hasHrAccess = permissionKeys.includes('hr.directory.view');

  const effectiveTab = activeTab === 'hr' && hasHrAccess ? 'hr' : 'workspace';

  const categoryKey = (data?.profile.employeeCategory ?? 'Operations') as EmployeeCategory;

  const categoryInfo = CATEGORY_WORK_AREA_DESC[categoryKey] ?? CATEGORY_WORK_AREA_DESC.Operations;

  return {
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
  };
}
