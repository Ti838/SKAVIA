import { generateSecureToken, hashToken } from '@/server/auth/crypto-tokens';
import { mustSucceed, userStatusFor } from '../must-succeed';
import {
  sendRecruitmentUpdateEmail,
  sendStaffInvitationEmail,
} from '@/server/services/email';
import type { EmployeeCategory, StaffPermissionKey } from '@/lib/contracts';
import { STAFF_PERMISSION_KEYS } from '@/lib/contracts';
import type {
  DepartmentItem,
  HrOverviewSnapshot,
  JobApplicationItem,
  JobPostingItem,
  StaffInvitationItem,
  StaffLeaveItem,
  StaffProfileItem,
} from '../repository';
import { firstJoined, type StoreDbClient } from './base';

export class SupabaseHrStore {
  constructor(private readonly db: StoreDbClient) {}

  async getHrOverview(): Promise<HrOverviewSnapshot> {
    const [
      deptRes,
      postRes,
      appRes,
      invRes,
      staffRes,
      staffPermissionRes,
      leaveRes,
      attRes,
      schedRes,
      annRes,
    ] = await Promise.all([
      this.db
        .from('departments')
        .select('department_id, code, name, description, head_user_id, is_active, created_at')
        .order('name', { ascending: true }),
      this.db
        .from('job_postings')
        .select(
          'posting_id, department_id, branch_id, title, employment_type, location, description, requirements, status, created_at, departments(name)'
        )
        .order('created_at', { ascending: false })
        .limit(100),
      this.db
        .from('job_applications')
        .select(
          'application_id, posting_id, applicant_name, applicant_email, applicant_phone, resume_url, cover_note, stage, review_notes, created_at, job_postings(title)'
        )
        .order('created_at', { ascending: false })
        .limit(200),
      this.db
        .from('staff_invitations')
        .select(
          'invitation_id, application_id, full_name, email, department_id, branch_id, designation, staff_role, employee_category, permission_keys, employment_type, status, delivery_status, delivery_error, expires_at, sent_at, opened_at, activated_at, revoked_at, created_at, invited_by, departments(name)'
        )
        .order('created_at', { ascending: false })
        .limit(150),
      this.db
        .from('staff_profiles')
        .select(
          'staff_id, user_id, employee_code, department_id, branch_id, designation, staff_role, employee_category, employment_type, employment_status, joined_at, terminated_at, termination_reason, departments(name), users!staff_profiles_user_id_fkey(full_name, email, phone)'
        )
        .order('created_at', { ascending: false })
        .limit(200),
      this.db
        .from('staff_permission_assignments')
        .select('staff_id, permission_key')
        .is('revoked_at', null)
        .limit(5000),
      this.db
        .from('staff_leave_requests')
        .select(
          'leave_id, staff_id, leave_type, start_date, end_date, reason, status, decision_notes, decided_at, created_at, staff_profiles(employee_code, users!staff_profiles_user_id_fkey(full_name))'
        )
        .order('created_at', { ascending: false })
        .limit(150),
      this.db
        .from('staff_attendance')
        .select(
          'attendance_id, staff_id, work_date, check_in_at, check_out_at, status, notes, staff_profiles(employee_code, users!staff_profiles_user_id_fkey(full_name))'
        )
        .order('work_date', { ascending: false })
        .limit(200),
      this.db
        .from('staff_schedules')
        .select('schedule_id, staff_id, shift_date, start_time, end_time, location, notes')
        .order('shift_date', { ascending: false })
        .limit(150),
      this.db
        .from('internal_announcements')
        .select('announcement_id, title, body, department_id, priority, is_active, created_at')
        .order('created_at', { ascending: false })
        .limit(50),
    ]);

    const nowMs = Date.now();
    const staffPermissions = new Map<string, StaffPermissionKey[]>();
    for (const row of staffPermissionRes.data ?? []) {
      const permissionKey = String(row.permission_key);
      if (!(STAFF_PERMISSION_KEYS as readonly string[]).includes(permissionKey)) continue;
      const existing = staffPermissions.get(String(row.staff_id)) ?? [];
      existing.push(permissionKey as StaffPermissionKey);
      staffPermissions.set(String(row.staff_id), existing);
    }

    return {
      departments: (deptRes.data ?? []) as DepartmentItem[],
      postings: (postRes.data ?? []).map((p) => {
        const d = firstJoined(p.departments) as { name?: string } | null;
        return {
          posting_id: String(p.posting_id),
          department_id: p.department_id ? String(p.department_id) : null,
          department_name: d?.name ?? null,
          branch_id: p.branch_id ? String(p.branch_id) : null,
          title: String(p.title),
          employment_type: String(p.employment_type),
          location: String(p.location),
          description: String(p.description),
          requirements: p.requirements ? String(p.requirements) : null,
          status: String(p.status),
          created_at: String(p.created_at),
        };
      }),
      applications: (appRes.data ?? []).map((a) => {
        const jp = firstJoined(a.job_postings) as { title?: string } | null;
        return {
          application_id: String(a.application_id),
          posting_id: String(a.posting_id),
          posting_title: jp?.title ?? 'Role',
          applicant_name: String(a.applicant_name),
          applicant_email: String(a.applicant_email),
          applicant_phone: a.applicant_phone ? String(a.applicant_phone) : null,
          resume_url: a.resume_url ? String(a.resume_url) : null,
          cover_note: a.cover_note ? String(a.cover_note) : null,
          stage: String(a.stage),
          review_notes: a.review_notes ? String(a.review_notes) : null,
          created_at: String(a.created_at),
        };
      }),
      invitations: (invRes.data ?? []).map((inv) => {
        const d = firstJoined(inv.departments) as { name?: string } | null;
        const st = String(inv.status);
        const expired =
          ['Draft', 'Invited', 'Delivered', 'Opened'].includes(st) &&
          new Date(String(inv.expires_at)).getTime() <= nowMs;
        return {
          invitation_id: String(inv.invitation_id),
          application_id: inv.application_id ? String(inv.application_id) : null,
          full_name: String(inv.full_name),
          email: String(inv.email),
          department_id: inv.department_id ? String(inv.department_id) : null,
          department_name: d?.name ?? null,
          branch_id: inv.branch_id ? String(inv.branch_id) : null,
          designation: String(inv.designation),
          staff_role: String(inv.staff_role),
          employee_category: String(inv.employee_category),
          permission_keys: Array.isArray(inv.permission_keys)
            ? (inv.permission_keys as string[]).filter(
                (key): key is StaffPermissionKey =>
                  (STAFF_PERMISSION_KEYS as readonly string[]).includes(key)
              )
            : [],
          employment_type: String(inv.employment_type),
          status: expired ? 'Expired' : st,
          delivery_status: String(inv.delivery_status),
          delivery_error: inv.delivery_error ? String(inv.delivery_error) : null,
          expires_at: String(inv.expires_at),
          sent_at: inv.sent_at ? String(inv.sent_at) : null,
          activated_at: inv.activated_at ? String(inv.activated_at) : null,
          created_at: String(inv.created_at),
          invited_by: inv.invited_by ? String(inv.invited_by) : null,
        };
      }),
      staff: (staffRes.data ?? []).map((s) => {
        const d = firstJoined(s.departments) as { name?: string } | null;
        const u = firstJoined(s.users) as {
          full_name?: string;
          email?: string | null;
          phone?: string | null;
        } | null;
        return {
          staff_id: String(s.staff_id),
          user_id: String(s.user_id),
          employee_code: String(s.employee_code),
          full_name: u?.full_name ?? 'SKAVIA Staff',
          email: u?.email ?? null,
          phone: u?.phone ?? null,
          department_id: s.department_id ? String(s.department_id) : null,
          department_name: d?.name ?? null,
          branch_id: s.branch_id ? String(s.branch_id) : null,
          designation: String(s.designation),
          staff_role: String(s.staff_role),
          employee_category: String(s.employee_category),
          permission_keys: staffPermissions.get(String(s.staff_id)) ?? [],
          employment_type: String(s.employment_type),
          employment_status: String(s.employment_status),
          joined_at: String(s.joined_at),
          terminated_at: s.terminated_at ? String(s.terminated_at) : null,
          termination_reason: s.termination_reason ? String(s.termination_reason) : null,
        };
      }),
      leaveRequests: (leaveRes.data ?? []).map((l) => {
        const sp = firstJoined(l.staff_profiles) as {
          employee_code?: string;
          users?: { full_name?: string } | Array<{ full_name?: string }>;
        } | null;
        const su = sp?.users ? (Array.isArray(sp.users) ? sp.users[0] : sp.users) : null;
        return {
          leave_id: String(l.leave_id),
          staff_id: String(l.staff_id),
          employee_code: sp?.employee_code ?? '',
          staff_name: su?.full_name ?? 'Staff',
          leave_type: String(l.leave_type),
          start_date: String(l.start_date),
          end_date: String(l.end_date),
          reason: String(l.reason),
          status: String(l.status),
          decision_notes: l.decision_notes ? String(l.decision_notes) : null,
          created_at: String(l.created_at),
        };
      }),
      attendance: (attRes.data ?? []).map((a) => {
        const sp = firstJoined(a.staff_profiles) as {
          employee_code?: string;
          users?: { full_name?: string } | Array<{ full_name?: string }>;
        } | null;
        const su = sp?.users ? (Array.isArray(sp.users) ? sp.users[0] : sp.users) : null;
        return {
          attendance_id: String(a.attendance_id),
          staff_id: String(a.staff_id),
          employee_code: sp?.employee_code ?? '',
          staff_name: su?.full_name ?? 'Staff',
          work_date: String(a.work_date),
          check_in_at: String(a.check_in_at),
          check_out_at: a.check_out_at ? String(a.check_out_at) : null,
          status: String(a.status),
          notes: a.notes ? String(a.notes) : null,
        };
      }),
      schedules: (schedRes.data ?? []) as HrOverviewSnapshot['schedules'],
      announcements: (annRes.data ?? []) as HrOverviewSnapshot['announcements'],
    };
  }

