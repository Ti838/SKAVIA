'use client';

import { useCallback, useEffect, useState } from 'react';
import type { HrOverviewDto } from '@/lib/types';
import { matchesSearch } from '@/components/ui/ListSearch';
import { AdminApiError, apiFetch } from '@/lib/api-client';
import { type EmployeeCategory, type StaffPermissionKey } from '@/lib/contracts';

/** What HrPortalScreen knows and does; the screen itself only lays it out. */
export function useHrPortal() {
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

  return {
    data,
    loading,
    busy,
    error,
    notice,
    staffQuery,
    setStaffQuery,
    applicantQuery,
    setApplicantQuery,
    deptCode,
    setDeptCode,
    deptName,
    setDeptName,
    jobTitle,
    setJobTitle,
    jobDeptId,
    setJobDeptId,
    jobDesc,
    setJobDesc,
    inviteName,
    setInviteName,
    inviteEmail,
    setInviteEmail,
    inviteDeptId,
    setInviteDeptId,
    inviteDesignation,
    setInviteDesignation,
    inviteCategory,
    setInviteCategory,
    invitePermissionKeys,
    setInvitePermissionKeys,
    inviteRole,
    setInviteRole,
    loadOverview,
    postHrAction,
    visibleStaff,
    visibleApplications,
  };
}
