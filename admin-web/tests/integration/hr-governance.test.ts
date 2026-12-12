import { beforeEach, describe, expect, it, vi } from 'vitest';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

const { resolveHrActor } = vi.hoisted(() => ({
  resolveHrActor: vi.fn(),
}));

vi.mock('@/server/auth/staff-session', () => ({ resolveHrActor }));

import { POST as hrOverviewPost } from '@/app/api/hr/overview/route';

describe('HR staff invitation governance', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    repo = new InMemoryAdminRepository();
    setTestAdminRepository(repo);
    resolveHrActor.mockResolvedValue({
      userId: TEST_IDS.users.superAdmin,
      fullName: 'Authorized HR Manager',
      roleLabel: 'HR Manager',
      canManage: true,
      canInviteStaff: false,
    });
  });

  it('blocks HR managers from issuing internal staff invitations', async () => {
    const createInvitation = vi.spyOn(repo, 'createStaffInvitation');
    const response = await hrOverviewPost(
      new Request('http://localhost:3001/api/hr/overview', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          action: 'invite_staff',
          fullName: 'New Staff Member',
          email: 'new.staff@skavia.com',
          designation: 'Operations Coordinator',
          employeeCategory: 'Operations',
          permissionKeys: ['staff.self'],
          staffRole: 'Staff',
        }),
      })
    );

    expect(response.status).toBe(403);
    expect(await response.json()).toMatchObject({
      error: {
        message: 'A Branch Manager with staff assignment access is required to invite branch staff.',
      },
    });
    expect(createInvitation).not.toHaveBeenCalled();
  });

  it('lets a Branch Manager invite Staff into their assigned branch only', async () => {
    resolveHrActor.mockResolvedValue({
      userId: TEST_IDS.users.branchManagerTech,
      fullName: 'Branch Manager',
      roleLabel: 'Branch Manager',
      canManage: true,
      canInviteStaff: true,
      portalRole: 'branch_manager',
      scopeBranchIds: [TEST_IDS.branches.TECH],
      stepUpExpiresAt: new Date(Date.now() + 5 * 60_000).toISOString(),
    });

    const createInvitation = vi.spyOn(repo, 'createStaffInvitation');
    const response = await hrOverviewPost(
      new Request('http://localhost:3001/api/hr/overview', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          action: 'invite_staff',
          fullName: 'Branch Staff',
          email: 'branch.staff@skavia.com',
          designation: 'Operations Assistant',
          employeeCategory: 'Operations',
          permissionKeys: ['staff.self'],
          staffRole: 'Staff',
        }),
      })
    );

    expect(response.status).toBe(201);
    expect(createInvitation).toHaveBeenCalledWith(
      expect.objectContaining({
        branchId: TEST_IDS.branches.TECH,
        staffRole: 'Staff',
        invitedBy: TEST_IDS.users.branchManagerTech,
      })
    );
  });

  it('blocks a Branch Manager from assigning an elevated internal role', async () => {
    resolveHrActor.mockResolvedValue({
      userId: TEST_IDS.users.branchManagerTech,
      fullName: 'Branch Manager',
      roleLabel: 'Branch Manager',
      canManage: true,
      canInviteStaff: true,
      portalRole: 'branch_manager',
      scopeBranchIds: [TEST_IDS.branches.TECH],
      stepUpExpiresAt: new Date(Date.now() + 5 * 60_000).toISOString(),
    });

    const createInvitation = vi.spyOn(repo, 'createStaffInvitation');
    const response = await hrOverviewPost(
      new Request('http://localhost:3001/api/hr/overview', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          action: 'invite_staff',
          fullName: 'Elevated Staff',
          email: 'elevated@skavia.com',
          designation: 'HR Manager',
          employeeCategory: 'HR and Recruitment',
          permissionKeys: ['staff.self'],
          staffRole: 'HR Manager',
        }),
      })
    );

    expect(response.status).toBe(403);
    expect(createInvitation).not.toHaveBeenCalled();
  });
});
