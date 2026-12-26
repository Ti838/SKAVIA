import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it, vi } from 'vitest';
import { SupabaseGovernanceStore } from '@/server/db/stores/governance-store';
import type { StoreDbClient } from '@/server/db/stores/base';

function createMockGovernanceFixture(options: { rpcEnabled: boolean }) {
  const tablesQueried: string[] = [];
  const rpcsCalled: Array<{ name: string; args: unknown }> = [];

  const branches = [
    { branch_id: 'br-1', name: 'SKAVIA Home', code: 'HOME', description: null, manager_id: null, is_active: true, created_at: '2026-12-01T00:00:00Z' },
    { branch_id: 'br-2', name: 'SKAVIA Tech', code: 'TECH', description: null, manager_id: null, is_active: true, created_at: '2026-12-01T00:00:00Z' },
  ];

  const workers = [
    { worker_profile_id: 'wp-1', user_id: 'u-w1', full_name: 'Karim Uddin', email: 'k@skavia.test', phone: null, branch_id: 'br-1', branch_name: 'SKAVIA Home', category_id: null, category_name: null, title: 'Electrician', location: 'Dhaka', expected_rate: 800, verification_status: 'Verified', account_status: 'active', rating_average: 4.9, total_reviews: 10, completed_jobs: 12, is_available: true, skills: ['Wiring'], created_at: '2026-12-01T00:00:00Z' },
    { worker_profile_id: 'wp-2', user_id: 'u-w2', full_name: 'Rahim Mia', email: 'r@skavia.test', phone: null, branch_id: 'br-2', branch_name: 'SKAVIA Tech', category_id: null, category_name: null, title: 'Network Tech', location: 'Dhaka', expected_rate: 1200, verification_status: 'Pending', account_status: 'active', rating_average: 4.7, total_reviews: 5, completed_jobs: 4, is_available: true, skills: ['LAN'], created_at: '2026-12-01T00:00:00Z' },
  ];

  const customers = [
    { user_id: 'u-c1', full_name: 'Rahim Chowdhury', email: 'rc@skavia.test', phone: null, status: 'Active', account_status: 'active', location: 'Dhaka', customer_type: 'Individual' as const, company_name: null, trade_license: null, booking_count: 1, branch_ids: ['br-1'], created_at: '2026-12-01T00:00:00Z' },
  ];

  const bookings = [
    { service_request_id: 'sr-11111111-aaaa', requirement_id: null, branch_id: 'br-1', branch_name: 'SKAVIA Home', client_id: 'u-c1', client_name: 'Rahim Chowdhury', worker_profile_id: 'wp-1', worker_name: 'Karim Uddin', status: 'In Progress', scheduled_at: null, agreed_price: 1500, estimated_price: null, negotiation_status: null, agreed_price_accepted_at: null, accepted_quote_id: null, quotes: [], service_notes: null, cancellation_reason: null, created_at: '2026-12-02T00:00:00Z' },
    { service_request_id: 'sr-22222222-bbbb', requirement_id: null, branch_id: 'br-2', branch_name: 'SKAVIA Tech', client_id: 'u-c1', client_name: 'Rahim Chowdhury', worker_profile_id: 'wp-2', worker_name: 'Rahim Mia', status: 'Completed', scheduled_at: null, agreed_price: 2500, estimated_price: null, negotiation_status: null, agreed_price_accepted_at: null, accepted_quote_id: null, quotes: [], service_notes: null, cancellation_reason: null, created_at: '2026-12-02T00:00:00Z' },
  ];

  const payments = [
    { payment_id: 'pay-1', branch_id: 'br-1', total_amount: 1500, status: 'Completed' },
    { payment_id: 'pay-2', branch_id: 'br-2', total_amount: 2500, status: 'Completed' },
  ];

  const approvals = [{ approval_id: 'app-1', branch_id: 'br-1', status: 'Pending' }];
  const incidents = [{ incident_id: 'inc-1', status: 'Open' }];
  const auditLogs = [
    { log_id: 'log-1', user_id: 'admin-1', action: 'admin.login', entity_type: 'admin_session', entity_id: 's-1', details: null, ip_address: null, correlation_id: null, created_at: '2026-12-23T00:00:00Z' },
  ];

  const makeQueryChain = (table: string) => {
    let branchIn: string[] | null = null;
    const chain: Record<string, unknown> = {
      select: () => chain,
      eq: () => chain,
      in: (col: string, vals: string[]) => {
        if (col === 'branch_id') branchIn = vals;
        return chain;
      },
      order: () => chain,
      limit: () => chain,
      then: (resolve: (val: { data: unknown[]; error: null }) => void) => {
        if (table === 'payments') {
          const rows = branchIn ? payments.filter((p) => branchIn!.includes(p.branch_id)) : payments;
          return Promise.resolve({ data: rows, error: null }).then(resolve);
        }
        if (table === 'maker_checker_approvals') {
          const rows = branchIn ? approvals.filter((a) => branchIn!.includes(a.branch_id)) : approvals;
          return Promise.resolve({ data: rows, error: null }).then(resolve);
        }
        if (table === 'security_incidents') {
          return Promise.resolve({ data: incidents, error: null }).then(resolve);
        }
        if (table === 'service_requests') {
          const rawRows = bookings
            .filter((b) => !branchIn || branchIn.includes(b.branch_id))
            .map((b) => ({
              service_request_id: b.service_request_id,
              branch_id: b.branch_id,
              status: b.status,
              users: { full_name: b.client_name },
              worker_profiles: { branch_id: b.branch_id, users: { full_name: b.worker_name } },
            }));
          return Promise.resolve({ data: rawRows, error: null }).then(resolve);
        }
        return Promise.resolve({ data: [], error: null }).then(resolve);
      },
    };
    return chain;
  };

  const mockDb = {
    from: (table: string) => {
      tablesQueried.push(table);
      return makeQueryChain(table);
    },
    rpc: vi.fn(async (fnName: string, args: Record<string, unknown>) => {
      rpcsCalled.push({ name: fnName, args });
      if (!options.rpcEnabled) {
        return { data: null, error: { message: 'function not found' } };
      }
      const branchIds = (args.p_branch_ids as string[] | null) ?? null;
      if (fnName === 'get_admin_dashboard_metrics') {
        const scopedBranches = branchIds ? branches.filter((b) => branchIds.includes(b.branch_id)) : branches;
        const scopedWorkers = branchIds ? workers.filter((w) => branchIds.includes(w.branch_id)) : workers;
        const scopedBookings = branchIds ? bookings.filter((b) => branchIds.includes(b.branch_id)) : bookings;
        const scopedPayments = branchIds ? payments.filter((p) => branchIds.includes(p.branch_id)) : payments;
        const scopedApprovals = branchIds ? approvals.filter((a) => branchIds.includes(a.branch_id)) : approvals;
        return {
          data: {
            totalCustomers: customers.length,
            totalWorkers: scopedWorkers.length,
            verifiedWorkers: scopedWorkers.filter((w) => w.verification_status === 'Verified').length,
            pendingVerifications: branchIds && !branchIds.includes('br-1') ? 0 : 1,
            activeBookings: scopedBookings.filter((b) => ['Requested', 'Accepted', 'In Progress'].includes(b.status)).length,
            openDisputes: branchIds && !branchIds.includes('br-1') ? 0 : 1,
            completedPaymentsVolume: scopedPayments.reduce((s, p) => s + p.total_amount, 0),
            pendingFinancialApprovals: scopedApprovals.length,
            openSecurityIncidents: incidents.length,
            branchBreakdown: scopedBranches.map((b) => ({
              branch_id: b.branch_id,
              code: b.code,
              name: b.name,
              activeBookings: scopedBookings.filter((bk) => bk.branch_id === b.branch_id && ['Requested', 'Accepted', 'In Progress'].includes(bk.status)).length,
              workersCount: scopedWorkers.filter((w) => w.branch_id === b.branch_id).length,
              volumeBdt: scopedPayments.filter((p) => p.branch_id === b.branch_id).reduce((s, p) => s + p.total_amount, 0),
            })),
          },
          error: null,
        };
      }
      if (fnName === 'admin_global_search') {
        const q = String(args.p_query ?? '').toLowerCase();
        const hits = [
          ...customers
            .filter((c) => c.full_name.toLowerCase().includes(q))
            .map((c) => ({ type: 'customer', id: c.user_id, title: c.full_name, subtitle: `${c.customer_type} • ${c.email}`, href: `/customers?q=${c.user_id}` })),
          ...workers
            .filter((w) => (!branchIds || branchIds.includes(w.branch_id)) && w.full_name.toLowerCase().includes(q))
            .map((w) => ({ type: 'worker', id: w.worker_profile_id, title: w.full_name, subtitle: `${w.title} • ${w.branch_name}`, href: `/workers?q=${w.worker_profile_id}` })),
          ...bookings
            .filter((b) => (!branchIds || branchIds.includes(b.branch_id)) && (b.service_request_id.toLowerCase().includes(q) || b.client_name.toLowerCase().includes(q)))
            .map((b) => ({ type: 'booking', id: b.service_request_id, title: `Booking ${b.service_request_id.slice(0, 8)}`, subtitle: `${b.client_name} -> ${b.worker_name} (${b.status})`, href: `/bookings?id=${b.service_request_id}` })),
        ];
        return { data: hits.slice(0, 12), error: null };
      }
      return { data: null, error: { message: 'unknown rpc' } };
    }),
  } as unknown as StoreDbClient;

  const mockIdentity = {
    listAuditLogs: vi.fn(async () => auditLogs),
  };

  const mockDirectory = {
    listBranches: vi.fn(async (bf: string[] | null) => (bf ? branches.filter((b) => bf.includes(b.branch_id)) : branches)),
    listWorkers: vi.fn(async ({ branchFilter, search }: { branchFilter: string[] | null; search?: string }) =>
      workers.filter(
        (w) =>
          (!branchFilter || branchFilter.includes(w.branch_id)) &&
          (!search || w.full_name.toLowerCase().includes(search.toLowerCase()))
      )
    ),
    listCustomers: vi.fn(async ({ search }: { branchFilter: string[] | null; search?: string }) =>
      customers.filter((c) => !search || c.full_name.toLowerCase().includes(search.toLowerCase()))
    ),
    listVerifications: vi.fn(async ({ branchFilter }: { branchFilter: string[] | null }) =>
      branchFilter && !branchFilter.includes('br-1') ? [] : [{ verification_id: 'ver-1' }]
    ),
  };

  const mockDispatch = {
    listBookings: vi.fn(async ({ branchFilter }: { branchFilter: string[] | null }) =>
      branchFilter ? bookings.filter((b) => branchFilter.includes(b.branch_id)) : bookings
    ),
    listDisputes: vi.fn(async ({ branchFilter }: { branchFilter: string[] | null }) =>
      branchFilter && !branchFilter.includes('br-1') ? [] : [{ dispute_id: 'disp-1' }]
    ),
  };

  const store = new SupabaseGovernanceStore(
    mockDb,
    mockIdentity as never,
    mockDirectory as never,
    mockDispatch as never,
    mockDispatch as never
  );

  return { store, tablesQueried, rpcsCalled, mockDirectory, mockDispatch };
}

