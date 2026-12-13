import { createHmac } from 'node:crypto';
import { SignJWT } from 'jose';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';
import { middleware } from '@/middleware';
import { generateCreditNotePdf, generatePaymentReceiptPdf } from '@/server/finance/pdf-receipt';
import {
  issueStaffSessionCookieToken,
  verifyStaffSessionToken,
} from '@/server/auth/staff-session';
import {
  sendAdminInvitationEmail,
  sendTransactionalEmail,
} from '@/server/services/email';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { POST as emailWebhookPost } from '@/app/api/public/webhooks/email/route';
import { GET as financeExportsGet } from '@/app/api/admin/finance/exports/route';
import { GET as supportTicketsGet } from '@/app/api/admin/support/tickets/route';

const TEST_SECRET = 'vitest-admin-session-secret-minimum-32-chars-ok';

async function makeTestFirebaseToken(uid: string, email: string, mfaMethod = 'totp') {
  const key = new TextEncoder().encode(TEST_SECRET);
  const jwt = await new SignJWT({
    email,
    mfa_method: mfaMethod,
    auth_time: Math.floor(Date.now() / 1000),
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

async function loginAs(uid: string, email: string): Promise<string> {
  const idToken = await makeTestFirebaseToken(uid, email);
  const req = new Request('http://localhost:3001/api/admin/auth/session', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ idToken, deviceLabel: 'Vitest Isolation Suite' }),
  });
  const res = await loginExchange(req);
  const setCookie = res.headers.get('set-cookie') || '';
  const match = setCookie.match(/skavia_admin_session=([^;]+)/);
  if (!match?.[1]) {
    throw new Error(`Expected session cookie for ${email}, got status ${res.status}`);
  }
  return `skavia_admin_session=${match[1]}`;
}