  async createDepartment(input: {
    code: string;
    name: string;
    description?: string;
  }): Promise<DepartmentItem> {
    const { data, error } = await this.db
      .from('departments')
      .insert({
        code: input.code.trim().toUpperCase(),
        name: input.name.trim(),
        description: input.description?.trim() || null,
      })
      .select('department_id, code, name, description, head_user_id, is_active, created_at')
      .single();
    if (error || !data) throw new Error(`Failed creating department: ${error?.message ?? 'unknown'}`);
    return data as DepartmentItem;
  }

  async createJobPosting(input: {
    departmentId?: string | null;
    branchId?: string | null;
    title: string;
    employmentType: 'FullTime' | 'PartTime' | 'Contract' | 'Intern';
    location: string;
    description: string;
    requirements?: string;
    status: 'Draft' | 'Published' | 'Closed';
    createdBy: string;
  }): Promise<JobPostingItem> {
    const { data, error } = await this.db
      .from('job_postings')
      .insert({
        department_id: input.departmentId ?? null,
        branch_id: input.branchId ?? null,
        title: input.title.trim(),
        employment_type: input.employmentType,
        location: input.location.trim(),
        description: input.description.trim(),
        requirements: input.requirements?.trim() || null,
        status: input.status,
        created_by: input.createdBy,
      })
      .select(
        'posting_id, department_id, branch_id, title, employment_type, location, description, requirements, status, created_at'
      )
      .single();
    if (error || !data) throw new Error(`Failed creating job posting: ${error?.message ?? 'unknown'}`);
    return { ...(data as JobPostingItem), department_name: null };
  }

