import type { StaffPermissionKey } from '@/lib/contracts';

export interface DepartmentItem {
  department_id: string;
  code: string;
  name: string;
  description: string | null;
  head_user_id: string | null;
  is_active: boolean;
  created_at: string;
}

export interface JobPostingItem {
  posting_id: string;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  title: string;
  employment_type: string;
  location: string;
  description: string;
  requirements: string | null;
  status: string;
  created_at: string;
}

export interface JobApplicationItem {
  application_id: string;
  posting_id: string;
  posting_title: string;
  applicant_name: string;
  applicant_email: string;
  applicant_phone: string | null;
  resume_url: string | null;
  cover_note: string | null;
  stage: string;
  review_notes: string | null;
  created_at: string;
}

export interface StaffInvitationItem {
  invitation_id: string;
  application_id: string | null;
  full_name: string;
  email: string;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  designation: string;
  staff_role: string;
  employee_category: string;
  permission_keys: StaffPermissionKey[];
  employment_type: string;
  status: string;
  delivery_status: string;
  delivery_error: string | null;
  expires_at: string;
  sent_at: string | null;
  activated_at: string | null;
  created_at: string;
  invited_by?: string | null;
}

export interface StaffProfileItem {
  staff_id: string;
  user_id: string;
  employee_code: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  designation: string;
  staff_role: string;
  employee_category: string;
  permission_keys: StaffPermissionKey[];
  employment_type: string;
  employment_status: string;
  joined_at: string;
  terminated_at: string | null;
  termination_reason: string | null;
}

export interface StaffLeaveItem {
  leave_id: string;
  staff_id: string;
  employee_code: string;
  staff_name: string;
  leave_type: string;
  start_date: string;
  end_date: string;
  reason: string;
  status: string;
  decision_notes: string | null;
  created_at: string;
}

export interface HrOverviewSnapshot {
  departments: DepartmentItem[];
  postings: JobPostingItem[];
  applications: JobApplicationItem[];
  invitations: StaffInvitationItem[];
  staff: StaffProfileItem[];
  leaveRequests: StaffLeaveItem[];
  attendance: Array<{
    attendance_id: string;
    staff_id: string;
    employee_code: string;
    staff_name: string;
    work_date: string;
    check_in_at: string;
    check_out_at: string | null;
    status: string;
    notes: string | null;
  }>;
  schedules: Array<{
    schedule_id: string;
    staff_id: string;
    shift_date: string;
    start_time: string;
    end_time: string;
    location: string;
    notes: string | null;
  }>;
  announcements: Array<{
    announcement_id: string;
    title: string;
    body: string;
    department_id: string | null;
    priority: string;
    is_active: boolean;
    created_at: string;
  }>;
}
