import { beforeEach, describe, expect, it } from 'vitest';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository } from '../helpers/in-memory-store';
import { GET as accountingGet } from '@/app/api/admin/finance/accounting/route';
import { GET as expensesGet, POST as expensesPost } from '@/app/api/admin/finance/expenses/route';
import { GET as docsGet, POST as docsPost } from '@/app/api/admin/finance/documents/route';
import { GET as docDetailGet } from '@/app/api/admin/finance/documents/[id]/route';
import { GET as publicVerifyGet } from '@/app/api/public/verify/[token]/route';
import { GET as publicDocsGet } from '@/app/api/public/documents/route';

describe('financial-ecosystem-security', () => {
  beforeEach(() => {
    setTestAdminRepository(new InMemoryAdminRepository());
  });

  it('blocks unauthenticated callers with 401 across all admin finance ecosystem routes', async () => {
    const r1 = await accountingGet(new Request('http://localhost:3001/api/admin/finance/accounting'));
    const r2 = await expensesGet(new Request('http://localhost:3001/api/admin/finance/expenses'));
    const r3 = await expensesPost(new Request('http://localhost:3001/api/admin/finance/expenses', { method: 'POST', body: '{}' }));
    const r4 = await docsGet(new Request('http://localhost:3001/api/admin/finance/documents'));
    const r5 = await docsPost(new Request('http://localhost:3001/api/admin/finance/documents', { method: 'POST', body: '{}' }));
    const r6 = await docDetailGet(new Request('http://localhost:3001/api/admin/finance/documents/doc-1'), {
      params: Promise.resolve({ id: 'doc-1' }),
    });
    const r7 = await publicDocsGet(new Request('http://localhost:3001/api/public/documents'));

    expect(r1.status).toBe(401);
    expect(r2.status).toBe(401);
    expect(r3.status).toBe(401);
    expect(r4.status).toBe(401);
    expect(r5.status).toBe(401);
    expect(r6.status).toBe(401);
    expect(r7.status).toBe(401);
  });

  it('returns 503 or 404 safely without PII on unconfigured/invalid public verify token', async () => {
    const res = await publicVerifyGet(new Request('http://localhost:3001/api/public/verify/invalid,or(id.eq.1)'), {
      params: Promise.resolve({ token: 'invalid,or(id.eq.1)' }),
    });
    expect([404, 503]).toContain(res.status);
    const body = (await res.json()) as Record<string, unknown>;
    expect(body.verified).toBe(false);
  });
});