  async updateJobApplicationStage(input: {
    applicationId: string;
    stage: 'Applied' | 'Shortlisted' | 'Interview' | 'Offered' | 'Hired' | 'Rejected';
    reviewNotes?: string;
    actorUserId: string;
  }): Promise<JobApplicationItem> {
    const { data, error } = await this.db
      .from('job_applications')
      .update({
        stage: input.stage,
        review_notes: input.reviewNotes?.trim() || null,
        reviewed_by: input.actorUserId,
        updated_at: new Date().toISOString(),
      })
      .eq('application_id', input.applicationId)
      .select(
        'application_id, posting_id, applicant_name, applicant_email, applicant_phone, resume_url, cover_note, stage, review_notes, created_at, job_postings(title)'
      )
      .single();
    if (error || !data) throw new Error(`Failed updating application: ${error?.message ?? 'unknown'}`);

    const jp = firstJoined(data.job_postings) as { title?: string } | null;
    try {
      await sendRecruitmentUpdateEmail({
        to: String(data.applicant_email),
        applicantName: String(data.applicant_name),
        jobTitle: jp?.title ?? 'SKAVIA Opportunity',
        status: input.stage,
        message:
          input.reviewNotes?.trim() ||
          `Your application status is now ${input.stage}. Thank you for applying to SKAVIA.`,
      });
    } catch {
      // Stage committed cleanly even if mail offline
    }

    return {
      application_id: String(data.application_id),
      posting_id: String(data.posting_id),
      posting_title: jp?.title ?? 'Role',
      applicant_name: String(data.applicant_name),
      applicant_email: String(data.applicant_email),
      applicant_phone: data.applicant_phone ? String(data.applicant_phone) : null,
      resume_url: data.resume_url ? String(data.resume_url) : null,
      cover_note: data.cover_note ? String(data.cover_note) : null,
      stage: String(data.stage),
      review_notes: data.review_notes ? String(data.review_notes) : null,
      created_at: String(data.created_at),
    };
  }

