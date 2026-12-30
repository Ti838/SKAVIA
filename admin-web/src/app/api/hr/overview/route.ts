import { NextResponse } from 'next/server';
import { z } from 'zod';
import { EMPLOYEE_CATEGORIES, STAFF_PERMISSION_KEYS } from '@/lib/contracts';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveHrActor } from '@/server/auth/staff-session';
import { assertMayChangeAccount } from '@/server/auth/protected-accounts';
import { getAdminRepository } from '@/server/db/store-factory';
import type { HrOverviewSnapshot } from '@/server/db/repository';
import { resolveActivationOrigin } from '@/server/http/origin';

export async function GET() {
  try {
    const actor = await resolveHrActor(false);
    const overview = await getAdminRepository().getHrOverview();
    return NextResponse.json({
      actor,
      overview: actor.scopeBranchIds
        ? scopeOverviewToBranches(overview, actor.scopeBranchIds)
        : overview,
    });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json(
        { error: { code: err.code, message: err.message } },
        { status: err.statusCode }
      );
    }
    return NextResponse.json({ error: { code: 'HR_UNAVAILABLE', message: 'Unable to load HR overview.' } }, { status: 500 });
  }
}

function scopeOverviewToBranches(
  overview: HrOverviewSnapshot,
  branchIds: string[]
): HrOverviewSnapshot {
  const allowed = new Set(branchIds);
  const postings = overview.postings.filter(
    (posting) => posting.branch_id && allowed.has(posting.branch_id)
  );
  const postingIds = new Set(postings.map((posting) => posting.posting_id));
  const staff = overview.staff.filter(
    (member) => member.branch_id && allowed.has(member.branch_id)
  );
  const staffIds = new Set(staff.map((member) => member.staff_id));
  return {
    ...overview,
    postings,
    applications: overview.applications.filter((application) => postingIds.has(application.posting_id)),
    invitations: overview.invitations.filter(
      (invitation) => invitation.branch_id && allowed.has(invitation.branch_id)
    ),
    staff,
    leaveRequests: overview.leaveRequests.filter((request) => staffIds.has(request.staff_id)),
    attendance: overview.attendance.filter((row) => staffIds.has(row.staff_id)),
    schedules: overview.schedules.filter((row) => staffIds.has(row.staff_id)),
    announcements: [],
  };
}

const HrActionSchema = z.discriminatedUnion('action', [
  z.object({
    action: z.literal('create_department'),
    code: z.string().trim().min(2).max(24),
    name: z.string().trim().min(2).max(120),
    description: z.string().trim().max(500).optional(),
  }),
  z.object({
    action: z.literal('create_posting'),
    departmentId: z.guid().optional().nullable(),
    branchId: z.guid().optional().nullable(),
    title: z.string().trim().min(3).max(150),
    employmentType: z.enum(['FullTime', 'PartTime', 'Contract', 'Intern']).default('FullTime'),
    location: z.string().trim().min(2).max(150).default('Dhaka, Bangladesh'),
    description: z.string().trim().min(10).max(4000),
    requirements: z.string().trim().max(2000).optional(),
    status: z.enum(['Draft', 'Published', 'Closed']).default('Published'),
  }),
  z.object({
    action: z.literal('advance_application'),
    applicationId: z.guid(),
    stage: z.enum(['Applied', 'Shortlisted', 'Interview', 'Offered', 'Hired', 'Rejected']),
    reviewNotes: z.string().trim().max(1000).optional(),
  }),
  z.object({
    action: z.literal('invite_staff'),
    applicationId: z.guid().optional().nullable(),
    fullName: z.string().trim().min(2).max(150),
    email: z.string().trim().email().max(180),
    departmentId: z.guid().optional().nullable(),
    branchId: z.guid().optional().nullable(),
    designation: z.string().trim().min(2).max(120),
    employeeCategory: z.enum(EMPLOYEE_CATEGORIES),
    permissionKeys: z
      .array(z.enum(STAFF_PERMISSION_KEYS))
      .min(1)
      .refine((keys) => keys.includes('staff.self'), {
        message: 'Staff self-service must be explicitly assigned.',
      }),
    staffRole: z
      .enum([
        'Staff',
        'HR Manager',
        'Support Agent',
        'Finance Officer',
        'Operations Coordinator',
      ])
      .default('Staff'),
    employmentType: z.enum(['FullTime', 'PartTime', 'Contract', 'Intern']).default('FullTime'),
    expiresInHours: z.number().int().min(1).max(168).default(48),
  }),
  z.object({
    action: z.literal('revoke_staff_invitation'),
    invitationId: z.guid(),
  }),
  z.object({
    action: z.literal('set_staff_permissions'),
    staffId: z.guid(),
    permissionKeys: z
      .array(z.enum(STAFF_PERMISSION_KEYS))
      .min(1)
      .refine((keys) => keys.includes('staff.self'), {
        message: 'Staff self-service must remain explicitly assigned.',
      }),
    reason: z.string().trim().min(5).max(500),
  }),
  z.object({
    action: z.literal('decide_leave'),
    leaveId: z.guid(),
    status: z.enum(['Approved', 'Rejected']),
    decisionNotes: z.string().trim().max(500).optional(),
  }),
  z.object({
    action: z.literal('offboard_staff'),
    staffId: z.guid(),
    reason: z.string().trim().min(5).max(500),
  }),
]);

