import crypto from 'node:crypto';
import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig, ServerConfigError } from '@/server/config/env';

function extractBearer(req: Request): string {
  const raw = req.headers.get('authorization') || '';
  return raw.toLowerCase().startsWith('bearer ') ? raw.slice(7).trim() : '';
}

function getServiceDb() {
  const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
  return createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function GET(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const uid = verified.uid;
    const db = getServiceDb();

    const { data: userRow } = await db
      .from('users')
      .select('user_id, status, account_status')
      .eq('user_id', uid)
      .maybeSingle();
    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return NextResponse.json(
        { error: 'Account is inactive, suspended, or not provisioned.' },
        { status: 403 }
      );
    }

    const url = new URL(req.url);
    const requestedScope = (url.searchParams.get('scope') || '').toLowerCase();
    const [{ data: roleRows }, workerCheck] = await Promise.all([
      db.from('user_roles').select('roles(role_name)').eq('user_id', uid),
      db
        .from('worker_profiles')
        .select('worker_profile_id, is_available, verification_status, completed_jobs')
        .eq('user_id', uid)
        .maybeSingle(),
    ]);
    const roleNames = (roleRows ?? [])
      .map((r) => {
        const rr = r.roles as { role_name?: string } | { role_name?: string }[] | null;
        return Array.isArray(rr) ? rr[0]?.role_name : rr?.role_name;
      })
      .filter((x): x is string => Boolean(x));

    const hasCustomerAccess =
      roleNames.includes('Customer') ||
      roleNames.includes('Business Client') ||
      roleNames.includes('Super Admin');
    const hasBusinessAccess =
      roleNames.includes('Business Client') || roleNames.includes('Super Admin');
    const hasWorkerAccess =
      roleNames.includes('Worker') ||
      roleNames.includes('Super Admin') ||
      Boolean(workerCheck.data?.worker_profile_id);

    if (requestedScope === 'customer' && !hasCustomerAccess) {
      return NextResponse.json(
        { error: 'Portal restricted to verified SKAVIA Customer accounts.' },
        { status: 403 }
      );
    }
    if (requestedScope === 'business' && !hasBusinessAccess) {
      return NextResponse.json(
        { error: 'Portal restricted to verified SKAVIA Business accounts.' },
        { status: 403 }
      );
    }
    if (requestedScope === 'worker' && !hasWorkerAccess) {
      return NextResponse.json(
        { error: 'Portal restricted to verified SKAVIA Specialist (Worker) accounts.' },
        { status: 403 }
      );
    }

    const allowCustomer = !requestedScope || requestedScope === 'customer';
    const allowBusiness = !requestedScope || requestedScope === 'business';
    const allowWorker = (!requestedScope || requestedScope === 'worker') && hasWorkerAccess;

    const [bookingsRes, projectsRes, paymentsRes] = await Promise.all([
      allowCustomer
        ? db
            .from('service_requests')
            .select(
              'service_request_id, status, scheduled_at, agreed_price, service_notes, created_at, worker_profiles(users(full_name)), service_request_otps(otp_code, verified_at)'
            )
            .eq('client_id', uid)
            .order('created_at', { ascending: false })
            .limit(40)
        : Promise.resolve({ data: [] as Array<Record<string, unknown>> }),
      allowBusiness
        ? db
            .from('projects')
            .select('project_id, title, status, total_budget, deadline, branches(name), tasks(task_id, status)')
            .eq('client_id', uid)
            .order('created_at', { ascending: false })
            .limit(20)
        : Promise.resolve({ data: [] as Array<Record<string, unknown>> }),
      allowCustomer || allowBusiness
        ? db
            .from('payments')
            .select(
              'payment_id, total_amount, skavia_fee, status, paid_at, created_at, project_id, invoices(invoice_number), payment_receipts(receipt_id, receipt_number, status, paid_at, amount_bdt, payment_method, gateway_tx_id)'
            )
            .eq('client_id', uid)
            .order('created_at', { ascending: false })
            .limit(40)
        : Promise.resolve({ data: [] as Array<Record<string, unknown>> }),
    ]);
    const workerRes = workerCheck;

    let workerDispatches: Array<Record<string, unknown>> = [];
    const workerWallet = {
      totalEarned: 0,
      inEscrow: 0,
      availablePayout: 0,
      commissionDueBalance: 0,
    };

    const wpId = workerRes.data?.worker_profile_id as string | undefined;
    if (allowWorker && wpId) {
      const [dispRes, earnRes, payoutRes, ledgerRes] = await Promise.all([
        db
          .from('service_requests')
          .select('service_request_id, status, scheduled_at, agreed_price, service_notes, users!service_requests_client_id_fkey(full_name, location)')
          .eq('worker_profile_id', wpId)
          .in('status', ['Requested', 'Accepted', 'In Progress', 'Completed'])
          .order('created_at', { ascending: false })
          .limit(30),
        db
          .from('worker_earnings')
          .select('amount, status')
          .eq('worker_profile_id', wpId)
          .limit(500),
        db
          .from('payout_requests')
          .select('amount, status')
          .eq('worker_profile_id', wpId)
          .in('status', ['Requested', 'PendingApproval', 'Approved'])
          .limit(200),
        db
          .from('worker_commission_ledger')
          .select('entry_type, amount_bdt')
          .eq('worker_profile_id', wpId)
          .limit(500),
      ]);

      workerDispatches = (dispRes.data ?? []) as Array<Record<string, unknown>>;
      let availGross = 0;
      for (const e of earnRes.data ?? []) {
        const amt = Number(e.amount ?? 0);
        if (e.status === 'Pending') workerWallet.inEscrow += amt;
        if (e.status === 'Available') {
          availGross += amt;
          workerWallet.totalEarned += amt;
        }
        if (e.status === 'Withdrawn') workerWallet.totalEarned += amt;
      }
      let dueTotal = 0;
      let offsetTotal = 0;
      for (const l of ledgerRes.data ?? []) {
        const amt = Number(l.amount_bdt ?? 0);
        if (l.entry_type === 'CASH_COMMISSION_DUE') dueTotal += amt;
        if (l.entry_type === 'EARNINGS_OFFSET_APPLIED') offsetTotal += amt;
      }
      workerWallet.commissionDueBalance = Math.max(0, dueTotal - offsetTotal);
      const reserved = (payoutRes.data ?? []).reduce((s, r) => s + Number(r.amount ?? 0), 0);
      workerWallet.availablePayout = Math.max(
        0,
        availGross - reserved - workerWallet.commissionDueBalance
      );
    }

    return NextResponse.json({
      uid,
      roles: roleNames,
      customerBookings: allowCustomer ? (bookingsRes.data ?? []) : [],
      projects: allowBusiness ? (projectsRes.data ?? []) : [],
      payments: allowCustomer || allowBusiness ? (paymentsRes.data ?? []) : [],
      workerProfile: allowWorker ? (workerRes.data ?? null) : null,
      workerDispatches: allowWorker ? workerDispatches : [],
      workerWallet,
    });
  } catch {
    return NextResponse.json(
      { error: 'Unauthorized: invalid or expired session.' },
      { status: 401 }
    );
  }
}

