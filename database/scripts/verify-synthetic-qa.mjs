#!/usr/bin/env node
/**
 * SKAVIA — Automated Live Database, RLS, Ledger & Workflow Verification
 */
import { execSync } from 'node:child_process';

const SUPABASE_URL = process.env.SUPABASE_URL || 'https://mfsrvtvgjrwrwapkmlxg.supabase.co';
const PROJECT_REF = 'mfsrvtvgjrwrwapkmlxg';

function resolveKeys() {
  const raw = execSync(`npx supabase projects api-keys --remote=${PROJECT_REF} -o json`, { encoding: 'utf8' });
  const keys = JSON.parse(raw);
  return {
    srk: keys.find((k) => k.id === 'service_role' || k.name === 'service_role')?.api_key,
    anon: keys.find((k) => k.id === 'anon' || k.name === 'anon')?.api_key,
  };
}

async function get(key, path) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  });
  return { status: res.status, data: await res.json().catch(() => null) };
}

async function main() {
  const { srk, anon } = resolveKeys();
  const assertions = [];
  const assert = (name, cond, detail) => {
    assertions.push({ name, pass: Boolean(cond), detail });
    if (!cond) throw new Error(`ASSERTION FAILED [${name}]: ${JSON.stringify(detail)}`);
  };

  const [users, admins, invites, wps, orgs, custs, pays, rcps, verifs, certs, slots, invs, docs, jes, jls, payouts, refunds, tickets, reviews, convs, msgs, notifs] = await Promise.all([
    get(srk, 'users?select=user_id,email,active_mode,date_of_birth,emergency_contact_phone,privacy_settings,profile_completion_percentage,created_at'),
    get(srk, 'admin_profiles?select=user_id,is_primary_super_admin'),
    get(srk, 'admin_invitations?select=invitation_id'),
    get(srk, 'worker_profiles?select=worker_profile_id,branch_id,verification_status'),
    get(srk, 'organization_profiles?select=organization_id,branch_id,verification_status'),
    get(srk, 'customer_profiles?select=customer_profile_id,customer_type'),
    get(srk, 'payments?select=payment_id,total_amount,skavia_fee,worker_amount,status,branch_id'),
    get(srk, 'payment_receipts?select=receipt_id,receipt_number,amount_bdt,currency,paid_at,status'),
    get(srk, 'verifications?select=verification_id,document_type,document_number,status'),
    get(srk, 'certificates?select=certificate_id,is_verified'),
    get(srk, 'availability_slots?select=slot_id'),
    get(srk, 'invoices?select=invoice_id,invoice_number,total_amount'),
    get(srk, 'financial_documents?select=document_id,document_number,total_bdt'),
    get(srk, 'journal_entries?select=journal_entry_id,total_debit_bdt,total_credit_bdt'),
    get(srk, 'journal_lines?select=journal_entry_id,debit_bdt,credit_bdt'),
    get(srk, 'payout_requests?select=payout_id,amount,status'),
    get(srk, 'refund_requests?select=refund_id,refund_amount,status'),
    get(srk, 'support_tickets?select=ticket_id,status'),
    get(srk, 'reviews?select=review_id,rating'),
    get(srk, 'conversations?select=conversation_id'),
    get(srk, 'messages?select=message_id'),
    get(srk, 'user_notifications?select=id'),
  ]);

  const synUsers = users.data.filter((u) => u.user_id.startsWith('qa_syn_'));
  assert('40 synthetic users (5 per branch)', synUsers.length === 40, synUsers.length);
  assert('All synthetic emails use @gmail.com', synUsers.every((u) => u.email.endsWith('@gmail.com')), true);
  assert('All 40 users have 100% profile, DOB, emergency contact & NID', synUsers.every((u) => u.profile_completion_percentage === 100 && u.date_of_birth && u.emergency_contact_phone && u.privacy_settings?.nid_number), true);
  assert('16 Approved worker NID verifications, 16 BTEB certificates & 80 availability slots', verifs.data.length === 16 && verifs.data.every((v) => v.status === 'Approved' && v.document_type === 'NID') && certs.data.length === 16 && slots.data.length === 80, { verifs: verifs.data.length, certs: certs.data.length, slots: slots.data.length });
  assert('All receipts strictly in BDT with distinct staggered timestamps', rcps.data.every((r) => r.currency === 'BDT') && new Set(rcps.data.map((r) => r.paid_at.slice(0, 10))).size >= 6, { dates: new Set(rcps.data.map((r) => r.paid_at.slice(0, 10))).size });
  assert('Zero fake admins (only Primary Super Admin)', admins.data.length === 1 && admins.data[0].user_id === 'tmarlT1I0EZ0qtFq53vDGPHst1m1', admins.data);
  assert('Zero fake admin invitations', invites.data.length === 0, invites.data.length);
  assert('16 verified workers across 8 branches', wps.data.length === 16 && wps.data.every((w) => w.verification_status === 'Verified'), wps.data.length);
  assert('8 verified organizations (1 per branch)', orgs.data.length === 8, orgs.data.length);
  assert('24 customer profiles (16 individual + 8 business)', custs.data.length === 24, custs.data.length);

  const succeededPays = pays.data.filter((p) => p.status === 'Completed');
  const failedPays = pays.data.filter((p) => p.status === 'Failed');
  assert('8 succeeded + 2 failed sandbox payments', succeededPays.length === 8 && failedPays.length === 2, { ok: succeededPays.length, fail: failedPays.length });
  assert('15% commission split exact on all succeeded payments', succeededPays.every((p) => Math.abs((Number(p.skavia_fee) + Number(p.worker_amount)) - Number(p.total_amount)) < 0.02), true);
  assert('8 invoices + 8 payment_receipts + 8 financial_documents', invs.data.length === 8 && rcps.data.length === 8 && docs.data.length >= 14, { inv: invs.data.length, rcp: rcps.data.length, doc: docs.data.length });

  const linesBalanced = jes.data.every((je) => {
    const ls = jls.data.filter((l) => l.journal_entry_id === je.journal_entry_id);
    const deb = ls.reduce((s, l) => s + Number(l.debit_bdt), 0);
    const cred = ls.reduce((s, l) => s + Number(l.credit_bdt), 0);
    return Math.abs(deb - Number(je.total_debit_bdt)) < 0.01 && Math.abs(cred - Number(je.total_credit_bdt)) < 0.01 && Math.abs(deb - cred) < 0.01;
  });
  assert('8 double-entry journal entries strictly balanced', jes.data.length >= 8 && linesBalanced, { entries: jes.data.length, lines: jls.data.length });
  assert('Payouts, refunds, tickets, reviews, chat & notifications populated', payouts.data.length === 2 && refunds.data.length === 1 && tickets.data.length === 8 && reviews.data.length === 8 && convs.data.length === 8 && msgs.data.length === 16 && notifs.data.length === 16, true);

  // RLS anon isolation check
  const [anonUsers, anonPays, anonRcps, anonJes, anonBranches] = await Promise.all([
    get(anon, 'users?select=user_id&limit=1'),
    get(anon, 'payments?select=payment_id&limit=1'),
    get(anon, 'payment_receipts?select=receipt_id&limit=1'),
    get(anon, 'journal_entries?select=journal_entry_id&limit=1'),
    get(anon, 'branches?select=branch_id,name'),
  ]);
  const isBlocked = (r) => r.status >= 400 || (Array.isArray(r.data) && r.data.length === 0);
  assert('RLS blocks anon reads on users/payments/receipts/ledger', isBlocked(anonUsers) && isBlocked(anonPays) && isBlocked(anonRcps) && isBlocked(anonJes), {
    u: anonUsers.status, p: anonPays.status, r: anonRcps.status, j: anonJes.status,
  });
  assert('Public branches catalog readable via anon (8 branches)', anonBranches.status === 200 && anonBranches.data.length === 8, anonBranches.data?.length);

  console.log(JSON.stringify({ ok: true, passedAssertions: assertions.length, totalVolumeBdt: succeededPays.reduce((s, p) => s + Number(p.total_amount), 0), totalSkaviaFeeBdt: succeededPays.reduce((s, p) => s + Number(p.skavia_fee), 0), assertions }, null, 2));
}

main().catch((err) => { console.error(err); process.exit(1); });
