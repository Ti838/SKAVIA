import { NextResponse } from 'next/server';
import {
  AdminTaskStatusUpdateSchema,
  TeamAssemblyCreateSchema,
  validateWorkerPoolAllocations,
} from '@/lib/contracts';
import { AuthorizationError, assertAuthorized, resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { recordAdminAudit } from '@/server/audit/logger';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'project.team.manage' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );
    const projects = await repo.listProjects(branchFilter);
    return NextResponse.json({ projects });
  });
}

export async function POST(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'project.team.manage' },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = TeamAssemblyCreateSchema.parse(await req.json());
      const projects = await repo.listProjects(null);
      const targetProject = projects.find((p) => p.project_id === input.projectId);

      if (!targetProject) {
        throw new AuthorizationError('NOT_FOUND', 'Turnkey project not found.', 404);
      }

      assertAuthorized(session, {
        permission: 'project.team.manage',
        targetBranchId: targetProject.branch_id,
      });

      const allWorkers = await repo.listWorkers({ branchFilter: null });
      const workerById = new Map(allWorkers.map((w) => [w.worker_profile_id, w]));
      for (const member of input.members) {
        const worker = workerById.get(member.workerProfileId);
        if (!worker) {
          throw new AuthorizationError(
            'WORKER_NOT_FOUND',
            `Team specialist ${member.workerProfileId} was not found.`,
            404
          );
        }
        if (worker.verification_status !== 'Verified') {
          throw new AuthorizationError(
            'WORKER_UNVERIFIED',
            `Specialist ${worker.full_name} must be verified before project assignment.`,
            409
          );
        }
        if (targetProject.branch_id && worker.branch_id && worker.branch_id !== targetProject.branch_id) {
          throw new AuthorizationError(
            'CROSS_BRANCH_WORKER',
            `Specialist ${worker.full_name} does not belong to the project branch.`,
            403
          );
        }
      }

      const allocationResult = validateWorkerPoolAllocations({
        members: input.members,
        totalProjectBudget: targetProject.total_budget,
      });
      if (!allocationResult.ok) {
        throw new AuthorizationError('INVALID_ALLOCATION', allocationResult.error, 400);
      }

      const updatedProject = await repo.assembleProjectTeam({
        projectId: input.projectId,
        teamName: input.teamName,
        actorUserId: session.userId,
        expectedPoolBdt: allocationResult.expectedPoolBdt,
        members: allocationResult.members,
        initialTasks: input.initialTasks,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'project.team.assembled',
        entityType: 'project',
        entityId: input.projectId,
        details: {
          team_name: input.teamName,
          member_count: allocationResult.members.length,
          allocation_type: allocationResult.members[0]?.allocationType ?? 'PERCENTAGE',
          expected_worker_pool_bdt: allocationResult.expectedPoolBdt,
          member_allocations: allocationResult.members.map((m) => ({
            worker_profile_id: m.workerProfileId,
            allocation_type: m.allocationType,
            allocation_value: m.allocationValue,
          })),
          tasks_created: input.initialTasks.length,
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ project: updatedProject }, { status: 201 });
    }
  );
}

export async function PATCH(req: Request) {
  return withAdminRoute(
    req,
    { permission: 'project.team.manage' },
    async ({ session, repo, correlationId, ipAddress }) => {
      const input = AdminTaskStatusUpdateSchema.parse(await req.json());
      const projects = await repo.listProjects(null);
      const targetProject = projects.find((p) =>
        p.tasks.some((t) => t.task_id === input.taskId)
      );
      if (!targetProject) {
        throw new AuthorizationError('NOT_FOUND', 'Project task not found.', 404);
      }

      assertAuthorized(session, {
        permission: 'project.team.manage',
        targetBranchId: targetProject.branch_id,
      });

      await repo.updateProjectTaskStatus({
        taskId: input.taskId,
        status: input.status,
        revisionNotes: input.revisionNotes,
      });

      await recordAdminAudit(repo, {
        userId: session.userId,
        action: 'project.task.status_updated',
        entityType: 'task',
        entityId: input.taskId,
        details: {
          status: input.status,
          has_revision_notes: Boolean(input.revisionNotes),
        },
        ipAddress,
        correlationId,
      });

      return NextResponse.json({ ok: true, taskId: input.taskId, status: input.status });
    }
  );
}

