import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { POST as contactPost } from '@/app/api/public/contact/route';
import { POST as nidVerificationPost } from '@/app/api/public/user/nid-verification/route';
import { POST as portalPost } from '@/app/api/public/portal/route';

const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');

describe('SKAVIA Phase 8 - Security, Data Integrity & Rate-Limit Hardening', () => {
  it('enforces per-IP sliding-window throttling on POST /api/public/contact', async () => {
    const testIp = '203.0.113.241';
    const validPayload = {
      name: 'Tahmid Hasan',
      contact: 'tahmid@example.com',
      inquiryType: 'general',
      branch: 'TECH',
      message: 'Testing real inquiry input validation and rate throttling behavior.',
    };

    // Hits 1-5 pass the IP limiter (may return 503/500 when Supabase env is unset in unit tests, never 429)
    for (let i = 0; i < 5; i += 1) {
      const res = await contactPost(
        new Request('http://localhost/api/public/contact', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-forwarded-for': testIp,
          },
          body: JSON.stringify(validPayload),
        })
      );
      expect(res.status).not.toBe(429);
    }

    // Hit 6 within 15 minutes triggers HTTP 429 before DB access
    const throttledRes = await contactPost(
      new Request('http://localhost/api/public/contact', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-forwarded-for': testIp,
        },
        body: JSON.stringify(validPayload),
      })
    );
    expect(throttledRes.status).toBe(429);
    const json = (await throttledRes.json()) as { success?: boolean; error?: string };
    expect(json.success).toBe(false);
    expect(json.error).toContain('Too many inquiries');
  });

  it('rejects malformed input on POST /api/public/contact with HTTP 400', async () => {
    const res = await contactPost(
      new Request('http://localhost/api/public/contact', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-forwarded-for': '203.0.113.242',
        },
        body: JSON.stringify({ name: 'A', contact: '1', message: 'short' }),
      })
    );
    expect(res.status).toBe(400);
  });

  it('fails closed (401) on unauthenticated portal and NID verification writes', async () => {
    const nidRes = await nidVerificationPost(
      new Request('http://localhost/api/public/user/nid-verification', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ nidNumber: '1234567890' }),
      })
    );
    expect(nidRes.status).toBe(401);

    const portalRes = await portalPost(
      new Request('http://localhost/api/public/portal', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'verify_otp', serviceRequestId: 'abc', otp: '1234' }),
      })
    );
    expect(portalRes.status).toBe(401);
  });

  it('locks privileged service_requests fields, payments insert ownership, and audit_logs in migrations', () => {
    const fnSql = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'migrations', '20261204000011_functions_and_triggers.sql'),
      'utf8'
    );
    const invokerFixSql = fs.readFileSync(
      path.join(
        REPO_ROOT,
        'supabase',
        'migrations',
        '20261204000015_fix_sr_protect_trigger_security_invoker.sql'
      ),
      'utf8'
    );
    const rlsSql = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'migrations', '20261204000012_indexes_and_rls_policies.sql'),
      'utf8'
    );

    expect(fnSql).toContain('fn_protect_service_request_privileged_fields');
    expect(invokerFixSql).toContain('SECURITY INVOKER');
    expect(invokerFixSql).toContain("IF current_user IN ('anon', 'authenticated') THEN");
    expect(invokerFixSql).toContain('OLD.escrow_status IS DISTINCT FROM NEW.escrow_status');
    expect(invokerFixSql).toContain('OLD.otp_verified_at IS DISTINCT FROM NEW.otp_verified_at');
    expect(rlsSql).toContain('CREATE POLICY "Payments Insert" ON public.payments');
    expect(rlsSql).toContain("AND status = 'Pending'");
    expect(rlsSql).toContain('CREATE POLICY "Audit Logs No Client Insert" ON public.audit_logs');
  });

  it('enforces tran_id, store_id, and payer correlation binding in verify-sslcommerz-ipn', () => {
    const ipnPath = path.join(
      REPO_ROOT,
      'supabase',
      'functions',
      'verify-sslcommerz-ipn',
      'index.ts'
    );
    const src = fs.readFileSync(ipnPath, 'utf8');

    expect(src).toContain('Store ID mismatch on gateway validation response');
    expect(src).toContain('TRAN_ID_MISMATCH');
    expect(src).toContain('PAYER_MISMATCH');
    expect(src).toContain('expectedPayment.tran_id');
  });
});
