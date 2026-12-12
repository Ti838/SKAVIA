import { beforeEach, describe, expect, it } from 'vitest';
import { SignJWT } from 'jose';
import { setTestAdminRepository } from '@/server/db/store-factory';
import { executeSslCommerzRefund, querySslCommerzRefundStatus } from '@/server/payments/sslcommerz-refund';
import { InMemoryAdminRepository, TEST_IDS } from '../helpers/in-memory-store';

import { POST as loginExchange } from '@/app/api/admin/auth/session/route';
import { POST as resolveDisputeRoute } from '@/app/api/admin/disputes/[id]/resolve/route';
import {
  PATCH as decideApprovalRoute,
  POST as requestApprovalRoute,
} from '@/app/api/admin/finance/approvals/route';
import { POST as settlePayoutRoute } from '@/app/api/admin/finance/payouts/[id]/settle/route';
import { POST as archiveFinanceRequestRoute } from '@/app/api/admin/finance/requests/archive/route';
import { POST as archiveSupportTicketRoute } from '@/app/api/admin/support/tickets/[id]/archive/route';
import { POST as reconcileRoute } from '@/app/api/admin/finance/reconcile/route';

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

async function loginAs(uid: string, email: string, mfaMethod?: string) {
  const idToken = await makeTestFirebaseToken(uid, email, mfaMethod);
  const req = new Request('http://localhost:3001/api/admin/auth/session', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ idToken, deviceLabel: 'Finance Test Harness' }),
  });
  const res = await loginExchange(req);
  expect(res.status).toBe(200);
  const cookie = (res.headers.get('set-cookie') || '').split(';')[0] || '';
  return { cookie };
}

