import { createHmac, timingSafeEqual } from 'node:crypto';
import { createClient } from '@supabase/supabase-js';
import { cookies } from 'next/headers';
import { getServerEnvConfig } from '@/server/config/env';
import { AuthorizationError } from './rbac';
import { ADMIN_SESSION_COOKIE, resolveVerifiedAdminSession } from './session';
import { getAdminRepository } from '@/server/db/store-factory';
import type { StaffPermissionKey } from '@/lib/contracts';

export const STAFF_SESSION_COOKIE = 'skavia_staff_session';

export interface StaffSessionContext {
  userId: string;
  staffId: string;
  employeeCode: string;
  fullName: string;
  email: string;
  designation: string;
  staffRole: string;
  employeeCategory: string;
  permissionKeys: StaffPermissionKey[];
  departmentId: string | null;
  departmentName: string | null;
  branchId: string | null;
  employmentStatus: string;
}

interface StaffCookiePayload {
  uid: string;
  sid: string;
  exp: number;
}

function signPayload(b64: string, secret: string): string {
  return createHmac('sha256', `staff:${secret}`).update(b64, 'utf8').digest('base64url');
}

export function issueStaffSessionCookieToken(input: {
  userId: string;
  staffId: string;
  ttlHours?: number;
}): { token: string; expiresAt: Date } {
  const { adminSessionSecret } = getServerEnvConfig();
  const ttlMs = (input.ttlHours ?? 12) * 3_600_000;
  const exp = Date.now() + ttlMs;
  const payload: StaffCookiePayload = { uid: input.userId, sid: input.staffId, exp };
  const b64 = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const sig = signPayload(b64, adminSessionSecret);
  return { token: `${b64}.${sig}`, expiresAt: new Date(exp) };
}

