#!/usr/bin/env node
/**
 * SKAVIA — Strictly Read-Only Production Record Classification Script
 * Safe to run against production: performs SELECT-only queries, never writes or deletes,
 * masks personal email addresses (outputs domain counts only), and handles missing data safely.
 */
import { execSync } from 'node:child_process';
import { createRequire } from 'node:module';

const require = createRequire(new URL('../../admin-web/package.json', import.meta.url));
const { createClient } = require('@supabase/supabase-js');

const PROJECT_REF = process.env.SUPABASE_PROJECT_REF || 'mfsrvtvgjrwrwapkmlxg';
const SUPABASE_URL = process.env.SUPABASE_URL || `https://${PROJECT_REF}.supabase.co`;

function resolveServiceRoleKey() {
  if (process.env.SUPABASE_SERVICE_ROLE_KEY?.trim()) {
    return process.env.SUPABASE_SERVICE_ROLE_KEY.trim();
  }
  const raw = execSync(`supabase projects api-keys --remote=${PROJECT_REF} -o json`, {
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  const parsed = JSON.parse(raw);
  const keys = Array.isArray(parsed) ? parsed : parsed.keys || [];
  const sr = (keys.find((k) => k.id === 'service_role' || k.name === 'service_role') || {}).api_key;
  if (!sr) {
    throw new Error('Unable to resolve service_role API key from env or Supabase CLI.');
  }
  return sr;
}

async function safeSelect(db, table, columns) {
  const { data, error } = await db.from(table).select(columns);
  if (error) {
    return { error: error.message, rows: [] };
  }
  return { error: null, rows: data || [] };
}

async function main() {
  const serviceRoleKey = resolveServiceRoleKey();
  const db = createClient(SUPABASE_URL, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const [usersRes, adminsRes, srsRes, paysRes, bootstrapRes] = await Promise.all([
    safeSelect(db, 'users', 'user_id, email, created_at'),
    safeSelect(db, 'admin_profiles', 'user_id, created_at'),
    safeSelect(db, 'service_requests', 'service_request_id, status, created_at'),
    safeSelect(db, 'payments', 'payment_id, total_amount, status, created_at'),
    safeSelect(db, 'system_bootstrap_state', 'bootstrap_key, is_completed, completed_at'),
  ]);

  const emailDomains = {};
  for (const u of usersRes.rows) {
    const email = typeof u.email === 'string' ? u.email : '';
    const domain = email.includes('@') ? email.split('@')[1].toLowerCase() : 'no-email';
    emailDomains[domain] = (emailDomains[domain] || 0) + 1;
  }

  const serviceRequestStatuses = {};
  for (const sr of srsRes.rows) {
    const st = sr.status || 'unknown';
    serviceRequestStatuses[st] = (serviceRequestStatuses[st] || 0) + 1;
  }

  const paymentStatuses = {};
  for (const p of paysRes.rows) {
    const st = p.status || 'unknown';
    paymentStatuses[st] = (paymentStatuses[st] || 0) + 1;
  }

  const report = {
    projectRef: PROJECT_REF,
    checkedAt: new Date().toISOString(),
    bootstrap: bootstrapRes.rows[0] || null,
    users: {
      total: usersRes.rows.length,
      emailDomains,
      error: usersRes.error,
    },
    adminProfiles: {
      total: adminsRes.rows.length,
      
      error: adminsRes.error,
    },
    serviceRequests: {
      total: srsRes.rows.length,
      byStatus: serviceRequestStatuses,
      error: srsRes.error,
    },
    payments: {
      total: paysRes.rows.length,
      byStatus: paymentStatuses,
      error: paysRes.error,
    },
  };

  console.log(JSON.stringify(report, null, 2));

  if (usersRes.error || adminsRes.error || srsRes.error || paysRes.error) {
    process.exitCode = 1;
  }
}

main().catch((err) => {
  console.error('classify-production-state failed:', err.message || err);
  process.exit(1);
});