describe('Phase 2 Performance Optimization — Dashboard Metrics & Global Search Parity', () => {
  it('returns identical metrics between RPC path and legacy path (global & branch-scoped)', async () => {
    const rpcFix = createMockGovernanceFixture({ rpcEnabled: true });
    const legacyFix = createMockGovernanceFixture({ rpcEnabled: false });

    const [rpcGlobal, legacyGlobal] = await Promise.all([
      rpcFix.store.getDashboardMetrics(null),
      legacyFix.store.getDashboardMetrics(null),
    ]);
    expect(rpcGlobal).toEqual(legacyGlobal);
    // RPC path skips full listWorkers/listBookings/listCustomers/payments queries
    expect(rpcFix.tablesQueried).toEqual([]);
    expect(rpcFix.mockDirectory.listWorkers).not.toHaveBeenCalled();
    expect(rpcFix.mockDispatch.listBookings).not.toHaveBeenCalled();

    const [rpcBranch, legacyBranch] = await Promise.all([
      rpcFix.store.getDashboardMetrics(['br-1']),
      legacyFix.store.getDashboardMetrics(['br-1']),
    ]);
    expect(rpcBranch).toEqual(legacyBranch);

    const emptyBranch = await rpcFix.store.getDashboardMetrics([]);
    expect(emptyBranch.totalWorkers).toBe(0);
    expect(emptyBranch.branchBreakdown).toEqual([]);
  });

  it('returns identical globalSearch hits via single RPC without querying booking_quotes', async () => {
    const rpcFix = createMockGovernanceFixture({ rpcEnabled: true });
    const fallbackFix = createMockGovernanceFixture({ rpcEnabled: false });

    const [rpcHits, fallbackHits] = await Promise.all([
      rpcFix.store.globalSearch('rahim', ['br-1']),
      fallbackFix.store.globalSearch('rahim', ['br-1']),
    ]);

    expect(rpcHits).toEqual(fallbackHits);
    expect(rpcHits.length).toBeGreaterThan(0);
    expect(rpcFix.tablesQueried).toEqual([]);
    expect(fallbackFix.tablesQueried).not.toContain('booking_quotes');
    expect(fallbackFix.mockDispatch.listBookings).not.toHaveBeenCalled();
    expect(await rpcFix.store.globalSearch('   ', null)).toEqual([]);
  });

  it('ships hardened migration 20261223000001 with pinned search_path and service_role-only execute', () => {
    const migPath = path.resolve(
      __dirname,
      '..',
      '..',
      '..',
      'supabase',
      'migrations',
      '20261223000001_dashboard_metrics_and_search_rpcs.sql'
    );
    const sql = fs.readFileSync(migPath, 'utf8');
    expect(sql).toContain('CREATE OR REPLACE FUNCTION public.get_admin_dashboard_metrics');
    expect(sql).toContain('CREATE OR REPLACE FUNCTION public.admin_global_search');
    expect(sql).toContain('SET search_path = public, pg_temp');
    expect(sql).toContain('FROM PUBLIC, anon, authenticated');
    expect(sql).toContain('TO service_role');
    expect(sql).toContain('idx_payments_status_branch');
    expect(sql).toContain('idx_service_requests_branch_status');
  });
});