export async function POST(req: Request) {
  try {
    const actor = await resolveHrActor(false);
    const input = HrActionSchema.parse(await req.json());
    const repo = getAdminRepository();

    if (actor.portalRole === 'staff') {
      const requiredPermission: Partial<Record<typeof input.action, string>> = {
        create_department: 'hr.staff.manage',
        create_posting: 'hr.recruitment.manage',
        advance_application: 'hr.recruitment.manage',
        decide_leave: 'hr.leave.manage',
        offboard_staff: 'hr.staff.manage',
        set_staff_permissions: 'hr.staff.manage',
      };
      const required = requiredPermission[input.action];
      if (!required || !actor.staffPermissionKeys.includes(required as (typeof STAFF_PERMISSION_KEYS)[number])) {
        throw new AuthorizationError(
          'HR_ACTION_PERMISSION_REQUIRED',
          'Your assigned staff permissions do not allow this HR action.',
          403
        );
      }
    } else if (
      !actor.canManage &&
      input.action !== 'invite_staff' &&
      input.action !== 'revoke_staff_invitation'
    ) {
      throw new AuthorizationError(
        'HR_MANAGE_REQUIRED',
        'This action requires HR management access.',
        403
      );
    }

    if (
      actor.portalRole === 'branch_manager' &&
      !['invite_staff', 'revoke_staff_invitation', 'decide_leave', 'offboard_staff', 'set_staff_permissions'].includes(input.action)
    ) {
      throw new AuthorizationError(
        'BRANCH_MANAGER_HR_SCOPE',
        'Branch Managers can manage staff in their assigned branch only.',
        403
      );
    }

    if (input.action === 'create_department') {
      const department = await repo.createDepartment(input);
      return NextResponse.json({ department }, { status: 201 });
    }
    if (input.action === 'create_posting') {
      const posting = await repo.createJobPosting({
        ...input,
        createdBy: actor.userId,
      });
      return NextResponse.json({ posting }, { status: 201 });
    }
    if (input.action === 'advance_application') {
      const application = await repo.updateJobApplicationStage({
        ...input,
        actorUserId: actor.userId,
      });
      return NextResponse.json({ application });
    }
    if (input.action === 'invite_staff') {
      if (!actor.canInviteStaff) {
        throw new AuthorizationError(
          'BRANCH_MANAGER_INVITE_REQUIRED',
          'Only a Super Admin, Company Admin or Branch Manager with staff access can invite staff.',
          403
        );
      }
      if (
        actor.portalRole !== 'staff' &&
        (!actor.stepUpExpiresAt || new Date(actor.stepUpExpiresAt).getTime() <= Date.now())
      ) {
        throw new AuthorizationError(
          'STEP_UP_REQUIRED',
          'Recent MFA verification is required before inviting staff.',
          401
        );
      }
      if (actor.portalRole === 'branch_manager' && input.staffRole !== 'Staff') {
        throw new AuthorizationError(
          'STAFF_ROLE_ESCALATION',
          'Branch Managers may invite Staff members only.',
          403
        );
      }
      if (
        actor.portalRole === 'branch_manager' &&
        input.permissionKeys.some((permission) => permission !== 'staff.self')
      ) {
        throw new AuthorizationError(
          'STAFF_PERMISSION_ESCALATION',
          'Branch Managers can assign baseline self-service access only.',
          403
        );
      }
      if (
        actor.portalRole === 'staff' &&
        input.permissionKeys.some((permission) => !actor.staffPermissionKeys.includes(permission))
      ) {
        throw new AuthorizationError(
          'STAFF_PERMISSION_ESCALATION',
          'The inviter cannot assign permissions beyond their own explicit authorization.',
          403
        );
      }
      const branchId = actor.scopeBranchIds
        ? input.branchId ?? actor.scopeBranchIds[0]
        : input.branchId;
      if (actor.scopeBranchIds && (!branchId || !actor.scopeBranchIds.includes(branchId))) {
        throw new AuthorizationError(
          'BRANCH_SCOPE_VIOLATION',
          'Staff invitations must target your assigned branch.',
          403
        );
      }
      await assertMayChangeAccount(repo, actor.portalRole === 'super_admin', { email: input.email }, { includeCompanyAdmins: true });
      const res = await repo.createStaffInvitation({
        ...input,
        branchId,
        invitedBy: actor.userId,
        invitedByName: actor.fullName,
        activationOrigin: resolveActivationOrigin(req),
      });
      return NextResponse.json(res, { status: 201 });
    }
    if (input.action === 'revoke_staff_invitation') {
      if (!actor.canInviteStaff) {
        throw new AuthorizationError('STAFF_INVITE_DENIED', 'This account cannot manage staff invitations.', 403);
      }
      const overview = await repo.getHrOverview();
      const scoped = actor.scopeBranchIds
        ? scopeOverviewToBranches(overview, actor.scopeBranchIds)
        : overview;
      const invitation = scoped.invitations.find((item) => item.invitation_id === input.invitationId);
      // The Super Admin may revoke any invitation; everyone else only their own.
      if (!invitation || (actor.portalRole !== 'super_admin' && invitation.invited_by !== actor.userId)) {
        throw new AuthorizationError('STAFF_INVITE_DENIED', 'You can revoke only invitations you sent.', 403);
      }
      if (!(await repo.revokeStaffInvitation(input.invitationId))) {
        return NextResponse.json(
          { error: { code: 'CONFLICT', message: 'This invitation is no longer open.' } },
          { status: 409 }
        );
      }
      return NextResponse.json({ revoked: true, invitationId: input.invitationId });
    }
    if (input.action === 'set_staff_permissions') {
      const overview = await repo.getHrOverview();
      const scoped = actor.scopeBranchIds
        ? scopeOverviewToBranches(overview, actor.scopeBranchIds)
        : overview;
      const target = scoped.staff.find((member) => member.staff_id === input.staffId);
      if (!target) {
        throw new AuthorizationError(
          'BRANCH_SCOPE_VIOLATION',
          'Staff member is outside your authorized scope.',
          403
        );
      }
      if (
        actor.portalRole === 'branch_manager' &&
        input.permissionKeys.some((permission) => permission !== 'staff.self')
      ) {
        throw new AuthorizationError(
          'STAFF_PERMISSION_ESCALATION',
          'Branch Managers cannot assign HR management permissions.',
          403
        );
      }
      if (
        actor.portalRole === 'staff' &&
        input.permissionKeys.some((permission) => !actor.staffPermissionKeys.includes(permission))
      ) {
        throw new AuthorizationError(
          'STAFF_PERMISSION_ESCALATION',
          'Staff may delegate only permissions explicitly assigned to their own account.',
          403
        );
      }
      await assertMayChangeAccount(repo, actor.portalRole === 'super_admin', { userId: target.user_id }, { includeCompanyAdmins: true });
      await repo.replaceStaffPermissions({
        staffId: input.staffId,
        permissionKeys: input.permissionKeys,
        actorUserId: actor.userId,
        reason: input.reason,
      });
      return NextResponse.json({
        staffId: input.staffId,
        permissionKeys: input.permissionKeys,
      });
    }
    if (input.action === 'decide_leave') {
      if (actor.scopeBranchIds) {
        const scoped = scopeOverviewToBranches(await repo.getHrOverview(), actor.scopeBranchIds);
        if (!scoped.leaveRequests.some((request) => request.leave_id === input.leaveId)) {
          throw new AuthorizationError(
            'BRANCH_SCOPE_VIOLATION',
            'Leave request is outside your assigned branch.',
            403
          );
        }
      }
      const leaveRequest = await repo.decideLeaveRequest({
        ...input,
        actorUserId: actor.userId,
      });
      return NextResponse.json({ leaveRequest });
    }

    if (actor.scopeBranchIds && input.action === 'offboard_staff') {
      if (
        !actor.stepUpExpiresAt ||
        new Date(actor.stepUpExpiresAt).getTime() <= Date.now()
      ) {
        throw new AuthorizationError(
          'STEP_UP_REQUIRED',
          'Recent MFA verification is required before offboarding staff.',
          401
        );
      }
      const scoped = scopeOverviewToBranches(await repo.getHrOverview(), actor.scopeBranchIds);
      if (!scoped.staff.some((member) => member.staff_id === input.staffId)) {
        throw new AuthorizationError(
          'BRANCH_SCOPE_VIOLATION',
          'Staff member is outside your assigned branch.',
          403
        );
      }
    }
    const member = (await repo.getHrOverview()).staff.find((item) => item.staff_id === input.staffId);
    if (member) {
      await assertMayChangeAccount(repo, actor.portalRole === 'super_admin', { userId: member.user_id }, { includeCompanyAdmins: true });
    }
    const staff = await repo.offboardStaff({
      staffId: input.staffId,
      reason: input.reason,
      actorUserId: actor.userId,
    });
    return NextResponse.json({ staff });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json(
        { error: { code: err.code, message: err.message } },
        { status: err.statusCode }
      );
    }
    if (err instanceof z.ZodError) {
      return NextResponse.json(
        { error: { code: 'VALIDATION_ERROR', message: err.issues[0]?.message || 'Invalid HR request' } },
        { status: 400 }
      );
    }
    const msg = err instanceof Error ? err.message : 'Unable to execute HR action.';
    const status = /already exists/i.test(msg) ? 409 : 400;
    return NextResponse.json(
      { error: { code: status === 409 ? 'CONFLICT' : 'HR_ACTION_FAILED', message: msg } },
      { status }
    );
  }
}
