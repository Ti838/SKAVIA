import { NextResponse } from 'next/server';
import { BookingActionSchema } from '@/lib/contracts';
import { AuthorizationError, assertAuthorized } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function PATCH(
  req: Request,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  return withAdminRoute(req, { permission: 'booking.manage' }, async ({ session, repo, correlationId, ipAddress }) => {
    const input = BookingActionSchema.parse(await req.json());
    const allBookings = await repo.listBookings({ branchFilter: null, bookingId: id });
    const target = allBookings.find((b) => b.service_request_id === id);

    if (!target) {
      throw new AuthorizationError('NOT_FOUND', 'Booking not found.', 404);
    }

    assertAuthorized(session, {
      permission: 'booking.manage',
      targetBranchId: target.branch_id,
    });

    if (input.workerProfileId) {
      const workers = await repo.listWorkers({
        branchFilter: null,
        workerProfileId: input.workerProfileId,
      });
      const assignedWorker = workers.find((w) => w.worker_profile_id === input.workerProfileId);
      if (!assignedWorker) {
        throw new AuthorizationError('WORKER_NOT_FOUND', 'Assigned specialist was not found.', 404);
      }
      if (assignedWorker.verification_status !== 'Verified') {
        throw new AuthorizationError('WORKER_UNVERIFIED', 'Assigned specialist must be KYC verified.', 409);
      }
      if (target.branch_id && assignedWorker.branch_id && assignedWorker.branch_id !== target.branch_id) {
        throw new AuthorizationError(
          'CROSS_BRANCH_WORKER',
          'Assigned specialist does not belong to the booking branch.',
          403
        );
      }
    }

    const updated = await repo.updateBooking(id, {
      action: input.action,
      workerProfileId: input.workerProfileId,
      scheduledAt: input.scheduledAt,
      reason: input.reason,
      actorUserId: session.userId,
    });

    await recordAdminAudit(repo, {
      userId: session.userId,
      action: `booking.${input.action}`,
      entityType: 'service_request',
      entityId: id,
      details: {
        branch_id: target.branch_id,
        worker_profile_id: input.workerProfileId ?? null,
        scheduled_at: input.scheduledAt ?? null,
        reason: input.reason,
      },
      ipAddress,
      correlationId,
    });

    return NextResponse.json({ booking: updated });
  });
}

