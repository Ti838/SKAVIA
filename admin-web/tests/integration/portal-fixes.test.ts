import fs from 'node:fs';
import path from 'node:path';
import { beforeEach, describe, expect, it } from 'vitest';
import { SignJWT } from 'jose';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';
import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { GET as ownSessions } from '@/app/api/admin/auth/sessions/route';
import { GET as ownPasskeys } from '@/app/api/admin/auth/passkey/credentials/route';
import { POST as inviteAdmin } from '@/app/api/admin/invitations/route';
import { BookingActionSchema } from '@/lib/contracts';
import { BookingsStore } from '@/server/db/stores/bookings-store';
import type { StoreDbClient } from '@/server/db/stores/base';
import { isoToLocalInput, localInputToIso } from '@/lib/formatters';
import { buildAdminUpdate, workspaceUpdate } from '@/features/admins/admin-update';
import { readAllUserIds } from '@/server/db/read-all';
import { newestTagWithoutApk } from '@/server/releases/release-url';
import { isPlaceholderWorker } from '@/lib/worker-placeholder';
import { canAdminInviteStaff } from '@/server/auth/staff-session';
import { z } from 'zod';

const TEST_SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';

async function cookieFor(uid: string, email: string): Promise<string> {
  const jwt = await new SignJWT({ email, auth_time: Math.floor(Date.now() / 1000), mfa_method: 'passkey' })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(uid)
    .setIssuer('skavia-test-harness')
    .setAudience('skavia-113a3')
    .setIssuedAt()
    .setExpirationTime('10m')
    .sign(new TextEncoder().encode(TEST_SECRET));
  const res = await loginExchange(
    new Request('http://localhost:3001/api/admin/auth/session', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ idToken: `test-harness.${jwt}` }),
    })
  );
  expect(res.status).toBe(200);
  return (res.headers.get('set-cookie') || '').split(';')[0] ?? '';
}

