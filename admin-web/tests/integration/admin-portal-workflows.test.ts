import { randomUUID } from 'node:crypto';
import { beforeEach, describe, expect, it } from 'vitest';
import { SignJWT } from 'jose';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { POST as stepUpRoute } from '@/app/api/admin/auth/step-up/route';
import {
  GET as notificationsGetRoute,
  POST as notificationsPostRoute,
} from '@/app/api/admin/notifications/route';
import { PATCH as teamsTaskPatchRoute } from '@/app/api/admin/teams/route';
import { GET as bookingsListRoute } from '@/app/api/admin/bookings/route';
import { PATCH as bookingUpdateRoute } from '@/app/api/admin/bookings/[id]/route';
import { PATCH as workerUpdateRoute } from '@/app/api/admin/workers/[id]/route';
import { GET as publicDistributionRoute } from '@/app/api/public/distribution/route';
import { POST as sendPhoneOtpRoute } from '@/app/api/public/auth/phone/send-otp/route';
import { POST as sendEmailOtpRoute } from '@/app/api/public/auth/email/send-otp/route';
import { POST as publicContactRoute } from '@/app/api/public/contact/route';

const TEST_SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';

async function makeTestFirebaseToken(uid: string, email: string, mfaMethod?: string) {
  const key = new TextEncoder().encode(TEST_SECRET);
  const jwt = await new SignJWT({
    email,
    auth_time: Math.floor(Date.now() / 1000),
    ...(mfaMethod ? { mfa_method: mfaMethod } : {}),
  })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(uid)
    .setIssuer('skavia-test-harness')
    .setAudience('skavia-113a3')
    .setIssuedAt()
    .setExpirationTime('10m')
    .sign(key);
  return `test-harness.${jwt}`;
}

async function loginAs(
  uid: string,
  email: string,
  mfaMethod?: string
): Promise<{ cookie: string }> {
  const idToken = await makeTestFirebaseToken(uid, email, mfaMethod);
  const res = await loginExchange(
    new Request('http://localhost:3001/api/admin/auth/session', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ idToken, deviceLabel: 'Phase6 Vitest' }),
    })
  );
  expect(res.status).toBe(200);
  const setCookie = res.headers.get('set-cookie') || '';
  return { cookie: setCookie.split(';')[0] || '' };
}

