import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { execSync } from 'node:child_process';
import { createRequire } from 'node:module';
const require = createRequire(new URL('../../admin-web/package.json', import.meta.url));
const { createClient } = require('@supabase/supabase-js');

const outDir = process.argv[2] || path.join(os.homedir(), 'skavia-backups', 'snapshot-' + new Date().toISOString().replace(/[:.]/g, '-'));
fs.mkdirSync(outDir, { recursive: true });

const raw = execSync('npx supabase projects api-keys --remote=mfsrvtvgjrwrwapkmlxg -o json', { encoding: 'utf8' });
const parsed = JSON.parse(raw);
const keys = Array.isArray(parsed) ? parsed : (parsed.keys || []);
const sr = (keys.find((k) => k.id === 'service_role' || k.name === 'service_role') || {}).api_key;
if (!sr) throw new Error('service_role key missing from supabase CLI');

const db = createClient('https://mfsrvtvgjrwrwapkmlxg.supabase.co', sr, { auth: { persistSession: false, autoRefreshToken: false } });
const tables = [
  'roles', 'permissions', 'role_permissions', 'branches', 'categories', 'services', 'skills',
  'commission_rules', 'tax_configurations', 'chart_of_accounts', 'document_sequences', 'system_settings',
  'system_bootstrap_state', 'admin_workspaces', 'admin_workspace_assignments', 'users', 'admin_profiles',
  'admin_invitations', 'user_roles', 'customer_profiles', 'worker_profiles', 'user_sessions', 'audit_logs',
  'app_releases', 'app_release_events', 'email_delivery_logs', 'user_notifications', 'fcm_tokens',
  'admin_login_events', 'legal_policy_documents', 'payments', 'invoices', 'payment_receipts',
  'financial_documents', 'financial_document_line_items', 'journal_entries', 'journal_lines',
  'transactions', 'credit_notes', 'payout_requests', 'refund_requests', 'expenses', 'worker_earnings',
  'maker_checker_approvals', 'reconciliation_runs', 'reconciliation_items', 'service_requests', 'projects'
];

const manifest = { projectRef: 'mfsrvtvgjrwrwapkmlxg', createdAt: new Date().toISOString(), tables: {} };
for (const t of tables) {
  const { data, error } = await db.from(t).select('*').limit(10000);
  if (error) { manifest.tables[t] = { error: error.message, rows: 0 }; continue; }
  const json = JSON.stringify(data ?? [], null, 2);
  fs.writeFileSync(path.join(outDir, `${t}.json`), json, 'utf8');
  manifest.tables[t] = { rows: (data ?? []).length, sha256: crypto.createHash('sha256').update(json).digest('hex'), file: `${t}.json` };
}
fs.writeFileSync(path.join(outDir, 'manifest.json'), JSON.stringify(manifest, null, 2), 'utf8');
console.log(`Snapshot written to ${outDir}`);

