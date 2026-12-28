import { beforeEach, describe, expect, it } from 'vitest';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository } from '../helpers/in-memory-store';
import { GET as getOrganizations } from '../../src/app/api/admin/organizations/route';
import { PATCH as patchOrganization } from '../../src/app/api/admin/organizations/[id]/route';

describe('Admin Web Organization Governance API', () => {
  beforeEach(() => {
    setTestAdminRepository(new InMemoryAdminRepository());
  });

  it('fails closed for unauthenticated requests on GET and PATCH', async () => {
    const getRes = await getOrganizations(
      new Request('http://localhost:3001/api/admin/organizations')
    );
    expect(getRes.status).toBe(401);

    const patchRes = await patchOrganization(
      new Request('http://localhost:3001/api/admin/organizations/org-1', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ verificationStatus: 'Verified', reason: 'Docs checked' }),
      }),
      { params: Promise.resolve({ id: 'org-1' }) }
    );
    expect(patchRes.status).toBe(401);
  });
});
