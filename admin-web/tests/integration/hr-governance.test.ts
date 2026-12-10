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
          staffRole: 'Staff',
        }),
      })
    );

    expect(response.status).toBe(403);
    expect(await response.json()).toMatchObject({
      error: 'Only the primary Super Admin can invite internal staff.',
    });
    expect(createInvitation).not.toHaveBeenCalled();
  });
});
