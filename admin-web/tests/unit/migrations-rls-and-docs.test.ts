import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');
const MIGRATIONS_DIR = path.join(REPO_ROOT, 'supabase', 'migrations');

describe('SKAVIA Phase 10 Stage 2 - Migrations, Seed, RLS & Backend Docs Verification', () => {
  it('keeps the original 01..25 core migration chain and appends timestamped additive migrations', () => {
    const files = fs
      .readdirSync(MIGRATIONS_DIR)
      .filter((name) => name.endsWith('.sql'))
      .sort();

    expect(files.length).toBeGreaterThanOrEqual(25);
    for (let i = 1; i <= 25; i += 1) {
      const expectedSeq = `${String(i).padStart(6, '0')}_`;
      expect(files[i - 1]?.slice(8).startsWith(expectedSeq)).toBe(true);
    }
    expect(files).toContain('20261212000001_admin_invitation_hierarchy.sql');
    expect(files).toContain('20261212000002_staff_categories_and_permissions.sql');

    const mig18 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000018_chat_scoping_and_review_integrity.sql'),
      'utf8'
    );
    expect(mig18).toContain('fn_protect_conversation_immutable_fields');
    expect(mig18).toContain('p.status = \'Completed\'');

    const mig19 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000019_security_hotfixes_receipts_and_ticketing.sql'),
      'utf8'
    );
    expect(mig19).toContain('CREATE OR REPLACE FUNCTION public.is_skavia_admin()');
    expect(mig19).toContain('CREATE TABLE IF NOT EXISTS public.payment_receipts');
    expect(mig19).toContain('CREATE TABLE IF NOT EXISTS public.support_tickets');

    const mig20 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000020_internal_departments_staff_recruitment_hr.sql'),
      'utf8'
    );
    expect(mig20).toContain('CREATE TABLE IF NOT EXISTS public.departments');
    expect(mig20).toContain('CREATE TABLE IF NOT EXISTS public.staff_profiles');
    expect(mig20).toContain('CREATE TABLE IF NOT EXISTS public.staff_invitations');

    const mig21 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000021_comprehensive_security_and_settlement_fixes.sql'),
      'utf8'
    );
    expect(mig21).toContain("'PROJECT_MILESTONE_REQUIRED'");
    expect(mig21).toContain("'MILESTONE_NOT_PAYABLE'");
    expect(mig21).toContain('FROM public.project_milestones');
    expect(mig21).toContain('FOR UPDATE;');
    expect(mig21).toContain('idx_payments_one_pending_service_request');
    expect(mig21).toContain('idx_payments_one_pending_project_milestone');
    expect(mig21).toContain('Resolve duplicate pending payment rows before applying checkout uniqueness indexes.');
    expect(mig21).toContain('CREATE OR REPLACE FUNCTION public.verify_job_otp_for_worker(');
    expect(mig21).toContain('TO service_role;');
    expect(mig21).toContain('CREATE TRIGGER trg_require_verified_job_otp_for_completion');
    expect(mig21).toContain("OLD.status NOT IN ('Accepted', 'In Progress')");
    expect(mig21).toContain('CREATE OR REPLACE FUNCTION public.complete_user_onboarding_for_app(');
    expect(mig21).toContain("v_customer_type := CASE WHEN v_mode = 'organization'");

    const mig22 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000022_internal_workspace_assignments.sql'),
      'utf8'
    );
    expect(mig22.indexOf('CREATE TABLE IF NOT EXISTS public.admin_workspace_assignments')).toBeLessThan(
      mig22.indexOf('INSERT INTO public.admin_workspace_assignments')
    );

    const mig23 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000023_review_submission_integrity.sql'),
      'utf8'
    );
    expect(mig23).toContain('idx_reviews_one_per_service_request');
    expect(mig23).toContain('idx_reviews_one_per_project');
    expect(mig23).toContain('REVOKE INSERT ON public.reviews FROM anon, authenticated');
    expect(mig23).toContain('FOR UPDATE OF tm');
    expect(mig23).toContain("v_service_request.status IS DISTINCT FROM 'Completed'");

    const mig24 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000024_proportional_refund_recovery.sql'),
      'utf8'
    );
    expect(mig24).toContain('CREATE TABLE IF NOT EXISTS public.refund_financial_allocations');
    expect(mig24).toContain('CREATE TABLE IF NOT EXISTS public.worker_refund_recovery_ledger');
    expect(mig24).toContain('CREATE OR REPLACE FUNCTION public.prepare_approved_refund');
    expect(mig24).toContain('CREATE OR REPLACE FUNCTION public.settle_approved_refund');
    expect(mig24).toContain('CREATE TRIGGER trg_apply_worker_refund_recovery');
    expect(mig24).toContain("'PartiallyRefunded'");
    expect(mig24).toContain('append-only');
    expect(mig24).toContain('future verified earnings');

    const mig25 = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261205000025_versioned_legal_policy_consent.sql'),
      'utf8'
    );
    expect(mig25).toContain('CREATE TABLE IF NOT EXISTS public.legal_policy_documents');
    expect(mig25).toContain('CREATE TABLE IF NOT EXISTS public.policy_consent_events');
    expect(mig25).toContain('CREATE OR REPLACE FUNCTION public.record_policy_consent');
    expect(mig25).toContain('CREATE OR REPLACE FUNCTION public.get_my_policy_consent_history');
    expect(mig25).toContain('content_sha256');
    expect(mig25).toContain('append-only');
    expect(mig25).toContain('owner and qualified counsel approval');

    const invitationHierarchy = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261212000001_admin_invitation_hierarchy.sql'),
      'utf8'
    );
    expect(invitationHierarchy).toContain("'admin.invite'");
    expect(invitationHierarchy).toContain("CROSS JOIN (VALUES ('admins'), ('hr'))");
    expect(invitationHierarchy).toContain("r.role_name = 'Branch Manager'");

    const staffPermissionMigration = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261212000002_staff_categories_and_permissions.sql'),
      'utf8'
    );
    expect(staffPermissionMigration).toContain('CREATE TABLE IF NOT EXISTS public.staff_permission_assignments');
    expect(staffPermissionMigration).toContain('CREATE OR REPLACE FUNCTION public.replace_staff_permission_assignments');
    expect(staffPermissionMigration).toContain('CREATE OR REPLACE FUNCTION public.activate_staff_invitation');
    expect(staffPermissionMigration).toContain('REVOKE ALL ON FUNCTION public.activate_staff_invitation');
    expect(staffPermissionMigration).toContain('Staff permission history is immutable');
  });

  it('requires an idempotency key and a milestone for project checkout', () => {
    const checkout = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'functions', 'create-sslcommerz-session', 'index.ts'),
      'utf8'
    );

    expect(checkout).toContain('A valid idempotencyKey');
    expect(checkout).toContain('Project checkout requires a milestoneId');
    expect(checkout).not.toContain('total_budget');
  });

  it('uses atomic backend OTP completion from Flutter mobile app and removes retired web worker portal API', () => {
    const otpSheet = fs.readFileSync(
      path.join(
        REPO_ROOT,
        'lib',
        'features',
        'worker',
        'presentation',
        'widgets',
        'worker_job_otp_sheet.dart'
      ),
      'utf8'
    );

    expect(otpSheet).toContain("'verify_job_otp_and_release_escrow'");
    expect(
      fs.existsSync(path.join(REPO_ROOT, 'admin-web', 'src', 'app', 'api', 'public', 'portal', 'route.ts'))
    ).toBe(false);
  });

  it('submits mobile reviews only through the verified atomic backend RPC', () => {
    const datasource = fs.readFileSync(
      path.join(REPO_ROOT, 'lib', 'features', 'reviews', 'data', 'datasources', 'review_remote_datasource.dart'),
      'utf8'
    );

    expect(datasource).toContain("'submit_worker_review'");
    expect(datasource).not.toContain(".from(DatabaseTables.reviews).insert");
    expect(datasource).not.toContain('reputations).upsert');
    expect(datasource).toContain('invalid response');
  });

  it('does not represent an unconfigured SMS gateway as a demo delivery channel', () => {
    const smsOtp = fs.readFileSync(
      path.join(REPO_ROOT, 'admin-web', 'src', 'server', 'services', 'sms-otp.ts'),
      'utf8'
    );

    expect(smsOtp).toContain("channel: 'unconfigured'");
    expect(smsOtp).not.toContain('in_app_demo');
    expect(smsOtp).toContain('No SMS provider is configured.');
  });

  it('enables RLS on every single table defined across migrations 02..18', () => {
    const files = fs
      .readdirSync(MIGRATIONS_DIR)
      .filter((name) => name.endsWith('.sql'))
      .sort();

    const createdTables = new Set<string>();
    const enabledTables = new Set<string>();
    for (const file of files) {
      const sql = fs.readFileSync(path.join(MIGRATIONS_DIR, file), 'utf8');
      for (const match of sql.matchAll(/CREATE TABLE IF NOT EXISTS public\.([a-z0-9_]+)\s*\(/gi)) {
        if (match[1]) createdTables.add(match[1]);
      }
      for (const match of sql.matchAll(
        /ALTER TABLE public\.([a-z0-9_]+) ENABLE ROW LEVEL SECURITY;/gi
      )) {
        if (match[1]) enabledTables.add(match[1]);
      }
    }

    expect(createdTables.size).toBeGreaterThanOrEqual(70);
    expect(createdTables.has('organization_profiles')).toBe(true);
    expect(createdTables.has('organization_members')).toBe(true);
    expect(createdTables.has('webhook_events')).toBe(true);
    expect(createdTables.has('background_jobs')).toBe(true);
    expect(createdTables.has('fcm_tokens')).toBe(true);
    expect(createdTables.has('requirement_analyses')).toBe(true);
    expect(createdTables.has('file_metadata')).toBe(true);

    for (const table of createdTables) {
      expect(enabledTables.has(table)).toBe(true);
    }
  });

  it('keeps functions search_path-pinned and excludes legacy 8-param payment overload', () => {
    const fnSql = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261204000011_functions_and_triggers.sql'),
      'utf8'
    );

    // Count SECURITY DEFINER blocks and verify each specifies SET search_path = pg_catalog, public
    const secDefinerCount = (fnSql.match(/SECURITY DEFINER/g) || []).length;
    const pinnedPathCount = (fnSql.match(/SET search_path = pg_catalog, public/g) || []).length;
    expect(secDefinerCount).toBeGreaterThan(15);
    expect(pinnedPathCount).toBeGreaterThanOrEqual(secDefinerCount);

    // Ensure legacy 8-param complete_payment_transaction overload is completely removed
    const settleMatches = fnSql.match(/CREATE OR REPLACE FUNCTION public\.complete_payment_transaction\(/g) || [];
    expect(settleMatches.length).toBe(1);

    // Ensure new RPCs resolving client RLS/trigger gaps exist
    expect(fnSql).toContain('CREATE OR REPLACE FUNCTION public.confirm_cash_on_completion_booking(');
    expect(fnSql).toContain('CREATE OR REPLACE FUNCTION public.record_self_account_lifecycle_event(');
    expect(fnSql).toContain('CREATE OR REPLACE FUNCTION public.create_project_with_team(');
    expect(fnSql).toContain('CREATE OR REPLACE FUNCTION public.add_project_team_member(');
    expect(fnSql).toContain('CREATE OR REPLACE FUNCTION public.save_requirement_matches(');
  });

  it('adds reversible archive metadata and protects archived support ticket fields', () => {
    const archiveSql = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261212000009_reversible_archive_controls.sql'),
      'utf8'
    );

    for (const table of [
      'admin_invitations',
      'support_tickets',
      'maker_checker_approvals',
      'payout_requests',
      'refund_requests',
    ]) {
      expect(archiveSql).toContain(`ALTER TABLE public.${table}`);
      expect(archiveSql).toContain(`idx_${table}_archived`);
    }

    expect(archiveSql).toContain('NEW.archived_at IS DISTINCT FROM OLD.archived_at');
    expect(archiveSql).toContain('NEW.archived_by IS DISTINCT FROM OLD.archived_by');
    expect(archiveSql).toContain('OLD.archived_at IS NOT NULL');
  });

  it('creates all structured Phase 10 domain Storage buckets and path-scoped RLS policies', () => {
    const storageSql = fs.readFileSync(
      path.join(MIGRATIONS_DIR, '20261204000013_storage_buckets_and_policies.sql'),
      'utf8'
    );

    for (const bucket of [
      'user-profiles',
      'organization-assets',
      'project-files',
      'message-attachments',
      'system-assets',
      'app-releases',
    ]) {
      expect(storageSql).toContain(`'${bucket}'`);
    }

    expect(storageSql).toContain("'verification-documents'");
    expect(storageSql).toContain('Organization Assets Read Scoped');
    expect(storageSql).toContain('Message Attachments Participant Access');
  });

  it('keeps supabase/seed.sql strictly reference-only without fake/demo users', () => {
    const seedSql = fs.readFileSync(path.join(REPO_ROOT, 'supabase', 'seed.sql'), 'utf8');

    expect(seedSql).toContain("INSERT INTO public.roles");
    expect(seedSql).toContain("'Organization'");
    expect(seedSql).toContain("INSERT INTO public.branches");
    expect(seedSql).toContain("'EVNT'");
    expect(seedSql).toContain('0.1500');
    expect(seedSql).toContain("INSERT INTO public.permissions");

    // Zero fake/demo user inserts in seed.sql
    expect(seedSql).not.toMatch(/INSERT INTO public\.users/i);
    expect(seedSql).not.toMatch(/INSERT INTO public\.worker_profiles/i);
    expect(seedSql).not.toMatch(/INSERT INTO public\.admin_profiles/i);
  });

  it('fixes reset_test_data.sql dependency handling and keeps the backend guides', () => {
    const resetSql = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'scripts', 'reset_test_data.sql'),
      'utf8'
    );
    expect(resetSql).toContain('trg_worker_commission_ledger_immutable');
    expect(resetSql).toContain('DELETE FROM public.organization_profiles');
    expect(resetSql).toContain('WHERE NOT (user_id = ANY(v_primary_admin_uids))');

    const requiredDocs = [
      path.join(REPO_ROOT, 'supabase', 'README.md'),
      path.join(REPO_ROOT, 'docs', 'database', 'schema.md'),
      path.join(REPO_ROOT, 'docs', 'database', 'migrations.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'storage.md'),
      path.join(REPO_ROOT, 'docs', 'api', 'api-reference.md'),
      path.join(REPO_ROOT, 'docs', 'security', 'security.md'),
      path.join(REPO_ROOT, 'docs', 'architecture', 'business-workflows.md'),
    ];

    for (const docPath of requiredDocs) {
      expect(fs.existsSync(docPath)).toBe(true);
      expect(fs.readFileSync(docPath, 'utf8').trim().length).toBeGreaterThan(300);
    }
  });
});