describe('Portal fixes', () => {
  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    setTestAdminRepository(new InMemoryAdminRepository());
  });

  it('lets a Company Admin and Branch Manager manage their own sessions and passkeys', async () => {
    for (const [uid, email] of [
      [TEST_IDS.users.companyAdmin, 'ops@skavia.com'],
      [TEST_IDS.users.branchManagerTech, 'tech.manager@skavia.com'],
    ] as const) {
      const cookie = await cookieFor(uid, email);
      const request = (url: string) => new Request(`http://localhost:3001${url}`, { headers: { cookie } });
      expect((await ownSessions(request('/api/admin/auth/sessions'))).status).toBe(200);
      expect((await ownPasskeys(request('/api/admin/auth/passkey/credentials'))).status).toBe(200);
    }
  });

  it('does not let a Company Admin invite the Super Admin email', async () => {
    const cookie = await cookieFor(TEST_IDS.users.companyAdmin, 'ops@skavia.com');
    const res = await inviteAdmin(
      new Request('http://localhost:3001/api/admin/invitations', {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie, origin: 'http://localhost:3001' },
        body: JSON.stringify({
          fullName: 'Someone Else',
          email: 'SuperAdmin@skavia.com',
          roleName: 'Branch Manager',
          branchIds: [TEST_IDS.branches.TECH],
        }),
      })
    );
    expect(res.status).toBe(403);
    expect(await res.json()).toMatchObject({ error: { code: 'PROTECTED_ACCOUNT' } });
  });

  it('has no way for an admin to mark a booking completed', () => {
    expect(BookingActionSchema.safeParse({ action: 'complete', reason: 'work is done' }).success).toBe(false);
  });

  it('does not revive a closed booking or skip payment on reassign', async () => {
    const attempt = async (status: string) => {
      const updates: Array<Record<string, unknown>> = [];
      const db = {
        from: () => ({
          select: () => ({
            eq: () => ({ maybeSingle: async () => ({ data: { status }, error: null }) }),
          }),
          update: (values: Record<string, unknown>) => {
            updates.push(values);
            return { eq: async () => ({ error: { message: 'stop here' } }) };
          },
        }),
      } as unknown as StoreDbClient;
      const error = await new BookingsStore(db)
        .updateBooking('b1', { action: 'assign_worker', workerProfileId: 'w1', reason: 'change', actorUserId: 'a1' })
        .catch((e: Error) => e);
      return { error: error as Error, updates };
    };

    const completed = await attempt('Completed');
    expect(completed.error.message).toContain('cannot be changed');
    expect(completed.updates).toHaveLength(0);
    expect((await attempt('AwaitingPayment')).updates[0]).not.toHaveProperty('status');
    expect((await attempt('In Progress')).updates[0]).toMatchObject({ status: 'Accepted' });
  });

  it('sends datetime-local values with a time zone and shows them back unchanged', () => {
    const iso = localInputToIso('2027-01-15T09:30');
    expect(z.string().datetime().safeParse(iso).success).toBe(true);
    expect(isoToLocalInput(iso)).toBe('2027-01-15T09:30');
    expect(localInputToIso('')).toBeUndefined();
  });

  it('adds no permission override on a plain role change', () => {
    const base = { currentRole: 'Branch Manager', effect: 'DENY', reason: '', expiresDays: '' } as const;
    expect(buildAdminUpdate({ ...base, role: 'Company Admin', permissionKey: '' })).toEqual({
      roleName: 'Company Admin',
    });
    expect(buildAdminUpdate({ ...base, role: 'Branch Manager', permissionKey: '' })).toBeNull();
    expect(
      buildAdminUpdate({
        ...base,
        role: 'Branch Manager',
        permissionKey: 'payout.approve',
        effect: 'ALLOW',
        expiresDays: '1',
        now: 0,
      })
    ).toMatchObject({ override: { effect: 'ALLOW', expiresAt: '1970-01-02T00:00:00.000Z' } });
    expect(workspaceUpdate('Branch Manager', ['security', 'hr'], 'security')).toEqual({
      workspaceKeys: ['hr'],
      defaultWorkspace: null,
    });
  });

  it('reads every notification recipient, not the first page only', async () => {
    const all = Array.from({ length: 1201 }, (_, i) => ({ user_id: `u${i}` }));
    const ids = await readAllUserIds(async (from, to) => ({ data: all.slice(from, to + 1), error: null }));
    expect(ids).toHaveLength(1201);
  });

  it('notices a newest release that has no Android file yet', () => {
    const old = { tag_name: 'v1.0.0', assets: [{ name: 'skavia-latest.apk' }] };
    expect(newestTagWithoutApk([{ tag_name: 'v1.1.0', assets: [] }, old])).toBe('v1.1.0');
    expect(newestTagWithoutApk([old])).toBeNull();
  });

  it('tells a NID placeholder profile from a real specialist', () => {
    expect(isPlaceholderWorker({ title: 'Citizen Member', expected_rate: 0, category_id: null })).toBe(true);
    expect(isPlaceholderWorker({ title: 'Citizen Member', expected_rate: 500 })).toBe(false);
  });

  it('allows staff invites for Super Admin and Company Admin', () => {
    const admin = { isPrimarySuperAdmin: false, assignedBranches: [], effectivePermissions: ['hr.manage'] };
    expect(canAdminInviteStaff({ ...admin, isPrimarySuperAdmin: true, primaryRole: 'Super Admin' })).toBe(true);
    expect(canAdminInviteStaff({ ...admin, primaryRole: 'Company Admin' })).toBe(true);
    expect(canAdminInviteStaff({ ...admin, primaryRole: 'Company Admin', effectivePermissions: [] })).toBe(false);
    expect(canAdminInviteStaff({ ...admin, primaryRole: 'Branch Manager' })).toBe(false);
  });

  it('holds the invitation hierarchy in the database too', () => {
    const sql = fs.readFileSync(
      path.join(process.cwd(), '../supabase/migrations/20261231000001_portal_fixes.sql'),
      'utf8'
    );
    expect(sql).toContain('BEFORE INSERT OR UPDATE OF email, role_name ON public.admin_invitations');
    expect(sql).toContain('BEFORE INSERT OR UPDATE OF email, staff_role ON public.staff_invitations');
    expect(sql).toContain("v_super OR (v_company AND v_row->>'role_name' = 'Branch Manager')");
  });
});
