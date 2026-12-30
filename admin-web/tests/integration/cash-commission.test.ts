import fs from 'node:fs';
import path from 'node:path';
import { beforeEach, describe, expect, it } from 'vitest';
import { SignJWT } from 'jose';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { GET, POST } from '@/app/api/admin/finance/commissions/route';

const TEST_SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';
const WORKER = '11111111-1111-4111-8111-111111111111';
const URL_BASE = 'http://localhost:3001/api/admin/finance/commissions';

async function login() {
  const jwt = await new SignJWT({
    email: 'superadmin@skavia.com.bd',
    auth_time: Math.floor(Date.now() / 1000),
    mfa_method: 'totp',
  })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(TEST_IDS.users.superAdmin)
    .setIssuer('skavia-test-harness')
    .setAudience('skavia-113a3')
    .setIssuedAt()
    .setExpirationTime('10m')
    .sign(new TextEncoder().encode(TEST_SECRET));
  const res = await loginExchange(
    new Request('http://localhost:3001/api/admin/auth/session', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ idToken: `test-harness.${jwt}`, deviceLabel: 'Commission Test' }),
    })
  );
  expect(res.status).toBe(200);
  const { session } = (await res.json()) as { session: { sessionId: string } };
  const cookie = (res.headers.get('set-cookie') || '').split(';')[0] || '';
  return { cookie, sessionId: session.sessionId };
}

function record(cookie: string, amount: number, reference: string) {
  return POST(
    new Request(URL_BASE, {
      method: 'POST',
      headers: { 'content-type': 'application/json', cookie },
      body: JSON.stringify({ workerProfileId: WORKER, amount, method: 'bKash', reference }),
    })
  );
}

describe('cash commission received by hand', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    repo = new InMemoryAdminRepository();
    repo.cashCommissionDues.set(WORKER, 300);
    setTestAdminRepository(repo);
  });

  it('refuses to record without a passkey step-up', async () => {
    const { cookie, sessionId } = await login();
    await repo.refreshSessionStepUp(sessionId, new Date(Date.now() - 1000).toISOString());
    const res = await record(cookie, 100, 'TRX-0001');
    expect(res.status).toBe(401);
    expect((await res.json()).error.code).toBe('STEP_UP_REQUIRED');
    expect(repo.cashCommissionDues.get(WORKER)).toBe(300);
  });

  it('records once per reference and never more than the due', async () => {
    const { cookie } = await login();

    const tooMuch = await record(cookie, 301, 'TRX-0002');
    expect(tooMuch.status).toBe(400);
    expect((await tooMuch.json()).error.message).toContain('more than the commission due');

    const first = await record(cookie, 100, 'TRX-0003');
    expect((await first.json()).receipt).toMatchObject({ already_recorded: false, outstanding: 200 });
    const again = await record(cookie, 100, 'trx-0003');
    expect((await again.json()).receipt).toMatchObject({ already_recorded: true, outstanding: 200 });

    const list = await GET(new Request(URL_BASE, { headers: { cookie } }));
    expect((await list.json()).dues).toMatchObject([{ worker_profile_id: WORKER, outstanding: 200 }]);
  });

  it('keeps the database function atomic, service-role only and balanced', () => {
    const sql = fs.readFileSync(
      path.resolve(__dirname, '../../../supabase/migrations/20261231000004_commission_and_placeholder.sql'),
      'utf8'
    );
    expect(sql).toContain('FOR UPDATE;');
    expect(sql).toContain('uq_worker_commission_ledger_external_reference');
    expect(sql).toContain("'account_code', '1020', 'debit_bdt'");
    expect(sql).toContain("'account_code', '1030', 'credit_bdt'");
    expect(sql).toContain(
      'REVOKE ALL ON FUNCTION public.record_cash_commission_receipt(UUID, NUMERIC, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;'
    );
  });
});
