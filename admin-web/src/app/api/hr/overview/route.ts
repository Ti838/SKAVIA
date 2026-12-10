import { NextResponse } from 'next/server';
import { z } from 'zod';
import { AuthorizationError } from '@/server/auth/rbac';
import { resolveHrActor } from '@/server/auth/staff-session';
import { getAdminRepository } from '@/server/db/store-factory';
import { resolveActivationOrigin } from '@/server/http/origin';

export async function GET() {
  try {
    const actor = await resolveHrActor(false);
    const overview = await getAdminRepository().getHrOverview();
    return NextResponse.json({ actor, overview });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    return NextResponse.json({ error: 'Unable to load HR overview.' }, { status: 500 });
  }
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
    departmentId: z.string().uuid().optional().nullable(),
    branchId: z.string().uuid().optional().nullable(),
    title: z.string().trim().min(3).max(150),
    employmentType: z.enum(['FullTime', 'PartTime', 'Contract', 'Intern']).default('FullTime'),
    location: z.string().trim().min(2).max(150).default('Dhaka, Bangladesh'),
    description: z.string().trim().min(10).max(4000),
    requirements: z.string().trim().max(2000).optional(),
    status: z.enum(['Draft', 'Published', 'Closed']).default('Published'),
  }),
  z.object({
    action: z.literal('advance_application'),
    applicationId: z.string().uuid(),
    stage: z.enum(['Applied', 'Shortlisted', 'Interview', 'Offered', 'Hired', 'Rejected']),
    reviewNotes: z.string().trim().max(1000).optional(),
  }),
  z.object({
    action: z.literal('invite_staff'),
    applicationId: z.string().uuid().optional().nullable(),
    fullName: z.string().trim().min(2).max(150),
    email: z.string().trim().email().max(180),
    departmentId: z.string().uuid().optional().nullable(),
    branchId: z.string().uuid().optional().nullable(),
    designation: z.string().trim().min(2).max(120),
    staffRole: z
      .enum([
        'Staff',
        'HR Manager',
        'Support Agent',
        'Finance Officer',
        'Operations Coordinator',
        'Team Leader',
      ])
      .default('Staff'),
    employmentType: z.enum(['FullTime', 'PartTime', 'Contract', 'Intern']).default('FullTime'),
    expiresInHours: z.number().int().min(1).max(168).default(48),
  }),
  z.object({
    action: z.literal('decide_leave'),
    leaveId: z.string().uuid(),
    status: z.enum(['Approved', 'Rejected']),
    decisionNotes: z.string().trim().max(500).optional(),
  }),
  z.object({
    action: z.literal('offboard_staff'),
    staffId: z.string().uuid(),
    reason: z.string().trim().min(5).max(500),
  }),
]);

export async function POST(req: Request) {
  try {
    const actor = await resolveHrActor(true);
    const input = HrActionSchema.parse(await req.json());
    const repo = getAdminRepository();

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
          'PRIMARY_SUPERADMIN_ONLY',
          'Only the primary Super Admin can invite internal staff.',
          403
        );
      }
      const res = await repo.createStaffInvitation({
        ...input,
        invitedBy: actor.userId,
        invitedByName: actor.fullName,
        activationOrigin: resolveActivationOrigin(req),
      });
      return NextResponse.json(res, { status: 201 });
    }
    if (input.action === 'decide_leave') {
      const leaveRequest = await repo.decideLeaveRequest({
        ...input,
        actorUserId: actor.userId,
      });
      return NextResponse.json({ leaveRequest });
    }

    const staff = await repo.offboardStaff({
      staffId: input.staffId,
      reason: input.reason,
      actorUserId: actor.userId,
    });
    return NextResponse.json({ staff });
  } catch (err) {
    if (err instanceof AuthorizationError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    if (err instanceof z.ZodError) {
      return NextResponse.json({ error: err.issues[0]?.message || 'Invalid HR request' }, { status: 400 });
    }
    const msg = err instanceof Error ? err.message : 'Unable to execute HR action.';
    const status = /already exists/i.test(msg) ? 409 : 400;
    return NextResponse.json({ error: msg }, { status });
  }
}
