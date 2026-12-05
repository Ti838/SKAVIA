import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');
const MIGRATIONS_DIR = path.join(REPO_ROOT, 'supabase', 'migrations');

describe('SKAVIA Phase 10 Stage 2 - Migrations, Seed, RLS & Backend Docs Verification', () => {
  it('organizes supabase/migrations cleanly with strict 01..20 dependency numbering', () => {
    const files = fs
      .readdirSync(MIGRATIONS_DIR)
      .filter((name) => name.endsWith('.sql'))
      .sort();

    expect(files.length).toBe(20);
    for (let i = 1; i <= 20; i += 1) {
      const expectedSeq = `${String(i).padStart(6, '0')}_`;
      expect(files[i - 1]?.slice(8).startsWith(expectedSeq)).toBe(true);
    }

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

  it('fixes reset_test_data.sql dependency handling and delivers all 7 backend docs', () => {
    const resetSql = fs.readFileSync(
      path.join(REPO_ROOT, 'supabase', 'scripts', 'reset_test_data.sql'),
      'utf8'
    );
    expect(resetSql).toContain('trg_worker_commission_ledger_immutable');
    expect(resetSql).toContain('DELETE FROM public.organization_profiles');
    expect(resetSql).toContain('WHERE NOT (user_id = ANY(v_primary_admin_uids))');

    const requiredDocs = [
      path.join(REPO_ROOT, 'supabase', 'README.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'DATABASE.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'MIGRATIONS.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'STORAGE.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'API.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'SECURITY.md'),
      path.join(REPO_ROOT, 'docs', 'backend', 'WORKFLOWS.md'),
    ];

    for (const docPath of requiredDocs) {
      expect(fs.existsSync(docPath)).toBe(true);
      expect(fs.readFileSync(docPath, 'utf8').trim().length).toBeGreaterThan(300);
    }
  });
});