describe('Enterprise Operations, Portal Isolation, Email & Receipts', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    repo = new InMemoryAdminRepository();
    setTestAdminRepository(repo);
    vi.restoreAllMocks();
  });

  it('enforces public vs admin vs super-admin surface boundaries in middleware', () => {
    const publicReq = new NextRequest('https://www.skavia.local/super-admin', {
      headers: { host: 'www.skavia.local' },
    });
    expect(middleware(publicReq).status).toBe(404);

    const publicNotifReq = new NextRequest('https://www.skavia.local/notifications', {
      headers: { host: 'www.skavia.local' },
    });
    expect(middleware(publicNotifReq).status).toBe(404);

    const adminBlockedSuper = new NextRequest('https://admin.skavia.local/super-admin', {
      headers: { host: 'admin.skavia.local' },
    });
    expect(middleware(adminBlockedSuper).status).toBe(307);

    const adminHrReq = new NextRequest('https://admin.skavia.local/hr', {
      headers: { host: 'admin.skavia.local' },
    });
    expect(middleware(adminHrReq).status).toBe(200);
  });

  it('sends transactional email via Brevo and rejects header injection / missing config', async () => {
    const prevBrevo = process.env.BREVO_API_KEY;
    const prevResend = process.env.RESEND_API_KEY;
    try {
      process.env.BREVO_API_KEY = 'xkeysib-test-brevo';
      delete process.env.RESEND_API_KEY;

      const fetchMock = vi.fn().mockResolvedValueOnce(
        new Response(JSON.stringify({ messageId: '<msg-brevo-1>' }), {
          status: 201,
          headers: { 'Content-Type': 'application/json' },
        })
      );
      vi.stubGlobal('fetch', fetchMock);

      const res = await sendAdminInvitationEmail({
        to: 'invitee@example.com',
        fullName: 'Invited Operations Lead',
        roleName: 'Branch Manager',
        branchNames: ['Tech Division'],
        workspaceNames: ['branches', 'projects'],
        defaultWorkspace: 'projects',
        activationUrl: 'https://admin.skavia.local/activate?token=abc123456',
        expiresAt: new Date(Date.now() + 86_400_000).toISOString(),
        invitedByName: 'Primary Super Admin',
      });

      expect(res.status).toBe('Sent');
      expect(res.provider).toBe('brevo');
      expect(res.messageId).toBe('<msg-brevo-1>');
      expect(fetchMock).toHaveBeenCalledTimes(1);
      const emailPayload = JSON.parse(String(fetchMock.mock.calls[0]?.[1]?.body)) as {
        htmlContent: string;
        textContent: string;
      };
      expect(emailPayload.htmlContent).toContain('Assigned Workspaces');
      expect(emailPayload.htmlContent).toContain('Default Workspace');
      expect(emailPayload.textContent).toContain('Default Workspace: projects');

      delete process.env.BREVO_API_KEY;
      await expect(
        sendTransactionalEmail({
          to: 'nobody@example.com',
          subject: 'Header\r\nInject',
          html: '<p>Hi</p>',
          text: 'Hi',
          templateKey: 'test',
        })
      ).rejects.toThrow('control characters');
    } finally {
      if (prevBrevo) process.env.BREVO_API_KEY = prevBrevo;
      else delete process.env.BREVO_API_KEY;
      if (prevResend) process.env.RESEND_API_KEY = prevResend;
      else delete process.env.RESEND_API_KEY;
    }
  });

  it('does not mask an unverified Resend sender with the Resend test domain', async () => {
    const previous = {
      apiKey: process.env.RESEND_API_KEY,
      from: process.env.RESEND_FROM,
      priority: process.env.EMAIL_PROVIDER_PRIORITY,
    };
    const fetchMock = vi.fn().mockResolvedValue(
      new Response('{"message":"domain is not verified"}', { status: 403 })
    );
    try {
      process.env.RESEND_API_KEY = 're_test_key';
      process.env.RESEND_FROM = 'SKAVIA <noreply@unverified.example>';
      process.env.EMAIL_PROVIDER_PRIORITY = 'resend';
      vi.stubGlobal('fetch', fetchMock);

      const result = await sendTransactionalEmail({
        to: `recipient-${Date.now()}@example.com`,
        subject: 'SKAVIA invitation',
        html: '<p>Invitation</p>',
        text: 'Invitation',
        templateKey: 'admin_invitation',
      });

      expect(result.status).toBe('DeliveryFailed');
      expect(result.provider).toBe('resend');
      expect(result.error).toContain('Resend HTTP 403');
      expect(fetchMock).toHaveBeenCalledTimes(1);
      expect(JSON.parse(String(fetchMock.mock.calls[0]?.[1]?.body))).toMatchObject({
        from: 'SKAVIA <noreply@unverified.example>',
      });
    } finally {
      vi.unstubAllGlobals();
      if (previous.apiKey) process.env.RESEND_API_KEY = previous.apiKey;
      else delete process.env.RESEND_API_KEY;
      if (previous.from) process.env.RESEND_FROM = previous.from;
      else delete process.env.RESEND_FROM;
      if (previous.priority) process.env.EMAIL_PROVIDER_PRIORITY = previous.priority;
      else delete process.env.EMAIL_PROVIDER_PRIORITY;
    }
  });

  it('rejects unverified email webhook requests and accepts valid signed Resend payloads', async () => {
    const prevSecret = process.env.RESEND_WEBHOOK_SECRET;
    try {
      const secretRaw = Buffer.from('whsec_test_secret_bytes', 'utf8');
      process.env.RESEND_WEBHOOK_SECRET = `whsec_${secretRaw.toString('base64')}`;

      const badReq = new Request('https://admin.skavia.local/api/public/webhooks/email', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ type: 'email.delivered', data: { email_id: 'm1' } }),
      });
      const badRes = await emailWebhookPost(badReq);
      expect(badRes.status).toBe(401);

      const svixId = 'msg_12345';
      const ts = String(Math.floor(Date.now() / 1000));
      const payload = JSON.stringify({ type: 'email.delivered', data: { email_id: 'm1' } });
      const hmac = createHmac('sha256', secretRaw)
        .update(`${svixId}.${ts}.${payload}`)
        .digest('base64');

      const goodReq = new Request('https://admin.skavia.local/api/public/webhooks/email', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'svix-id': svixId,
          'svix-timestamp': ts,
          'svix-signature': `v1,${hmac}`,
        },
        body: payload,
      });
      const goodRes = await emailWebhookPost(goodReq);
      expect(goodRes.status).toBe(200);
    } finally {
      if (prevSecret) process.env.RESEND_WEBHOOK_SECRET = prevSecret;
      else delete process.env.RESEND_WEBHOOK_SECRET;
    }
  });

  it('generates valid binary PDFs for payment receipts and refund credit notes', () => {
    const receiptPdf = generatePaymentReceiptPdf({
      receiptNumber: 'RCP-202612-123456',
      invoiceNumber: 'INV-202612-123456',
      customerName: 'Nadia Rahman',
      customerEmail: 'nadia@example.com',
      serviceRef: 'Order ORD-102',
      amountBdt: 2500,
      currency: 'BDT',
      paymentMethod: 'bKash',
      gatewayTxId: 'VAL-998877',
      status: 'Paid',
      paidAt: '2026-12-05T10:00:00Z',
    });
    expect(receiptPdf.subarray(0, 8).toString('utf8')).toContain('%PDF-1.4');
    expect(receiptPdf.toString('utf8')).toContain('RCP-202612-123456');

    const crnPdf = generateCreditNotePdf({
      creditNoteNumber: 'CRN-202612-ABCDEF12',
      customerName: 'Nadia Rahman',
      paymentId: 'pay-123',
      refundAmount: 500,
      currency: 'BDT',
      gatewayRefundId: 'REF-4455',
      reason: 'Partial scope adjustment',
      issuedAt: '2026-12-05T12:00:00Z',
    });
    expect(crnPdf.subarray(0, 8).toString('utf8')).toContain('%PDF-1.4');
    expect(crnPdf.toString('utf8')).toContain('CRN-202612-ABCDEF12');
  });

  it('prevents atomic admin invitation replay via claimInvitationForSetup', async () => {
    const inv = await repo.createAdminInvitation({
      fullName: 'Branch Lead',
      email: 'lead@example.com',
      roleName: 'Branch Manager',
      branchIds: [TEST_IDS.branches.TECH],
      workspaceKeys: ['dashboard', 'branches'],
      defaultWorkspace: 'dashboard',
      permissionProfile: [],
      tokenHash: 'hash-claim-test',
      requireApproval: true,
      expiresAt: new Date(Date.now() + 3_600_000).toISOString(),
      invitedBy: TEST_IDS.users.superAdmin,
    });

    const first = await repo.claimInvitationForSetup(inv.invitation_id);
    const second = await repo.claimInvitationForSetup(inv.invitation_id);
    expect(first).toBe(true);
    expect(second).toBe(false);
  });

  it('issues and validates isolated staff HMAC cookies and HR department/invite workflows', async () => {
    const issued = issueStaffSessionCookieToken({
      userId: 'staff-user-1',
      staffId: 'staff-profile-1',
      ttlHours: 2,
    });
    const verified = verifyStaffSessionToken(issued.token);
    expect(verified?.uid).toBe('staff-user-1');
    expect(verified?.sid).toBe('staff-profile-1');
    expect(verifyStaffSessionToken(`${issued.token}tamper`)).toBeNull();

    const dept = await repo.createDepartment({
      code: 'SUPP',
      name: 'Customer Helpline Desk',
    });
    expect(dept.code).toBe('SUPP');

    const inviteRes = await repo.createStaffInvitation({
      fullName: 'Tariq Hasan',
      email: 'tariq@example.com',
      departmentId: dept.department_id,
      designation: 'Support Specialist',
      employeeCategory: 'Customer Support',
      permissionKeys: ['staff.self'],
      staffRole: 'Support Agent',
      employmentType: 'FullTime',
      expiresInHours: 48,
      invitedBy: TEST_IDS.users.superAdmin,
      invitedByName: 'Primary Super Admin',
      activationOrigin: 'https://admin.skavia.local',
    });
    expect(inviteRes.invitation.email).toBe('tariq@example.com');
  });

  it('blocks Branch Manager from admin finance exports while allowing Super Admin CSV export and support queue', async () => {
    const bmCookie = await loginAs(TEST_IDS.users.branchManagerTech, 'tech.manager@skavia.com');
    const bmRes = await financeExportsGet(
      new Request('https://admin.skavia.local/api/admin/finance/exports?dataset=payments', {
        headers: { cookie: bmCookie },
      })
    );
    expect(bmRes.status).toBe(403);

    const saCookie = await loginAs(TEST_IDS.users.superAdmin, 'superadmin@skavia.local');
    const saRes = await financeExportsGet(
      new Request('https://admin.skavia.local/api/admin/finance/exports?dataset=payments', {
        headers: { cookie: saCookie },
      })
    );
    expect(saRes.status).toBe(200);
    expect(saRes.headers.get('content-type')).toContain('text/csv');

    const supportRes = await supportTicketsGet(
      new Request('https://admin.skavia.local/api/admin/support/tickets', {
        headers: { cookie: saCookie },
      })
    );
    expect(supportRes.status).toBe(200);
  });
});
