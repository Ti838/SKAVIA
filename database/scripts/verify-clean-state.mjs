import { execSync } from 'node:child_process';
import { createRequire } from 'node:module';
const require = createRequire(new URL('../../admin-web/package.json', import.meta.url));
const { createClient } = require('@supabase/supabase-js');

function resolveServiceRole() {
  if (process.env.SUPABASE_SERVICE_ROLE_KEY && process.env.SUPABASE_URL) {
    return { url: process.env.SUPABASE_URL, key: process.env.SUPABASE_SERVICE_ROLE_KEY };
  }
  const raw = execSync('npx supabase projects api-keys --remote=mfsrvtvgjrwrwapkmlxg -o json', { encoding: 'utf8' });
  const parsed = JSON.parse(raw);
  const keys = Array.isArray(parsed) ? parsed : (parsed.keys || []);
  const sr = (keys.find((k) => k.id === 'service_role' || k.name === 'service_role') || {}).api_key;
  if (!sr) throw new Error('Unable to resolve Supabase service_role key from env or CLI');
  return { url: 'https://mfsrvtvgjrwrwapkmlxg.supabase.co', key: sr };
}

async function main() {
  const { url, key } = resolveServiceRole();
  const db = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

  const structuralTables = ['roles', 'permissions', 'role_permissions', 'branches', 'categories', 'services', 'skills', 'commission_rules', 'tax_configurations', 'chart_of_accounts', 'document_sequences', 'system_bootstrap_state', 'app_releases'];
  const operationalTables = ['users', 'customer_profiles', 'worker_profiles', 'organization_profiles', 'admin_profiles', 'admin_invitations', 'service_requests', 'projects', 'payments', 'invoices', 'payment_receipts', 'financial_documents', 'journal_entries', 'payout_requests', 'refund_requests', 'expenses', 'disputes', 'support_tickets', 'user_notifications', 'email_delivery_logs', 'audit_logs', 'app_release_events'];

  const counts = {};
  for (const table of [...structuralTables, ...operationalTables]) {
    const { count, error } = await db.from(table).select('*', { count: 'exact', head: true });
    counts[table] = error ? { error: error.message } : (count ?? 0);
  }

  const { data: bootstrap } = await db.from('system_bootstrap_state').select('bootstrap_key, is_completed, bootstrapped_user_id, completed_at').eq('bootstrap_key', 'primary_super_admin').maybeSingle();
  console.log(JSON.stringify({ projectUrl: url, checkedAt: new Date().toISOString(), bootstrap, counts }, null, 2));
}

main().catch((err) => { console.error(err); process.exit(1); });