export async function POST(req: Request) {
  const token = extractBearer(req);
  if (!token) {
    return NextResponse.json({ error: 'Authentication required' }, { status: 401 });
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const uid = verified.uid;
    const db = getServiceDb();

    const { data: userRow } = await db
      .from('users')
      .select('user_id, status, account_status')
      .eq('user_id', uid)
      .maybeSingle();
    if (
      !userRow ||
      userRow.status !== 'Active' ||
      (userRow.account_status && userRow.account_status !== 'active')
    ) {
      return NextResponse.json(
        { error: 'Account is inactive, suspended, or not provisioned.' },
        { status: 403 }
      );
    }

    const url = new URL(req.url);
    const requestedScope = (url.searchParams.get('scope') || '').toLowerCase();
    const { data: roleRows } = await db
      .from('user_roles')
      .select('roles(role_name)')
      .eq('user_id', uid);
    const roleNames = (roleRows ?? [])
      .map((r) => {
        const rr = r.roles as { role_name?: string } | { role_name?: string }[] | null;
        return Array.isArray(rr) ? rr[0]?.role_name : rr?.role_name;
      })
      .filter((x): x is string => Boolean(x));

    const allowWorker =
      (!requestedScope || requestedScope === 'worker') &&
      (roleNames.includes('Worker') || roleNames.includes('Super Admin') || !requestedScope);
    if (!allowWorker) {
      return NextResponse.json(
        { error: 'Forbidden: specialist role required for worker console actions.' },
        { status: 403 }
      );
    }
    const body = (await req.json()) as {
      action?: string;
      isAvailable?: boolean;
      serviceRequestId?: string;
      otp?: string;
    };

    if (body.action === 'toggle_availability') {
      const { data: updatedWp, error } = await db
        .from('worker_profiles')
        .update({ is_available: Boolean(body.isAvailable), updated_at: new Date().toISOString() })
        .eq('user_id', uid)
        .select('worker_profile_id, is_available')
        .maybeSingle();
      if (error) {
        return NextResponse.json({ error: error.message }, { status: 400 });
      }
      if (!updatedWp) {
        return NextResponse.json(
          { error: 'Worker profile not found for this account.' },
          { status: 404 }
        );
      }
      return NextResponse.json({ success: true, isAvailable: Boolean(updatedWp.is_available) });
    }

    if (body.action === 'verify_otp') {
      const serviceRequestId = String(body.serviceRequestId ?? '').trim();
      const otp = String(body.otp ?? '').trim();
      if (!serviceRequestId || !/^\d{4}$/.test(otp)) {
        return NextResponse.json(
          { error: 'Valid booking ID and 4-digit OTP are required.' },
          { status: 400 }
        );
      }

      const { data: wp } = await db
        .from('worker_profiles')
        .select('worker_profile_id, completed_jobs')
        .eq('user_id', uid)
        .maybeSingle();

      if (!wp?.worker_profile_id) {
        return NextResponse.json({ error: 'Worker profile not found.' }, { status: 403 });
      }

      const { data: sr } = await db
        .from('service_requests')
        .select('service_request_id, worker_profile_id, client_id, branch_id, status, payment_status, agreed_price')
        .eq('service_request_id', serviceRequestId)
        .maybeSingle();

      if (!sr || sr.worker_profile_id !== wp.worker_profile_id) {
        return NextResponse.json({ error: 'Assigned booking not found.' }, { status: 403 });
      }

      const { data: otpRec } = await db
        .from('service_request_otps')
        .select('otp_hash, failed_attempts, locked_until, verified_at')
        .eq('service_request_id', serviceRequestId)
        .maybeSingle();

      if (!otpRec) {
        return NextResponse.json({ error: 'OTP not initialized.' }, { status: 404 });
      }
      if (otpRec.verified_at || sr.status === 'Completed') {
        return NextResponse.json({
          success: true,
          alreadyVerified: true,
          verifiedAt: otpRec.verified_at ?? new Date().toISOString(),
        });
      }
      if (sr.status !== 'Accepted' && sr.status !== 'In Progress') {
        return NextResponse.json(
          { error: `Booking status "${sr.status}" cannot be completed with a Job OTP.` },
          { status: 409 }
        );
      }
      if (otpRec.locked_until && new Date(otpRec.locked_until) > new Date()) {
        return NextResponse.json({ error: 'OTP locked due to repeated invalid attempts.' }, { status: 429 });
      }

      const candidateHash = crypto
        .createHash('sha256')
        .update(`${otp}:${serviceRequestId}`)
        .digest('hex');
      if (candidateHash !== otpRec.otp_hash) {
        const attempts = Number(otpRec.failed_attempts ?? 0) + 1;
        await db
          .from('service_request_otps')
          .update({
            failed_attempts: attempts,
            locked_until:
              attempts >= 5 ? new Date(Date.now() + 15 * 60 * 1000).toISOString() : null,
          })
          .eq('service_request_id', serviceRequestId);
        return NextResponse.json(
          { error: `Invalid OTP (${Math.min(attempts, 5)}/5 attempts).` },
          { status: 400 }
        );
      }

      const now = new Date().toISOString();
      const { error: otpUpdateErr } = await db
        .from('service_request_otps')
        .update({ verified_at: now, failed_attempts: 0, locked_until: null })
        .eq('service_request_id', serviceRequestId)
        .is('verified_at', null);

      if (otpUpdateErr) {
        return NextResponse.json({ error: otpUpdateErr.message }, { status: 500 });
      }

      const { error: srUpdateErr } = await db
        .from('service_requests')
        .update({
          status: 'Completed',
          completed_at: now,
          otp_verified_at: now,
          escrow_status: sr.payment_status === 'EscrowHeld' ? 'Released' : undefined,
          payment_status:
            sr.payment_status === 'EscrowHeld'
              ? 'Released'
              : sr.payment_status === 'CashPending'
                ? 'Paid'
                : undefined,
          updated_at: now,
        })
        .eq('service_request_id', serviceRequestId);

      if (srUpdateErr) {
        return NextResponse.json({ error: srUpdateErr.message }, { status: 500 });
      }

      await db
        .from('worker_profiles')
        .update({
          completed_jobs: Number(wp.completed_jobs ?? 0) + 1,
          updated_at: now,
        })
        .eq('worker_profile_id', wp.worker_profile_id);

      const { data: paidRows } = await db
        .from('payments')
        .select('payment_id')
        .eq('service_request_id', serviceRequestId)
        .eq('status', 'Completed');
      const paidIds = (paidRows ?? []).map((p) => p.payment_id);
      if (paidIds.length > 0) {
        await db
          .from('worker_earnings')
          .update({ status: 'Available' })
          .in('payment_id', paidIds)
          .eq('status', 'Pending');
      }

      if (sr.payment_status === 'CashPending' && Number(sr.agreed_price ?? 0) > 0) {
        let feePercent = 0.15;
        const { data: activeRules } = await db
          .from('commission_rules')
          .select('branch_id, fee_percent, effective_from')
          .eq('is_active', true)
          .order('effective_from', { ascending: false })
          .limit(20);
        if (Array.isArray(activeRules) && activeRules.length > 0) {
          const matchedRule =
            (sr.branch_id ? activeRules.find((r) => r.branch_id === sr.branch_id) : undefined) ??
            activeRules.find((r) => r.branch_id === null);
          if (matchedRule && Number.isFinite(Number(matchedRule.fee_percent))) {
            feePercent = Number(matchedRule.fee_percent);
          }
        }
        const cashCommission = Number((Number(sr.agreed_price) * feePercent).toFixed(2));
        if (cashCommission > 0) {
          const { data: existingLedger } = await db
            .from('worker_commission_ledger')
            .select('ledger_id')
            .eq('service_request_id', serviceRequestId)
            .eq('entry_type', 'CASH_COMMISSION_DUE')
            .maybeSingle();

          if (!existingLedger) {
            const { error: ledgerErr } = await db.from('worker_commission_ledger').insert({
              worker_profile_id: wp.worker_profile_id,
              service_request_id: serviceRequestId,
              entry_type: 'CASH_COMMISSION_DUE',
              amount_bdt: cashCommission,
              commission_percent_snapshot: feePercent,
              notes: `${Math.round(feePercent * 100)}% SKAVIA commission on completed Cash job (৳${Number(sr.agreed_price).toFixed(2)})`,
              created_by: uid,
              created_at: now,
            });
            if (ledgerErr && !ledgerErr.message.toLowerCase().includes('duplicate')) {
              return NextResponse.json({ error: ledgerErr.message }, { status: 500 });
            }
          }
        }
      }

      return NextResponse.json({ success: true, verifiedAt: now });
    }

    return NextResponse.json({ error: 'Unsupported action' }, { status: 400 });
  } catch (err) {
    if (err instanceof ServerConfigError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    const msg = err instanceof Error ? err.message : 'Request failed';
    const isAuthErr =
      msg.toLowerCase().includes('token') ||
      msg.toLowerCase().includes('jwt') ||
      msg.toLowerCase().includes('unauthorized');
    return NextResponse.json({ error: msg }, { status: isAuthErr ? 401 : 400 });
  }
}