export function verifyStaffSessionToken(token: string): StaffCookiePayload | null {
  if (!token || !token.includes('.')) return null;
  const [b64, sig] = token.split('.');
  if (!b64 || !sig) return null;
  const { adminSessionSecret } = getServerEnvConfig();
  const expected = signPayload(b64, adminSessionSecret);
  const a = Buffer.from(sig, 'utf8');
  const b = Buffer.from(expected, 'utf8');
  if (a.length !== b.length || !timingSafeEqual(a, b)) return null;
  try {
    const parsed = JSON.parse(Buffer.from(b64, 'base64url').toString('utf8')) as StaffCookiePayload;
    if (!parsed.uid || !parsed.sid || !parsed.exp || Date.now() > parsed.exp) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export async function resolveVerifiedStaffSession(): Promise<StaffSessionContext> {
  const cookieStore = await cookies();
  const rawToken = cookieStore.get(STAFF_SESSION_COOKIE)?.value;
  if (!rawToken) {
    throw new AuthorizationError('STAFF_AUTH_REQUIRED', 'Staff portal sign-in required.', 401);
  }
  const parsed = verifyStaffSessionToken(rawToken);
  if (!parsed) {
    throw new AuthorizationError('STAFF_SESSION_INVALID', 'Staff session expired or invalid.', 401);
  }

  const cfg = getServerEnvConfig();
  const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: staff } = await db
    .from('staff_profiles')
    .select(
      'staff_id, user_id, employee_code, department_id, branch_id, designation, staff_role, employee_category, employment_status, departments(name), users!staff_profiles_user_id_fkey(full_name, email, status, account_status)'
    )
    .eq('staff_id', parsed.sid)
    .eq('user_id', parsed.uid)
    .maybeSingle();

  if (!staff) {
    throw new AuthorizationError('STAFF_NOT_FOUND', 'Internal staff profile not found.', 403);
  }

  const userRel = staff.users as
    | { full_name?: string; email?: string; status?: string; account_status?: string }
    | Array<{ full_name?: string; email?: string; status?: string; account_status?: string }>
    | null;
  const userObj = Array.isArray(userRel) ? userRel[0] : userRel;
  if (
    !userObj ||
    userObj.status !== 'Active' ||
    (userObj.account_status && userObj.account_status !== 'active') ||
    staff.employment_status === 'Terminated' ||
    staff.employment_status === 'Suspended'
  ) {
    throw new AuthorizationError(
      'STAFF_INACTIVE',
      'Staff employment is suspended or terminated.',
      403
    );
  }

  const { data: permissionRows, error: permissionError } = await db
    .from('staff_permission_assignments')
    .select('permission_key')
    .eq('staff_id', parsed.sid)
    .is('revoked_at', null);
  if (permissionError) {
    throw new AuthorizationError(
      'STAFF_PERMISSIONS_UNAVAILABLE',
      'Staff permissions could not be verified.',
      503
    );
  }

  const deptRel = staff.departments as { name?: string } | Array<{ name?: string }> | null;
  const deptObj = Array.isArray(deptRel) ? deptRel[0] : deptRel;

  return {
    userId: String(staff.user_id),
    staffId: String(staff.staff_id),
    employeeCode: String(staff.employee_code),
    fullName: String(userObj.full_name || 'SKAVIA Staff'),
    email: String(userObj.email || ''),
    designation: String(staff.designation),
    staffRole: String(staff.staff_role),
    employeeCategory: String(staff.employee_category),
    permissionKeys: (permissionRows ?? []).map(
      (row) => String(row.permission_key) as StaffPermissionKey
    ),
    departmentId: staff.department_id ? String(staff.department_id) : null,
    departmentName: deptObj?.name ?? null,
    branchId: staff.branch_id ? String(staff.branch_id) : null,
    employmentStatus: String(staff.employment_status),
  };
}

export interface HrActorContext {
  userId: string;
  fullName: string;
  roleLabel: string;
  canManage: boolean;
  canInviteStaff: boolean;
  canManageDepartments: boolean;
  canManageRecruitment: boolean;
  canManageLeave: boolean;
  canOffboardStaff: boolean;
  canManageStaffPermissions: boolean;
  portalRole: 'super_admin' | 'company_admin' | 'branch_manager' | 'staff';
  scopeBranchIds: string[] | null;
  stepUpExpiresAt: string | null;
  staffPermissionKeys: StaffPermissionKey[];
}

/** Super Admin and Company Admin may invite staff; a Branch Manager keeps their own-branch invite. */
export function canAdminInviteStaff(admin: {
  isPrimarySuperAdmin: boolean;
  primaryRole: string;
  effectivePermissions: readonly string[];
  assignedBranches: readonly unknown[];
}): boolean {
  if (admin.isPrimarySuperAdmin) return true;
  if (admin.primaryRole === 'Company Admin') return admin.effectivePermissions.includes('hr.manage');
  return (
    admin.primaryRole === 'Branch Manager' &&
    admin.assignedBranches.length === 1 &&
    admin.effectivePermissions.includes('branch.staff.assign')
  );
}

export async function resolveHrActor(requireManage = false): Promise<HrActorContext> {
  const cookieStore = await cookies();
  if (cookieStore.get(ADMIN_SESSION_COOKIE)?.value) {
    try {
      const admin = await resolveVerifiedAdminSession(getAdminRepository());
      const canView =
        admin.isPrimarySuperAdmin || admin.effectivePermissions.includes('hr.view');
      const canManage =
        admin.isPrimarySuperAdmin || admin.effectivePermissions.includes('hr.manage');
      const hasWorkspace = admin.isPrimarySuperAdmin || admin.assignedWorkspaces.includes('hr');
      const isBranchManager = admin.primaryRole === 'Branch Manager';
      const branchIds = admin.assignedBranches.map((branch) => branch.branch_id);
      if (isBranchManager && branchIds.length !== 1) {
        throw new AuthorizationError(
          'BRANCH_MANAGER_SCOPE_INVALID',
          'A Branch Manager must have exactly one active branch assignment.',
          403
        );
      }
      const canInvite = canAdminInviteStaff(admin);
      if (canView && hasWorkspace && (!requireManage || canManage)) {
        return {
          userId: admin.userId,
          fullName: admin.fullName,
          roleLabel: admin.isPrimarySuperAdmin ? 'Primary Super Admin' : admin.primaryRole,
          canManage,
          canInviteStaff: canInvite,
          canManageDepartments: canManage && !isBranchManager,
          canManageRecruitment: canManage && !isBranchManager,
          canManageLeave: canManage,
          canOffboardStaff: canManage,
          canManageStaffPermissions: canManage,
          portalRole: admin.isPrimarySuperAdmin
            ? 'super_admin'
            : isBranchManager
              ? 'branch_manager'
              : 'company_admin',
          scopeBranchIds: isBranchManager ? branchIds : null,
          stepUpExpiresAt: admin.stepUpExpiresAt,
          staffPermissionKeys: [],
        };
      }
      throw new AuthorizationError(
        'HR_ACCESS_DENIED',
        'Admin role lacks HR permissions.',
        403
      );
    } catch (err) {
      if (err instanceof AuthorizationError && err.code === 'HR_ACCESS_DENIED') {
        throw err;
      }
      // Fall through to check staff HR Manager cookie
    }
  }

  const staff = await resolveVerifiedStaffSession();
  if (!staff.permissionKeys.includes('hr.directory.view')) {
    throw new AuthorizationError(
      'HR_ACCESS_DENIED',
      'HR Portal access requires an explicitly assigned HR directory permission.',
      403
    );
  }
  const staffCanManage = staff.permissionKeys.some((permission) =>
    ['hr.recruitment.manage', 'hr.leave.manage', 'hr.staff.manage'].includes(permission)
  );
  if (requireManage && !staffCanManage) {
    throw new AuthorizationError('HR_MANAGE_REQUIRED', 'An explicit HR management permission is required.', 403);
  }
  return {
    userId: staff.userId,
    fullName: staff.fullName,
    roleLabel: staff.departmentName || staff.employeeCategory || 'Staff',
    canManage: staffCanManage,
    canInviteStaff: false,
    canManageDepartments: staff.permissionKeys.includes('hr.staff.manage'),
    canManageRecruitment: staff.permissionKeys.includes('hr.recruitment.manage'),
    canManageLeave: staff.permissionKeys.includes('hr.leave.manage'),
    canOffboardStaff: staff.permissionKeys.includes('hr.staff.manage'),
    canManageStaffPermissions: staff.permissionKeys.includes('hr.staff.manage'),
    portalRole: 'staff',
    scopeBranchIds: staff.branchId ? [staff.branchId] : null,
    stepUpExpiresAt: null,
    staffPermissionKeys: staff.permissionKeys,
  };
}
