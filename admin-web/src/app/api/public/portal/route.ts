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

    const { data: userRow, error: userError } = await db
      .from('users')
      .select('user_id, status, account_status')
      .eq('user_id', uid)
      .maybeSingle();
    if (userError) {
      console.error('[public/portal] account lookup failed:', userError.message);
      return NextResponse.json({ error: 'Could not load portal account.' }, { status: 500 });
    }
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
    const [rolesResult, workerCheck] = await Promise.all([
      db.from('user_roles').select('roles(role_name)').eq('user_id', uid),
      db
        .from('worker_profiles')
        .select('worker_profile_id, is_available, verification_status, completed_jobs')
        .eq('user_id', uid)
        .maybeSingle(),
    ]);
    if (rolesResult.error || workerCheck.error) {
      console.error('[public/portal] role/profile lookup failed:', rolesResult.error?.message || workerCheck.error?.message);
      return NextResponse.json({ error: 'Could not load portal permissions.' }, { status: 500 });
    }
    const roleRows = rolesResult.data;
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
        : Promise.resolve({ data: [] as Array<Record<string, unknown>>, error: null }),
      allowBusiness
        ? db
            .from('projects')
            .select('project_id, title, status, total_budget, deadline, branches(name), tasks(task_id, status)')
            .eq('client_id', uid)
            .order('created_at', { ascending: false })
            .limit(20)
        : Promise.resolve({ data: [] as Array<Record<string, unknown>>, error: null }),
      allowCustomer || allowBusiness
        ? db
            .from('payments')
            .select(
              'payment_id, total_amount, skavia_fee, status, paid_at, created_at, project_id, invoices(invoice_number), payment_receipts(receipt_id, receipt_number, status, paid_at, amount_bdt, payment_method, gateway_tx_id)'
            )
            .eq('client_id', uid)
            .order('created_at', { ascending: false })
            .limit(40)
        : Promise.resolve({ data: [] as Array<Record<string, unknown>>, error: null }),
    ]);
    if (bookingsRes.error || projectsRes.error || paymentsRes.error) {
      console.error(
        '[public/portal] customer/business query failed:',
        bookingsRes.error?.message || projectsRes.error?.message || paymentsRes.error?.message
      );
      return NextResponse.json({ error: 'Could not load portal records.' }, { status: 500 });
    }
    const workerRes = workerCheck;

    let workerDispatches: Array<Record<string, unknown>> = [];
    const workerWallet = {
      totalEarned: 0,
      inEscrow: 0,
      availablePayout: 0,
      commissionDueBalance: 0,
        refundRecoveryDueBalance: 0,
    };

    const wpId = workerRes.data?.worker_profile_id as string | undefined;
    if (allowWorker && wpId) {
        const [dispRes, earnRes, payoutRes, ledgerRes, refundLedgerRes] = await Promise.all([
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
          db
            .from('worker_refund_recovery_ledger')
            .select('entry_type, amount_bdt')
            .eq('worker_profile_id', wpId)
            .limit(500),
      ]);

        if (dispRes.error || earnRes.error || payoutRes.error || ledgerRes.error || refundLedgerRes.error) {
        console.error(
          '[public/portal] worker query failed:',
          dispRes.error?.message || earnRes.error?.message || payoutRes.error?.message || ledgerRes.error?.message
        );
        return NextResponse.json({ error: 'Could not load worker records.' }, { status: 500 });
      }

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
        let recoveryDueTotal = 0;
        let recoveryOffsetTotal = 0;
        for (const entry of refundLedgerRes.data ?? []) {
          const amt = Number(entry.amount_bdt ?? 0);
          if (entry.entry_type === 'RECOVERY_DUE') recoveryDueTotal += amt;
          if (entry.entry_type === 'EARNINGS_OFFSET_APPLIED') recoveryOffsetTotal += amt;
        }
        workerWallet.refundRecoveryDueBalance = Math.max(0, recoveryDueTotal - recoveryOffsetTotal);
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

    const { data: workerProfile } = await db
      .from('worker_profiles')
      .select('worker_profile_id')
      .eq('user_id', uid)
      .maybeSingle();
    const allowWorker =
      (!requestedScope || requestedScope === 'worker') &&
      (roleNames.includes('Worker') || Boolean(workerProfile?.worker_profile_id));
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
      const validUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(serviceRequestId);
      if (!validUuid || !/^\d{4}$/.test(otp)) {
        return NextResponse.json(
          { error: 'Valid booking ID and 4-digit OTP are required.' },
          { status: 400 }
        );
      }

      const { data: result, error } = await db.rpc('verify_job_otp_for_worker', {
        p_worker_user_id: uid,
        p_service_request_id: serviceRequestId,
        p_otp: otp,
      });
      if (error) {
        console.error('[public/portal] atomic job OTP RPC failed:', error.message);
        if (error.message.includes('Accepted or In Progress')) {
          return NextResponse.json(
            { error: 'Only an accepted or in-progress booking can be completed.' },
            { status: 409 }
          );
        }
        if (error.message.includes('verified job OTP')) {
          return NextResponse.json(
            { error: 'A verified job OTP is required to complete this booking.' },
            { status: 400 }
          );
        }
        return NextResponse.json(
          { error: 'Could not complete this booking. Please retry or contact support.' },
          { status: 500 }
        );
      }

      const completion = result as {
        success?: boolean;
        error?: string;
        already_verified?: boolean;
        verified_at?: string | null;
        escrow_released?: boolean;
        released_amount?: number;
        cash_commission_due?: number;
      } | null;
      if (!completion?.success) {
        const message = completion?.error || 'Booking completion was rejected.';
        const status = message.startsWith('Too many incorrect OTP attempts')
          ? 429
          : message.startsWith('Booking in status')
            ? 409
            : message.startsWith('Only the assigned specialist')
              ? 403
              : message === 'Booking not found.'
                ? 404
                : 400;
        return NextResponse.json({ error: message }, { status });
      }

      return NextResponse.json({
        success: true,
        alreadyVerified: completion.already_verified === true,
        verifiedAt: completion.verified_at ?? new Date().toISOString(),
        escrowReleased: completion.escrow_released === true,
        releasedAmount: completion.released_amount ?? 0,
        cashCommissionDue: completion.cash_commission_due ?? 0,
      });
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