  async createStaffInvitation(input: {
    applicationId?: string | null;
    fullName: string;
    email: string;
    departmentId?: string | null;
    branchId?: string | null;
    designation: string;
    employeeCategory: EmployeeCategory;
    permissionKeys: StaffPermissionKey[];
    staffRole: 'Staff' | 'HR Manager' | 'Support Agent' | 'Finance Officer' | 'Operations Coordinator' | 'Team Leader';
    employmentType: 'FullTime' | 'PartTime' | 'Contract' | 'Intern';
    expiresInHours: number;
    invitedBy: string;
    invitedByName: string;
    activationOrigin: string;
  }): Promise<{ invitation: StaffInvitationItem; emailStatus: string; manualActivationUrl?: string }> {
    const email = input.email.trim().toLowerCase();
    const { data: dupInv } = await this.db
      .from('staff_invitations')
      .select('invitation_id, status')
      .ilike('email', email)
      .in('status', ['Draft', 'Invited', 'Delivered', 'Opened'])
      .gt('expires_at', new Date().toISOString())
      .maybeSingle();

    if (dupInv) {
      throw new Error(`An active staff onboarding invitation already exists for ${email}.`);
    }

    let departmentName = 'SKAVIA Corporate';
    if (input.departmentId) {
      const { data: dept } = await this.db
        .from('departments')
        .select('department_id, name')
        .eq('department_id', input.departmentId)
        .maybeSingle();
      if (!dept) throw new Error('Selected department does not exist.');
      departmentName = String(dept.name);
    }

    const rawToken = generateSecureToken();
    const tokenHash = hashToken(rawToken);
    const expiresAt = new Date(Date.now() + input.expiresInHours * 3_600_000).toISOString();

    const { data: created, error } = await this.db
      .from('staff_invitations')
      .insert({
        application_id: input.applicationId ?? null,
        full_name: input.fullName.trim(),
        email,
        department_id: input.departmentId ?? null,
        branch_id: input.branchId ?? null,
        designation: input.designation.trim(),
        staff_role: input.staffRole,
        employee_category: input.employeeCategory,
        permission_keys: input.permissionKeys,
        employment_type: input.employmentType,
        token_hash: tokenHash,
        status: 'Invited',
        delivery_status: 'Pending',
        expires_at: expiresAt,
        invited_by: input.invitedBy,
      })
      .select(
        'invitation_id, application_id, full_name, email, department_id, branch_id, designation, staff_role, employee_category, permission_keys, employment_type, status, delivery_status, delivery_error, expires_at, sent_at, activated_at, created_at'
      )
      .single();

    if (error || !created) {
      throw new Error(`Failed creating staff invitation: ${error?.message ?? 'unknown'}`);
    }

    const activationUrl = `${input.activationOrigin}/staff-activate?token=${encodeURIComponent(rawToken)}`;
    const emailResult = await sendStaffInvitationEmail({
      to: email,
      fullName: input.fullName.trim(),
      departmentName,
      designation: input.designation.trim(),
      roleName: input.staffRole,
      activationUrl,
      expiresAt,
      invitedByName: input.invitedByName,
      idempotencyKey: `staff-invite:${created.invitation_id}`,
    });

    await this.db
      .from('staff_invitations')
      .update({
        status: emailResult.status === 'Sent' ? 'Delivered' : 'Invited',
        delivery_status: emailResult.status,
        delivery_error: emailResult.error ?? null,
        sent_at: emailResult.status === 'Sent' ? new Date().toISOString() : null,
      })
      .eq('invitation_id', created.invitation_id);

    return {
      invitation: {
        ...(created as StaffInvitationItem),
        department_name: departmentName,
        status: emailResult.status === 'Sent' ? 'Delivered' : 'Invited',
        delivery_status: emailResult.status,
        delivery_error: emailResult.error ?? null,
      },
      emailStatus: emailResult.status,
      manualActivationUrl: emailResult.status !== 'Sent' ? activationUrl : undefined,
    };
  }