describe('Phase 6 Admin Web Completeness & Empty DB Contracts', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    repo = new InMemoryAdminRepository();
    setTestAdminRepository(repo);
  });

  it('enforces RBAC & Step-Up on /api/admin/notifications and records audit log', async () => {
    const unauth = await notificationsGetRoute(
      new Request('http://localhost:3001/api/admin/notifications')
    );
    expect(unauth.status).toBe(401);

    const { cookie } = await loginAs(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'totp'
    );

    const freshToken = await makeTestFirebaseToken(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'totp'
    );
    await stepUpRoute(
      new Request('http://localhost:3001/api/admin/auth/step-up', {
        method: 'POST',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({ idToken: freshToken }),
      })
    );

    const sendRes = await notificationsPostRoute(
      new Request('http://localhost:3001/api/admin/notifications', {
        method: 'POST',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({
          targetMode: 'role',
          targetRole: 'Worker',
          title: 'Compliance Reminder',
          body: 'Please keep your trade certificates updated.',
          category: 'system',
        }),
      })
    );
    expect(sendRes.status).toBe(201);
    const sendBody = (await sendRes.json()) as { ok: boolean; sentCount: number };
    expect(sendBody.ok).toBe(true);
    expect(sendBody.sentCount).toBeGreaterThan(0);

    const listRes = await notificationsGetRoute(
      new Request('http://localhost:3001/api/admin/notifications', {
        headers: { cookie },
      })
    );
    expect(listRes.status).toBe(200);
    const listBody = (await listRes.json()) as { notifications: Array<{ title: string }> };
    expect(listBody.notifications.some((n) => n.title === 'Compliance Reminder')).toBe(true);
    expect(
      repo.auditLogs.some((a) => a.action === 'notification.broadcast.sent')
    ).toBe(true);
  });

  it('updates turnkey project task status via PATCH /api/admin/teams and audits', async () => {
    const { cookie } = await loginAs(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'totp'
    );

    const taskId = randomUUID();
    repo.projects[0]?.tasks.push({
      task_id: taskId,
      title: 'Inspect electrical panel',
      status: 'Submitted',
      priority: 'High',
      deadline: null,
    });

    const patchRes = await teamsTaskPatchRoute(
      new Request('http://localhost:3001/api/admin/teams', {
        method: 'PATCH',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({
          taskId,
          status: 'Verified',
          revisionNotes: 'Verified against site photos',
        }),
      })
    );
    expect(patchRes.status).toBe(200);
    expect(repo.projects[0]?.tasks[0]?.status).toBe('Verified');
    expect(
      repo.auditLogs.some((a) => a.action === 'project.task.status_updated')
    ).toBe(true);
  });

  it('supports booking Cancelled/Canceled spelling parity and direct booking/worker lookups', async () => {
    const { cookie } = await loginAs(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'totp'
    );

    const freshToken = await makeTestFirebaseToken(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'totp'
    );
    await stepUpRoute(
      new Request('http://localhost:3001/api/admin/auth/step-up', {
        method: 'POST',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({ idToken: freshToken }),
      })
    );

    // Cancel a booking -> Admin store sets 'Canceled'
    const cancelRes = await bookingUpdateRoute(
      new Request(`http://localhost:3001/api/admin/bookings/${TEST_IDS.bookings.techBooking}`, {
        method: 'PATCH',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({
          action: 'cancel',
          reason: 'Customer rescheduled offsite maintenance window',
        }),
      }),
      { params: Promise.resolve({ id: TEST_IDS.bookings.techBooking }) }
    );
    expect(cancelRes.status).toBe(200);

    // Filtering by Flutter spelling 'Cancelled' returns 'Canceled' booking too
    const listCancelledRes = await bookingsListRoute(
      new Request('http://localhost:3001/api/admin/bookings?status=Cancelled', {
        headers: { cookie },
      })
    );
    expect(listCancelledRes.status).toBe(200);
    const listCancelledBody = (await listCancelledRes.json()) as {
      bookings: Array<{ service_request_id: string }>;
    };
    expect(
      listCancelledBody.bookings.some(
        (b) => b.service_request_id === TEST_IDS.bookings.techBooking
      )
    ).toBe(true);

    // Direct worker lookup via PATCH /api/admin/workers/[id]
    const workerId = repo.workers[0]?.worker_profile_id;
    expect(workerId).toBeTruthy();
    const assignRes = await workerUpdateRoute(
      new Request(`http://localhost:3001/api/admin/workers/${workerId}`, {
        method: 'PATCH',
        headers: { cookie, 'content-type': 'application/json' },
        body: JSON.stringify({
          action: 'assign_branch',
          branchId: TEST_IDS.branches.HOME,
          reason: 'Operational reassignment to HOME branch',
        }),
      }),
      { params: Promise.resolve({ id: workerId! }) }
    );
    expect(assignRes.status).toBe(200);
  });

  it('returns android.published: false cleanly from public distribution when no releases exist', async () => {
    repo.releases = [];
    delete process.env.NEXT_PUBLIC_ANDROID_APK_URL;
    const res = await publicDistributionRoute(
      new Request('http://localhost:3001/api/public/distribution?platform=android&channel=stable')
    );
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      android: { published: boolean; releaseId: string | null; apkUrl: string };
    };
    expect(body.android.published).toBe(false);
    expect(body.android.releaseId).toBeNull();
    expect(body.android.apkUrl).toBe('');
  });

  it('rejects invalid input and refuses demo OTP fallback or fake contact success when providers/DB are unconfigured', async () => {
    const badPhoneRes = await sendPhoneOtpRoute(
      new Request('http://localhost:3001/api/public/auth/phone/send-otp', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phoneNumber: '123' }),
      })
    );
    expect(badPhoneRes.status).toBe(400);

    const noProviderPhoneRes = await sendPhoneOtpRoute(
      new Request('http://localhost:3001/api/public/auth/phone/send-otp', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ phoneNumber: '01704872142' }),
      })
    );
    expect(noProviderPhoneRes.status).toBeGreaterThanOrEqual(500);
    const noPhoneBody = (await noProviderPhoneRes.json()) as Record<string, unknown>;
    expect(noPhoneBody.otp).toBeUndefined();
    expect(noPhoneBody.deliveryChannel).toBeUndefined();

    const noProviderEmailRes = await sendEmailOtpRoute(
      new Request('http://localhost:3001/api/public/auth/email/send-otp', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ email: 'tester@example.com' }),
      })
    );
    expect(noProviderEmailRes.status).toBeGreaterThanOrEqual(500);
    const noEmailBody = (await noProviderEmailRes.json()) as Record<string, unknown>;
    expect(noEmailBody.otp).toBeUndefined();

    const badContactRes = await publicContactRoute(
      new Request('http://localhost:3001/api/public/contact', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ name: 'A', contact: 'x', message: 'short' }),
      })
    );
    expect(badContactRes.status).toBe(400);

    const unconfiguredContactRes = await publicContactRoute(
      new Request('http://localhost:3001/api/public/contact', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          name: 'Tariqul Islam',
          contact: '+8801711223344',
          inquiryType: 'general',
          branch: 'TECH',
          message: 'Requesting commercial HVAC inspection in Gulshan-2.',
        }),
      })
    );
    expect(unconfiguredContactRes.status).toBeGreaterThanOrEqual(500);
  });
});
