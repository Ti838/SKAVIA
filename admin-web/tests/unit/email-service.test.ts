import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  sendBookingLifecycleEmail,
  sendDisputeResolutionEmail,
  sendKycDecisionEmail,
  sendPayoutDisbursedEmail,
  sendTransactionalEmail,
} from '@/server/services/email';

describe('Operational Email Service (Brevo / Resend / SMTP)', () => {
  const originalEnv = { ...process.env };
  const originalFetch = globalThis.fetch;

  beforeEach(() => {
    process.env = { ...originalEnv };
    delete process.env.SMTP_HOST;
    delete process.env.SMTP_USER;
    delete process.env.SMTP_PASS;
    delete process.env.BREVO_API_KEY;
    delete process.env.RESEND_API_KEY;
  });

  afterEach(() => {
    process.env = { ...originalEnv };
    globalThis.fetch = originalFetch;
    vi.restoreAllMocks();
  });

  it('delivers via Brevo when prioritized and escapes HTML in payloads', async () => {
    process.env.EMAIL_PROVIDER_PRIORITY = 'brevo,resend';
    process.env.BREVO_API_KEY = 'test-brevo-key';
    process.env.BREVO_FROM_EMAIL = 'ops@skavia.example';
    process.env.BREVO_FROM_NAME = 'SKAVIA Operations';

    const capturedBodies: Array<Record<string, unknown>> = [];
    globalThis.fetch = vi.fn(async (_url, init) => {
      capturedBodies.push(JSON.parse(String(init?.body || '{}')) as Record<string, unknown>);
      return new Response(JSON.stringify({ messageId: '<brevo-msg-1>' }), {
        status: 201,
        headers: { 'Content-Type': 'application/json' },
      });
    }) as typeof fetch;

    const res = await sendKycDecisionEmail({
      to: 'worker@example.com',
      workerName: 'Hasan <script>alert(1)</script>',
      verificationId: 'ver-12345678',
      decision: 'Approved',
      documentType: 'NID',
      reviewNotes: 'All documents verified cleanly.',
    });

    expect(res.status).toBe('Sent');
    expect(res.provider).toBe('brevo');
    expect(res.messageId).toBe('<brevo-msg-1>');
    const htmlContent = String(capturedBodies[0]?.htmlContent || '');
    expect(htmlContent).not.toContain('<script>');
    expect(htmlContent).toContain('&lt;script&gt;alert(1)&lt;/script&gt;');
  });

  it('falls back from Brevo failure to Resend cleanly', async () => {
    process.env.EMAIL_PROVIDER_PRIORITY = 'brevo,resend';
    process.env.BREVO_API_KEY = 'test-brevo-key';
    process.env.BREVO_FROM_EMAIL = 'ops@skavia.example';
    process.env.RESEND_API_KEY = 'test-resend-key';
    process.env.RESEND_FROM = 'SKAVIA <noreply@skavia.example>';

    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ message: 'rate_limit' }), { status: 429 })
      )
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ id: 'resend-msg-99' }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        })
      );
    globalThis.fetch = fetchMock as typeof fetch;

    const res = await sendPayoutDisbursedEmail({
      to: 'worker@example.com',
      workerName: 'Karim Mia',
      payoutId: 'pay-99887766',
      amountBdt: 4250,
      channel: 'bKash',
      destinationMasked: '017****6858',
      gatewayPayoutRef: 'BKS-778899',
    });

    expect(res.status).toBe('Sent');
    expect(res.provider).toBe('resend');
    expect(res.messageId).toBe('resend-msg-99');
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it('sends booking lifecycle and dispute resolution emails cleanly', async () => {
    process.env.EMAIL_PROVIDER_PRIORITY = 'resend';
    process.env.RESEND_API_KEY = 'test-resend-key';
    process.env.RESEND_FROM = 'SKAVIA <noreply@skavia.example>';

    const subjects: string[] = [];
    globalThis.fetch = vi.fn(async (_url, init) => {
      const parsed = JSON.parse(String(init?.body || '{}')) as { subject?: string };
      if (parsed.subject) subjects.push(parsed.subject);
      return new Response(JSON.stringify({ id: 'resend-ok' }), { status: 200 });
    }) as typeof fetch;

    const bookingRes = await sendBookingLifecycleEmail({
      to: 'client@example.com',
      recipientName: 'Rahim Uddin',
      bookingId: 'bk-11223344',
      action: 'assign_worker',
      status: 'Accepted',
      branchName: 'SKAVIA Home',
      workerName: 'Tariqul Islam',
      reason: 'Assigned specialist for evening slot.',
    });

    const disputeRes = await sendDisputeResolutionEmail({
      to: 'client@example.com',
      recipientName: 'Rahim Uddin',
      disputeId: 'disp-44556677',
      status: 'Resolved',
      resolution: 'Partial refund approved.',
      recommendedRefundAmount: 500,
    });

    expect(bookingRes.status).toBe('Sent');
    expect(disputeRes.status).toBe('Sent');
    expect(subjects[0]).toContain('Specialist Assigned');
    expect(subjects[1]).toContain('Dispute Resolved');
  });

  it('returns NotConfigured when no provider keys are present', async () => {
    const res = await sendTransactionalEmail({
      to: 'member@example.com',
      subject: 'Test',
      html: '<p>Hello</p>',
      text: 'Hello',
    });
    expect(res.status).toBe('NotConfigured');
    expect(res.provider).toBe('none');
  });
});