  /** Only an invitation that has not been used can be revoked. */
  async revokeStaffInvitation(invitationId: string): Promise<boolean> {
    const now = new Date().toISOString();
    const { data, error } = await this.db
      .from('staff_invitations')
      .update({ status: 'Revoked', revoked_at: now, updated_at: now })
      .eq('invitation_id', invitationId)
      .in('status', ['Draft', 'Invited', 'Delivered', 'Opened'])
      .select('invitation_id');
    if (error) throw new Error(`Failed revoking staff invitation: ${error.message}`);
    return (data ?? []).length > 0;
  }

  async replaceStaffPermissions(input: {
    staffId: string;
    permissionKeys: StaffPermissionKey[];
    actorUserId: string;
    reason: string;
  }): Promise<void> {
    const { error } = await this.db.rpc('replace_staff_permission_assignments', {
      p_staff_id: input.staffId,
      p_permission_keys: input.permissionKeys,
      p_actor_user_id: input.actorUserId,
      p_reason: input.reason.trim(),
    });
    if (error) {
      throw new Error('Failed updating staff permissions: ' + error.message);
    }
  }

  async decideLeaveRequest(input: {
    leaveId: string;
    status: 'Approved' | 'Rejected';
    decisionNotes?: string;
    actorUserId: string;
  }): Promise<StaffLeaveItem> {
    const now = new Date().toISOString();
    const { data, error } = await this.db
      .from('staff_leave_requests')
      .update({
        status: input.status,
        decision_notes: input.decisionNotes?.trim() || null,
        decided_by: input.actorUserId,
        decided_at: now,
      })
      .eq('leave_id', input.leaveId)
      .select(
        'leave_id, staff_id, leave_type, start_date, end_date, reason, status, decision_notes, created_at, staff_profiles(employee_code, users!staff_profiles_user_id_fkey(full_name))'
      )
      .single();
    if (error || !data) throw new Error(`Failed deciding leave request: ${error?.message ?? 'unknown'}`);
    const sp = firstJoined(data.staff_profiles) as {
      employee_code?: string;
      users?: { full_name?: string } | Array<{ full_name?: string }>;
    } | null;
    const su = sp?.users ? (Array.isArray(sp.users) ? sp.users[0] : sp.users) : null;
    return {
      leave_id: String(data.leave_id),
      staff_id: String(data.staff_id),
      employee_code: sp?.employee_code ?? '',
      staff_name: su?.full_name ?? 'Staff',
      leave_type: String(data.leave_type),
      start_date: String(data.start_date),
      end_date: String(data.end_date),
      reason: String(data.reason),
      status: String(data.status),
      decision_notes: data.decision_notes ? String(data.decision_notes) : null,
      created_at: String(data.created_at),
    };
  }

  async offboardStaff(input: {
    staffId: string;
    reason: string;
    actorUserId: string;
  }): Promise<StaffProfileItem> {
    const now = new Date().toISOString();
    const { data: staff, error: readErr } = await this.db
      .from('staff_profiles')
      .select('staff_id, user_id')
      .eq('staff_id', input.staffId)
      .maybeSingle();
    if (readErr || !staff) throw new Error('Staff profile not found');

    await Promise.all([
      mustSucceed(this.db
        .from('staff_profiles')
        .update({
          employment_status: 'Terminated',
          terminated_at: now,
          termination_reason: input.reason.trim(),
          updated_at: now,
        })
        .eq('staff_id', input.staffId), 'Could not end the employment record'),
      mustSucceed(this.db
        .from('users')
        .update({
          status: userStatusFor('suspended'),
          account_status: 'suspended',
          updated_at: now,
        })
        .eq('user_id', staff.user_id), 'Could not close the account'),
      mustSucceed(this.db
        .from('user_sessions')
        .update({ is_revoked: true, revoked_at: now })
        .eq('user_id', staff.user_id)
        .is('revoked_at', null), 'Could not sign the person out'),
      this.db.from('audit_logs').insert({
        user_id: input.actorUserId,
        action: 'hr.staff.offboarded',
        entity_type: 'staff_profile',
        entity_id: input.staffId,
        details: { target_user_id: staff.user_id, reason: input.reason.trim() },
      }),
    ]);

    const overview = await this.getHrOverview();
    const found = overview.staff.find((s) => s.staff_id === input.staffId);
    if (!found) throw new Error('Staff profile not found after offboarding');
    return found;
  }
}