describe('Phase 4 — Financial Execution, Refunds, Payouts & Disputes', () => {
  let repo: InMemoryAdminRepository;

  beforeEach(() => {
    process.env.SKAVIA_TEST_MODE = 'harness';
    process.env.ADMIN_SESSION_SECRET = TEST_SECRET;
    process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID = 'skavia-113a3';
    delete process.env.SSLCOMMERZ_STORE_ID;
    delete process.env.SSLCOMMERZ_STORE_PASSWD;
    repo = new InMemoryAdminRepository();
    setTestAdminRepository(repo);
  });

  it('rejects SSLCommerz refund gracefully when credentials or bank_tran_id are missing and executes when mocked gateway succeeds', async () => {
    const noCreds = await executeSslCommerzRefund({
      bankTranId: 'BANK-TX-001',
      refundAmount: 1500,
      refundRemarks: 'Cancelled order',
      refeId: 'ref-001',
      refundTransId: 'SKRF-001',
    });
    expect(noCreds.success).toBe(false);
    expect(noCreds.apiConnect).toBe('NOT_CONFIGURED');

    process.env.SSLCOMMERZ_STORE_ID = 'testbox';
    process.env.SSLCOMMERZ_STORE_PASSWD = 'qwerty';
    process.env.SSLCOMMERZ_IS_SANDBOX = 'true';

    const missingBankTx = await executeSslCommerzRefund({
      bankTranId: '   ',
      refundAmount: 1500,
      refundRemarks: 'Missing bank tx',
      refeId: 'ref-002',
      refundTransId: 'SKRF-002',
    });
    expect(missingBankTx.success).toBe(false);
    expect(missingBankTx.apiConnect).toBe('INVALID_REQUEST');

    let capturedUrl = '';
    const mockFetch: typeof fetch = async (input) => {
      capturedUrl = String(input);
      return new Response(
        JSON.stringify({
          API_Connect: 'DONE',
          bank_tran_id: 'BANK-TX-999',
          trans_id: 'SKV-999',
          refund_ref_id: 'SSLREF-777888',
          status: 'success',
          errorReason: '',
        }),
        { status: 200, headers: { 'content-type': 'application/json' } }
      );
    };

    const ok = await executeSslCommerzRefund(
      {
        bankTranId: 'BANK-TX-999',
        refundAmount: 2250,
        refundRemarks: 'Verified dispute refund',
        refeId: 'ref-003',
        refundTransId: 'SKRF-003',
      },
      mockFetch
    );

    expect(ok.success).toBe(true);
    expect(ok.refundRefId).toBe('SSLREF-777888');
    expect(capturedUrl).toContain('sandbox.sslcommerz.com/validator/api/merchantTransIDvalidationAPI.php');
    expect(capturedUrl).toContain('refund_amount=2250.00');
    expect(capturedUrl).toContain('refund_trans_id=SKRF-003');
  });

  it('queries refund status separately and exposes the final gateway state', async () => {
    process.env.SSLCOMMERZ_STORE_ID = 'testbox';
    process.env.SSLCOMMERZ_STORE_PASSWD = 'qwerty';
    process.env.SSLCOMMERZ_IS_SANDBOX = 'true';
    let capturedUrl = '';
    const processing = await querySslCommerzRefundStatus('SSLREF-PENDING-1', async () =>
      new Response(JSON.stringify({ API_Connect: 'DONE', status: 'processing' }), { status: 200 })
    );
    expect(processing.success).toBe(true);
    expect(processing.gatewayStatus).toBe('processing');

    const result = await querySslCommerzRefundStatus('SSLREF-STATUS-1', async (input) => {
      capturedUrl = String(input);
      return new Response(JSON.stringify({ APIConnect: 'DONE', status: 'refunded' }), { status: 200 });
    });
    expect(capturedUrl).toContain('refund_ref_id=SSLREF-STATUS-1');
    expect(result.success).toBe(true);
    expect(result.gatewayStatus).toBe('refunded');
  });

    it('archives pending payout requests reversibly without changing pending totals or terminal status', async () => {
      const payoutId = '55555555-5555-4555-8555-555555555555';
      const completedPayoutId = '66666666-6666-4666-8666-666666666666';
      repo.seedTestPayout({
        payout_id: payoutId,
        worker_profile_id: 'wp-archive-test',
        worker_name: 'Archive Test Worker',
        amount: 1250,
        channel: 'bKash',
        destination_masked: '017****555',
        status: 'Requested',
        approval_id: null,
        gateway_payout_ref: null,
        created_at: new Date().toISOString(),
        processed_at: null,
      });
      repo.seedTestPayout({
        payout_id: completedPayoutId,
        worker_profile_id: 'wp-archive-completed',
        worker_name: 'Completed Worker',
        amount: 500,
        channel: 'Bank',
        destination_masked: '****1234',
        status: 'Disbursed',
        approval_id: null,
        gateway_payout_ref: 'BANK-DONE-1234',
        created_at: new Date().toISOString(),
        processed_at: new Date().toISOString(),
      });
      const superAdmin = await loginAs(
        TEST_IDS.users.superAdmin,
        'superadmin@skavia.com',
        'passkey'
      );

      const archiveRes = await archiveFinanceRequestRoute(
        new Request('http://localhost:3001/api/admin/finance/requests/archive', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ requestType: 'payout', entityId: payoutId, action: 'archive' }),
        })
      );
      expect(archiveRes.status).toBe(200);
      const newApprovalForArchivedPayout = await requestApprovalRoute(
        new Request('http://localhost:3001/api/admin/finance/approvals', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({
            actionType: 'PAYOUT_APPROVAL',
            entityId: payoutId,
            reason: 'Archived payouts cannot be approved until restored.',
            idempotencyKey: `archive-test-new-approval-${payoutId}`,
          }),
        })
      );
      expect(newApprovalForArchivedPayout.status).toBe(409);
      const activeSnapshot = await repo.getFinanceSnapshot(null);
      expect(activeSnapshot.payoutRequests.some((request) => request.payout_id === payoutId)).toBe(false);
      expect(activeSnapshot.summary.pendingPayoutsAmount).toBe(1250);

      const archivedSnapshot = await repo.getFinanceSnapshot(null, 'archived');
      expect(archivedSnapshot.payoutRequests).toHaveLength(1);
      expect(archivedSnapshot.payoutRequests[0]?.archived_at).toBeTruthy();
      expect(
        (await repo.getFinanceSnapshot(null, 'all')).payoutRequests.map((payout) => payout.payout_id)
      ).toContain(payoutId);

      const restoreRes = await archiveFinanceRequestRoute(
        new Request('http://localhost:3001/api/admin/finance/requests/archive', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ requestType: 'payout', entityId: payoutId, action: 'restore' }),
        })
      );
      expect(restoreRes.status).toBe(200);
      expect((await repo.getFinanceSnapshot(null)).payoutRequests.map((payout) => payout.payout_id)).toContain(payoutId);

      const terminalArchiveRes = await archiveFinanceRequestRoute(
        new Request('http://localhost:3001/api/admin/finance/requests/archive', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ requestType: 'payout', entityId: completedPayoutId, action: 'archive' }),
        })
      );
      expect(terminalArchiveRes.status).toBe(409);

      const approval = await repo.createApprovalRequest({
        actionType: 'PAYOUT_APPROVAL',
        entityType: 'payout_request',
        entityId: payoutId,
        branchId: null,
        payload: { amount: 1250 },
        idempotencyKey: `archive-test-${payoutId}`,
        makerUserId: TEST_IDS.users.companyAdmin,
        makerReason: 'Archive workflow security test request.',
      });
      const archiveLinkedPayoutRes = await archiveFinanceRequestRoute(
        new Request('http://localhost:3001/api/admin/finance/requests/archive', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ requestType: 'payout', entityId: payoutId, action: 'archive' }),
        })
      );
      expect(archiveLinkedPayoutRes.status).toBe(409);
      expect((await archiveLinkedPayoutRes.json()).error.code).toBe('LINKED_APPROVAL_ACTIVE');

      const archiveApprovalRes = await archiveFinanceRequestRoute(
        new Request('http://localhost:3001/api/admin/finance/requests/archive', {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({
            requestType: 'approval',
            entityId: approval.approval_id,
            action: 'archive',
          }),
        })
      );
      expect(archiveApprovalRes.status).toBe(200);
      const decideArchivedApprovalRes = await decideApprovalRoute(
        new Request('http://localhost:3001/api/admin/finance/approvals', {
          method: 'PATCH',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({
            approvalId: approval.approval_id,
            decision: 'Approved',
            checkerNotes: 'This archived approval must not execute.',
          }),
        })
      );
      expect(decideArchivedApprovalRes.status).toBe(409);
      expect((await decideArchivedApprovalRes.json()).error.code).toBe('APPROVAL_ARCHIVED');
    });

    it('archives only resolved support tickets and preserves their threaded history for restore', async () => {
      const ticketId = '77777777-7777-4777-8777-777777777777';
      const openTicketId = '88888888-8888-4888-8888-888888888888';
      const now = new Date().toISOString();
      const closedTicket = {
        ticket_id: ticketId,
        ticket_number: 'SKV-SUP-ARCH-1',
        requester_id: TEST_IDS.users.companyAdmin,
        requester_name: 'Test Requester',
        requester_email: 'requester@skavia.com',
        requester_role: 'customer',
        category: 'Payment',
        priority: 'Medium',
        subject: 'Payment status question',
        description: 'Please check the status of the payment.',
        attachment_urls: [],
        status: 'CLOSED',
        assigned_to: null,
        assigned_to_name: null,
        branch_id: null,
        service_request_id: null,
        project_id: null,
        escalated_to_admin: false,
        first_response_at: now,
        resolved_at: now,
        closed_at: now,
        reopened_count: 0,
        archived_at: null,
        archived_by: null,
        created_at: now,
        updated_at: now,
        messages: [
          {
            message_id: 'ticket-message-archive-1',
            sender_id: TEST_IDS.users.companyAdmin,
            sender_role: 'customer',
            is_internal_note: false,
            body: 'Please check the status of the payment.',
            attachment_urls: [],
            created_at: now,
          },
        ],
      };
      repo.seedTestSupportTicket(closedTicket);
      repo.seedTestSupportTicket({
        ...closedTicket,
        ticket_id: openTicketId,
        ticket_number: 'SKV-SUP-OPEN-1',
        status: 'OPEN',
        resolved_at: null,
        closed_at: null,
        messages: [],
      });

      const superAdmin = await loginAs(
        TEST_IDS.users.superAdmin,
        'superadmin@skavia.com',
        'passkey'
      );
      const archiveRes = await archiveSupportTicketRoute(
        new Request(`http://localhost:3001/api/admin/support/tickets/${ticketId}/archive`, {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ action: 'archive' }),
        }),
        { params: Promise.resolve({ id: ticketId }) }
      );
      expect(archiveRes.status).toBe(200);
      expect(
        (await repo.listSupportTickets({ branchFilter: null })).some((ticket) => ticket.ticket_id === ticketId)
      ).toBe(false);
      const archived = await repo.listSupportTickets({ branchFilter: null, archivedOnly: true });
      expect(archived.find((ticket) => ticket.ticket_id === ticketId)?.messages[0]?.body).toBe(
        'Please check the status of the payment.'
      );

      const restoreRes = await archiveSupportTicketRoute(
        new Request(`http://localhost:3001/api/admin/support/tickets/${ticketId}/archive`, {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ action: 'restore' }),
        }),
        { params: Promise.resolve({ id: ticketId }) }
      );
      expect(restoreRes.status).toBe(200);

      const openArchiveRes = await archiveSupportTicketRoute(
        new Request(`http://localhost:3001/api/admin/support/tickets/${openTicketId}/archive`, {
          method: 'POST',
          headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
          body: JSON.stringify({ action: 'archive' }),
        }),
        { params: Promise.resolve({ id: openTicketId }) }
      );
      expect(openArchiveRes.status).toBe(409);
    });

  it('enforces dual-control Maker-Checker approval and MFS/Bank disbursement settlement on worker payouts', async () => {
    const payoutId = '44444444-4444-4444-8444-444444444444';
    repo.seedTestPayout({
      payout_id: payoutId,
      worker_profile_id: 'wp-test-01',
      worker_name: 'Hasan Electrician',
      amount: 1700,
      channel: 'bKash',
      destination_masked: '017****890',
      status: 'Requested',
      approval_id: null,
      gateway_payout_ref: null,
      created_at: new Date().toISOString(),
      processed_at: null,
    });

    const company = await loginAs(TEST_IDS.users.companyAdmin, 'ops@skavia.com', 'totp');
    const superAdmin = await loginAs(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'passkey'
    );

    // 1. Company admin submits PAYOUT_APPROVAL
    const createRes = await requestApprovalRoute(
      new Request('http://localhost:3001/api/admin/finance/approvals', {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie: company.cookie },
        body: JSON.stringify({
          actionType: 'PAYOUT_APPROVAL',
          entityId: payoutId,
          amount: 1700,
          reason: 'Verified completed jobs payout to 017****890',
          idempotencyKey: `mc-payout-${payoutId}`,
        }),
      })
    );
    expect(createRes.status).toBe(201);
    const createdJson = (await createRes.json()) as {
      approval: { approval_id: string; status: string };
    };

    // 2. Company admin without payout.approve is blocked (403);
    // Super Admin creating their own request is also blocked from self-approval (409).
    const unprivRes = await decideApprovalRoute(
      new Request('http://localhost:3001/api/admin/finance/approvals', {
        method: 'PATCH',
        headers: { 'content-type': 'application/json', cookie: company.cookie },
        body: JSON.stringify({
          approvalId: createdJson.approval.approval_id,
          decision: 'Approved',
          checkerNotes: 'Attempted unauthorized approval check',
        }),
      })
    );
    expect(unprivRes.status).toBe(403);

    const selfMadeRes = await requestApprovalRoute(
      new Request('http://localhost:3001/api/admin/finance/approvals', {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({
          actionType: 'COMMISSION_CHANGE',
          entityId: TEST_IDS.branches.TECH,
          feePercent: 0.14,
          reason: 'Self-approval conflict check rule',
          idempotencyKey: `mc-self-check-${payoutId}`,
        }),
      })
    );
    expect(selfMadeRes.status).toBe(201);
    const selfMadeJson = (await selfMadeRes.json()) as { approval: { approval_id: string } };
    const selfRes = await decideApprovalRoute(
      new Request('http://localhost:3001/api/admin/finance/approvals', {
        method: 'PATCH',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({
          approvalId: selfMadeJson.approval.approval_id,
          decision: 'Approved',
          checkerNotes: 'Attempted Super Admin self-approval check',
        }),
      })
    );
    expect(selfRes.status).toBe(403);
    const selfJson = (await selfRes.json()) as { error: { code: string } };
    expect(selfJson.error.code).toBe('MAKER_CHECKER_VIOLATION');

    // 3. Super Admin approves as Checker
    const approveRes = await decideApprovalRoute(
      new Request('http://localhost:3001/api/admin/finance/approvals', {
        method: 'PATCH',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({
          approvalId: createdJson.approval.approval_id,
          decision: 'Approved',
          checkerNotes: 'Verified ledger balance & worker KYC',
        }),
      })
    );
    expect(approveRes.status).toBe(200);

    // 4. Ops records external bKash TRX reference to disburse payout
    const settleRes = await settlePayoutRoute(
      new Request(`http://localhost:3001/api/admin/finance/payouts/${payoutId}/settle`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({
          gatewayPayoutRef: 'BKASH-B2C-881122',
          notes: 'Settled via bKash merchant portal',
        }),
      }),
      { params: Promise.resolve({ id: payoutId }) }
    );
    expect(settleRes.status).toBe(200);
    const settledJson = (await settleRes.json()) as {
      payout: { status: string; gateway_payout_ref: string };
    };
    expect(settledJson.payout.status).toBe('Disbursed');
    expect(settledJson.payout.gateway_payout_ref).toBe('BKASH-B2C-881122');
  });

  it('queues Maker-Checker refund approval when resolving a dispute with RefundRecommendation and executes reconciliation', async () => {
    const superAdmin = await loginAs(
      TEST_IDS.users.superAdmin,
      'superadmin@skavia.com',
      'passkey'
    );
    const disputes = await repo.listDisputes({ branchFilter: null });
    expect(disputes.length).toBeGreaterThan(0);
    const targetDispute = disputes[0];
    if (!targetDispute) throw new Error('Expected seeded dispute');

    const resolveRes = await resolveDisputeRoute(
      new Request(`http://localhost:3001/api/admin/disputes/${targetDispute.dispute_id}/resolve`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({
          status: 'Resolved',
          noteType: 'RefundRecommendation',
          recommendedRefundAmount: 1200,
          resolution: 'Technician arrived 3 hours late; issuing partial customer refund of 1200 BDT.',
        }),
      }),
      { params: Promise.resolve({ id: targetDispute.dispute_id }) }
    );
    expect(resolveRes.status).toBe(200);

    const financeSnapshot = await repo.getFinanceSnapshot(null);
    expect(
      financeSnapshot.approvals.some(
        (a) =>
          a.action_type === 'REFUND_APPROVAL' &&
          a.payload.amount === 1200 &&
          a.status === 'Pending'
      )
    ).toBe(true);

    const reconRes = await reconcileRoute(
      new Request('http://localhost:3001/api/admin/finance/reconcile', {
        method: 'POST',
        headers: { 'content-type': 'application/json', cookie: superAdmin.cookie },
        body: JSON.stringify({}),
      })
    );
    expect(reconRes.status).toBe(200);
    const reconJson = (await reconRes.json()) as {
      reconciliation: { status: string; variance_amount: number };
    };
    expect(reconJson.reconciliation.status).toBe('Matched');
    expect(reconJson.reconciliation.variance_amount).toBe(0);
  });
});
