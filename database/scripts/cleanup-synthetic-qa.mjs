#!/usr/bin/env node
/**
 * SKAVIA — Controlled Reversible Cleanup for Synthetic QA Records
 *
 * Deletes ONLY synthetic qa_syn_* users and their linked test workflows in
 * reverse FK order, and posts balanced MANUAL_REVERSAL entries for any
 * immutable double-entry synthetic journal entries.
 * Never touches Primary Super Admin, branches, roles, services, or real users.
 */
import crypto from 'node:crypto';
import { execSync } from 'node:child_process';

const SUPABASE_URL = process.env.SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL || 'https://mfsrvtvgjrwrwapkmlxg.supabase.co';
const PROJECT_REF = 'mfsrvtvgjrwrwapkmlxg';

function resolveServiceRoleKey() {
  if (process.env.SUPABASE_SERVICE_ROLE_KEY?.trim()) return process.env.SUPABASE_SERVICE_ROLE_KEY.trim();
  const raw = execSync(`npx supabase projects api-keys --remote=${PROJECT_REF} -o json`, { encoding: 'utf8' });
  const found = JSON.parse(raw).find((k) => k.id === 'service_role' || k.name === 'service_role');
  if (!found?.api_key) throw new Error('Could not resolve Supabase service_role key');
  return found.api_key;
}

async function rest(srk, method, path, body) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    method,
    headers: {
      apikey: srk,
      Authorization: `Bearer ${srk}`,
      'Content-Type': 'application/json',
      Prefer: 'return=representation',
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`REST ${method} ${path} failed (${res.status}): ${text}`);
  return text ? JSON.parse(text) : null;
}

async function main() {
  const srk = resolveServiceRoleKey();

  const synUsers = await rest(srk, 'GET', 'users?user_id=like.qa_syn_*&select=user_id');
  const userIds = synUsers.map((u) => u.user_id);
  if (userIds.length === 0) {
    console.log(JSON.stringify({ ok: true, message: 'No synthetic qa_syn_* records found.' }));
    return;
  }

  const inUsers = `in.(${userIds.map((id) => `"${id}"`).join(',')})`;

  // 1. Reverse any unreversed synthetic journal entries before deleting source payments
  const synEntries = await rest(srk, 'GET', 'journal_entries?idempotency_key=like.qa_syn_je_*&select=*');
  for (const je of synEntries) {
    const revKey = `rev_${je.idempotency_key}`;
    const existingRev = await rest(srk, 'GET', `journal_entries?idempotency_key=eq.${revKey}&select=journal_entry_id`);
    if (existingRev.length === 0) {
      const lines = await rest(srk, 'GET', `journal_lines?journal_entry_id=eq.${je.journal_entry_id}&select=*`);
      const revId = crypto.randomUUID();
      await rest(srk, 'POST', 'journal_entries', {
        journal_entry_id: revId,
        entry_number: `REV-${je.entry_number}`.slice(0, 40),
        source_type: 'MANUAL_REVERSAL',
        reverses_journal_entry_id: je.journal_entry_id,
        branch_id: je.branch_id,
        description: `Controlled QA cleanup reversal for ${je.entry_number}`,
        total_debit_bdt: je.total_debit_bdt,
        total_credit_bdt: je.total_credit_bdt,
        idempotency_key: revKey,
        metadata: { synthetic_qa_reversal: true },
      });
      await rest(srk, 'POST', 'journal_lines', lines.map((l, idx) => ({
        journal_line_id: crypto.randomUUID(),
        journal_entry_id: revId,
        line_no: idx + 1,
        account_code: l.account_code,
        debit_bdt: l.credit_bdt,
        credit_bdt: l.debit_bdt,
        branch_id: l.branch_id,
        memo: `Reversal: ${l.memo || ''}`,
      })));
    }
  }

  // 2. Delete in strict reverse FK order
  const synWorkers = await rest(srk, 'GET', `worker_profiles?user_id=${inUsers}&select=worker_profile_id`);
  const wpIds = synWorkers.map((w) => w.worker_profile_id);
  const inWps = wpIds.length ? `in.(${wpIds.map((id) => `"${id}"`).join(',')})` : null;

  const synPayments = await rest(srk, 'GET', `payments?client_id=${inUsers}&select=payment_id`);
  const payIds = synPayments.map((p) => p.payment_id);
  const inPays = payIds.length ? `in.(${payIds.map((id) => `"${id}"`).join(',')})` : null;

  if (inPays) {
    await rest(srk, 'DELETE', `credit_notes?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `refund_requests?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `financial_documents?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `payment_receipts?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `invoices?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `transactions?payment_id=${inPays}`);
  }
  await rest(srk, 'DELETE', `payout_requests?requested_by=${inUsers}`);
  if (inWps) {
    await rest(srk, 'DELETE', `worker_commission_ledger?worker_profile_id=${inWps}`);
    await rest(srk, 'DELETE', `worker_earnings?worker_profile_id=${inWps}`);
  }
  if (inPays) {
    await rest(srk, 'DELETE', `payment_worker_allocations?payment_id=${inPays}`);
    await rest(srk, 'DELETE', `payments?payment_id=${inPays}`);
  }

  await rest(srk, 'DELETE', `support_tickets?requester_id=${inUsers}`);
  await rest(srk, 'DELETE', `complaints?filed_by=${inUsers}`);
  await rest(srk, 'DELETE', `reviews?client_id=${inUsers}`);
  if (inWps) await rest(srk, 'DELETE', `reputations?worker_profile_id=${inWps}`);
  await rest(srk, 'DELETE', `user_notifications?user_id=${inUsers}`);
  await rest(srk, 'DELETE', `messages?sender_id=${inUsers}`);
  await rest(srk, 'DELETE', `conversations?participant_one=${inUsers}`);
  await rest(srk, 'DELETE', `projects?client_id=${inUsers}`);
  await rest(srk, 'DELETE', `service_requests?client_id=${inUsers}`);
  await rest(srk, 'DELETE', `requirements?submitted_by=${inUsers}`);
  await rest(srk, 'DELETE', `organization_profiles?owner_user_id=${inUsers}`);
  const deletedUsers = await rest(srk, 'DELETE', `users?user_id=${inUsers}`);

  console.log(JSON.stringify({ ok: true, removedSyntheticUsers: deletedUsers.length, reversedJournalEntries: synEntries.length }, null, 2));
}

main().catch((err) => { console.error(err); process.exit(1); });
