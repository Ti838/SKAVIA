import crypto from 'node:crypto';
import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig } from '@/server/config/env';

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

    const [bookingsRes, projectsRes, paymentsRes, workerRes] = await Promise.all([
      db
        .from('service_requests')
        .select('service_request_id, status, scheduled_at, agreed_price, service_notes, created_at, worker_profiles(users(full_name)), service_request_otps(otp_code, verified_at)')
        .eq('client_id', uid)
        .order('created_at', { ascending: false })
        .limit(40),
      db
        .from('projects')
        .select('project_id, title, status, total_budget, deadline, branches(name), tasks(task_id, status)')
        .eq('client_id', uid)
        .order('created_at', { ascending: false })
        .limit(20),
      db
        .from('payments')
        .select('payment_id, total_amount, skavia_fee, status, paid_at, created_at, project_id, invoices(invoice_number)')
        .eq('client_id', uid)
        .order('created_at', { ascending: false })
        .limit(30),
      db
        .from('worker_profiles')
        .select('worker_profile_id, is_available, verification_status, completed_jobs')
        .eq('user_id', uid)
        .maybeSingle(),
    ]);

    let workerDispatches: Array<Record<string, unknown>> = [];
    const workerWallet = {
      totalEarned: 0,
      inEscrow: 0,
      availablePayout: 0,
      commissionDueBalance: 0,
    };

    const wpId = workerRes.data?.worker_profile_id as string | undefined;
    if (wpId) {
      const [dispRes, earnRes, payoutRes, ledgerRes] = await Promise.all([
        db
          .from('service_requests')
          .select('service_request_id, status, scheduled_at, agreed_price, service_notes, users!service_requests_client_id_fkey(full_name)')
          .eq('worker_profile_id', wpId)
          .in('status', ['Requested', 'Accepted', 'In Progress', 'Completed'])
          .order('created_at', { ascending: false })
          .limit(30),
        db
          .from('worker_earnings')
          .select('amount, status')
          .eq('worker_profile_id', wpId),
        db
          .from('payout_requests')
          .select('amount, status')
          .eq('worker_profile_id', wpId)
          .in('status', ['Requested', 'PendingApproval', 'Approved']),
        db
          .from('worker_commission_ledger')
          .select('entry_type, amount_bdt')
          .eq('worker_profile_id', wpId),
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
      customerBookings: bookingsRes.data ?? [],
      projects: projectsRes.data ?? [],
      payments: paymentsRes.data ?? [],
      workerProfile: workerRes.data ?? null,
      workerDispatches,
      workerWallet,
    });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Unauthorized' },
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
    const body = (await req.json()) as {
      action?: string;
      isAvailable?: boolean;
      serviceRequestId?: string;
      otp?: string;
    };

    if (body.action === 'toggle_availability') {
      const { error } = await db
        .from('worker_profiles')
        .update({ is_available: Boolean(body.isAvailable) })
        .eq('user_id', uid);
      if (error) {
        return NextResponse.json({ error: error.message }, { status: 400 });
      }
      return NextResponse.json({ success: true, isAvailable: Boolean(body.isAvailable) });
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
        .select('worker_profile_id')
        .eq('user_id', uid)
        .maybeSingle();

      if (!wp?.worker_profile_id) {
        return NextResponse.json({ error: 'Worker profile not found.' }, { status: 403 });
      }

      const { data: sr } = await db
        .from('service_requests')
        .select('service_request_id, worker_profile_id, client_id, payment_status, agreed_price')
        .eq('service_request_id', serviceRequestId)
        .single();

      if (!sr || sr.worker_profile_id !== wp.worker_profile_id) {
        return NextResponse.json({ error: 'Assigned booking not found.' }, { status: 403 });
      }

      const { data: otpRec } = await db
        .from('service_request_otps')
        .select('otp_hash, failed_attempts, locked_until, verified_at')
        .eq('service_request_id', serviceRequestId)
        .single();

      if (!otpRec) {
        return NextResponse.json({ error: 'OTP not initialized.' }, { status: 404 });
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
      await db
        .from('service_request_otps')
        .update({ verified_at: now, failed_attempts: 0, locked_until: null })
        .eq('service_request_id', serviceRequestId);

      await db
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
        const cashCommission = Number((Number(sr.agreed_price) * 0.15).toFixed(2));
        if (cashCommission > 0) {
          await db.from('worker_commission_ledger').upsert(
            {
              worker_profile_id: wp.worker_profile_id,
              service_request_id: serviceRequestId,
              entry_type: 'CASH_COMMISSION_DUE',
              amount_bdt: cashCommission,
              commission_percent_snapshot: 0.15,
              notes: `15% SKAVIA commission on completed Cash job (৳${Number(sr.agreed_price).toFixed(2)})`,
              created_by: uid,
              created_at: now,
            },
            { onConflict: 'service_request_id', ignoreDuplicates: true }
          );
        }
      }

      return NextResponse.json({ success: true, verifiedAt: now });
    }

    return NextResponse.json({ error: 'Unsupported action' }, { status: 400 });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Request failed' },
      { status: 401 }
    );
  }
}
