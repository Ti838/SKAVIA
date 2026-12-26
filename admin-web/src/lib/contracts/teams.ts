import { z } from 'zod';
import { workerPoolOf } from '../commission';

export const TeamAssemblyMemberSchema = z.object({
  workerProfileId: z.string().uuid(),
  roleInTeam: z.string().trim().min(2).max(100),
  isTeamLeader: z.boolean().default(false),
  allocationType: z.enum(['PERCENTAGE', 'FIXED_AMOUNT']).optional(),
  allocationValue: z.number().nonnegative().optional(),
});

export const TeamAssemblyCreateSchema = z.object({
  projectId: z.string().uuid(),
  teamName: z.string().trim().min(3).max(150),
  members: z.array(TeamAssemblyMemberSchema).min(1),
  initialTasks: z
    .array(
      z.object({
        title: z.string().trim().min(3).max(200),
        description: z.string().max(1000).optional(),
        priority: z.enum(['Low', 'Medium', 'High']).default('Medium'),
        deadline: z.string().optional(),
        assignedWorkerProfileId: z.string().uuid().optional(),
      })
    )
    .default([]),
});

export interface ValidatedTeamAllocation {
  workerProfileId: string;
  roleInTeam: string;
  isTeamLeader: boolean;
  allocationType: 'PERCENTAGE' | 'FIXED_AMOUNT';
  allocationValue: number;
}

/**
 * Validates and normalizes multi-worker pool shares during Team Assembly
 * per Phase 1 Decision 3: all members share one mode (PERCENTAGE or FIXED_AMOUNT)
 * and total allocation MUST equal 100% of the 85% worker pool.
 */
export function validateWorkerPoolAllocations(params: {
  members: Array<z.infer<typeof TeamAssemblyMemberSchema>>;
  totalProjectBudget: number;
}):
  | { ok: true; members: ValidatedTeamAllocation[]; expectedPoolBdt: number }
  | { ok: false; error: string } {
  const { members, totalProjectBudget } = params;
  if (members.length === 0) {
    return { ok: false, error: 'At least one specialist is required.' };
  }

  const expectedPoolBdt = workerPoolOf(totalProjectBudget);
  const explicitlyConfigured = members.some((m) => m.allocationType !== undefined || m.allocationValue !== undefined);

  if (!explicitlyConfigured) {
    const base = Math.floor((10000 / members.length)) / 100;
    const allocated = members.map((m, idx) => {
      const value =
        idx === 0
          ? Math.round((100 - base * (members.length - 1)) * 100) / 100
          : base;
      return {
        workerProfileId: m.workerProfileId,
        roleInTeam: m.roleInTeam,
        isTeamLeader: m.isTeamLeader,
        allocationType: 'PERCENTAGE' as const,
        allocationValue: value,
      };
    });
    return { ok: true, members: allocated, expectedPoolBdt };
  }

  const resolvedTypes = new Set(members.map((m) => m.allocationType ?? 'PERCENTAGE'));
  if (resolvedTypes.size > 1) {
    return {
      ok: false,
      error: 'All team members must share the same allocation mode (PERCENTAGE or FIXED_AMOUNT).',
    };
  }
  const mode = members[0]?.allocationType ?? 'PERCENTAGE';

  let sum = 0;
  const normalized: ValidatedTeamAllocation[] = [];
  for (const m of members) {
    const val = Math.round(Number(m.allocationValue ?? 0) * 100) / 100;
    if (!Number.isFinite(val) || val <= 0) {
      return {
        ok: false,
        error: 'Each assembled specialist must have a positive share (> 0).',
      };
    }
    sum = Math.round((sum + val) * 100) / 100;
    normalized.push({
      workerProfileId: m.workerProfileId,
      roleInTeam: m.roleInTeam,
      isTeamLeader: m.isTeamLeader,
      allocationType: mode,
      allocationValue: val,
    });
  }

  if (mode === 'PERCENTAGE' && Math.abs(sum - 100) > 0.05) {
    return {
      ok: false,
      error: `Percentage shares must total 100% of the 85% worker pool (received ${sum}%).`,
    };
  }

  if (mode === 'FIXED_AMOUNT') {
    if (expectedPoolBdt <= 0) {
      return {
        ok: false,
        error: 'Project budget must be set before using FIXED_AMOUNT allocations; use PERCENTAGE shares.',
      };
    }
    if (Math.abs(sum - expectedPoolBdt) > 1.0) {
      return {
        ok: false,
        error: `Fixed allocations (৳${sum}) must equal 100% of the 85% worker pool (৳${expectedPoolBdt}).`,
      };
    }
  }

  return { ok: true, members: normalized, expectedPoolBdt };
}
