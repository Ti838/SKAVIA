import { describe, expect, it } from 'vitest';
import { TeamAssemblyCreateSchema, validateWorkerPoolAllocations } from '@/lib/contracts';

const WORKER_1 = '11111111-1111-4111-8111-111111111111';
const WORKER_2 = '22222222-2222-4222-8222-222222222222';
const PROJECT_1 = '33333333-3333-4333-8333-333333333333';

describe('Phase 4 — Multi-Worker Pool Allocation Validation', () => {
  it('auto-distributes equal percentage shares summing to 100% when allocations are omitted', () => {
    const parsed = TeamAssemblyCreateSchema.parse({
      projectId: PROJECT_1,
      teamName: 'Dhaka Switchgear Squad',
      members: [
        { workerProfileId: WORKER_1, roleInTeam: 'Team Lead', isTeamLeader: true },
        { workerProfileId: WORKER_2, roleInTeam: 'Specialist', isTeamLeader: false },
      ],
    });

    const result = validateWorkerPoolAllocations({
      members: parsed.members,
      totalProjectBudget: 100000,
    });

    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.expectedPoolBdt).toBe(85000);
      expect(result.members.map((m) => m.allocationValue)).toEqual([50, 50]);
    }
  });

  it('accepts explicit PERCENTAGE shares totaling 100%', () => {
    const result = validateWorkerPoolAllocations({
      members: [
        {
          workerProfileId: WORKER_1,
          roleInTeam: 'Team Lead',
          isTeamLeader: true,
          allocationType: 'PERCENTAGE',
          allocationValue: 65,
        },
        {
          workerProfileId: WORKER_2,
          roleInTeam: 'Specialist',
          isTeamLeader: false,
          allocationType: 'PERCENTAGE',
          allocationValue: 35,
        },
      ],
      totalProjectBudget: 40000,
    });

    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.expectedPoolBdt).toBe(34000);
    }
  });

  it('rejects PERCENTAGE shares that do not equal 100%', () => {
    const result = validateWorkerPoolAllocations({
      members: [
        {
          workerProfileId: WORKER_1,
          roleInTeam: 'Team Lead',
          isTeamLeader: true,
          allocationType: 'PERCENTAGE',
          allocationValue: 60,
        },
        {
          workerProfileId: WORKER_2,
          roleInTeam: 'Specialist',
          isTeamLeader: false,
          allocationType: 'PERCENTAGE',
          allocationValue: 30,
        },
      ],
      totalProjectBudget: 40000,
    });

    expect(result.ok).toBe(false);
  });

  it('validates FIXED_AMOUNT shares against 100% of the 85% worker pool', () => {
    const okResult = validateWorkerPoolAllocations({
      members: [
        {
          workerProfileId: WORKER_1,
          roleInTeam: 'Team Lead',
          isTeamLeader: true,
          allocationType: 'FIXED_AMOUNT',
          allocationValue: 5000,
        },
        {
          workerProfileId: WORKER_2,
          roleInTeam: 'Specialist',
          isTeamLeader: false,
          allocationType: 'FIXED_AMOUNT',
          allocationValue: 3500,
        },
      ],
      totalProjectBudget: 10000,
    });
    expect(okResult.ok).toBe(true);

    const badResult = validateWorkerPoolAllocations({
      members: [
        {
          workerProfileId: WORKER_1,
          roleInTeam: 'Team Lead',
          isTeamLeader: true,
          allocationType: 'FIXED_AMOUNT',
          allocationValue: 5000,
        },
        {
          workerProfileId: WORKER_2,
          roleInTeam: 'Specialist',
          isTeamLeader: false,
          allocationType: 'FIXED_AMOUNT',
          allocationValue: 5000,
        },
      ],
      totalProjectBudget: 10000,
    });
    expect(badResult.ok).toBe(false);
  });

  it('rejects mixed PERCENTAGE and FIXED_AMOUNT modes', () => {
    const result = validateWorkerPoolAllocations({
      members: [
        {
          workerProfileId: WORKER_1,
          roleInTeam: 'Team Lead',
          isTeamLeader: true,
          allocationType: 'PERCENTAGE',
          allocationValue: 50,
        },
        {
          workerProfileId: WORKER_2,
          roleInTeam: 'Specialist',
          isTeamLeader: false,
          allocationType: 'FIXED_AMOUNT',
          allocationValue: 4250,
        },
      ],
      totalProjectBudget: 10000,
    });

    expect(result.ok).toBe(false);
  });
});
