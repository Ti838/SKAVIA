import type { DashboardMetrics, SecurityIncidentItem } from '../repository';
import type { StoreDbClient } from './base';
import type { SupabaseIdentityStore } from './identity-store';
import type { SupabaseOperationsDirectoryStore } from './operations-directory-store';
import type { BookingsStore } from './bookings-store';
import type { DisputesStore } from './disputes-store';

const SECURITY_INCIDENT_COLUMNS =
  'incident_id, title, severity, status, source, affected_user_id, branch_id, summary, created_at, resolved_at';

export class SupabaseGovernanceStore {
  constructor(
    private readonly db: StoreDbClient,
    private readonly identity: SupabaseIdentityStore,
    private readonly directory: SupabaseOperationsDirectoryStore,
    private readonly bookings: BookingsStore,
    private readonly disputes: DisputesStore
  ) {}

  async getDashboardMetrics(branchFilter: string[] | null): Promise<DashboardMetrics> {
    if (branchFilter && branchFilter.length === 0) {
      const auditRes = await this.identity.listAuditLogs({ limit: 8 });
      return {
        totalCustomers: 0,
        totalWorkers: 0,
        verifiedWorkers: 0,
        pendingVerifications: 0,
        activeBookings: 0,
        openDisputes: 0,
        completedPaymentsVolume: 0,
        pendingFinancialApprovals: 0,
        openSecurityIncidents: 0,
        branchBreakdown: [],
        recentAuditLogs: auditRes,
      };
    }

    try {
      const [rpcRes, auditRes] = await Promise.all([
        this.db.rpc('get_admin_dashboard_metrics', { p_branch_ids: branchFilter }),
        this.identity.listAuditLogs({ limit: 8 }),
      ]);
      if (!rpcRes.error && rpcRes.data && typeof rpcRes.data === 'object') {
        const d = rpcRes.data as Record<string, unknown>;
        const rawBreakdown = Array.isArray(d.branchBreakdown) ? d.branchBreakdown : [];
        return {
          totalCustomers: Number(d.totalCustomers ?? 0),
          totalWorkers: Number(d.totalWorkers ?? 0),
          verifiedWorkers: Number(d.verifiedWorkers ?? 0),
          pendingVerifications: Number(d.pendingVerifications ?? 0),
          activeBookings: Number(d.activeBookings ?? 0),
          openDisputes: Number(d.openDisputes ?? 0),
          completedPaymentsVolume: Number(d.completedPaymentsVolume ?? 0),
          pendingFinancialApprovals: Number(d.pendingFinancialApprovals ?? 0),
          openSecurityIncidents: Number(d.openSecurityIncidents ?? 0),
          branchBreakdown: rawBreakdown.map((item) => {
            const b = item as Record<string, unknown>;
            return {
              branch_id: String(b.branch_id ?? ''),
              code: String(b.code ?? ''),
              name: String(b.name ?? ''),
              activeBookings: Number(b.activeBookings ?? 0),
              workersCount: Number(b.workersCount ?? 0),
              volumeBdt: Number(b.volumeBdt ?? 0),
            };
          }),
          recentAuditLogs: auditRes,
        };
      }
    } catch {
      // Fallback to JS aggregation when RPC is not yet deployed or mocked in unit tests
    }

    return this.getDashboardMetricsLegacy(branchFilter);
  }

  async getDashboardMetricsLegacy(branchFilter: string[] | null): Promise<DashboardMetrics> {
    let paymentsQuery = this.db
      .from('payments')
      .select('payment_id, branch_id, total_amount, status')
      .eq('status', 'Completed');
    let approvalsQuery = this.db
      .from('maker_checker_approvals')
      .select('approval_id, branch_id')
      .eq('status', 'Pending');
    if (branchFilter && branchFilter.length > 0) {
      paymentsQuery = paymentsQuery.in('branch_id', branchFilter);
      approvalsQuery = approvalsQuery.in('branch_id', branchFilter);
    }
    const [branchesRes, workersRes, bookingsRes, verifRes, disputesRes, paymentsRes, approvalsRes, incidentsRes, auditRes, custRes] =
      await Promise.all([
        this.directory.listBranches(branchFilter),
        this.directory.listWorkers({ branchFilter }),
        this.bookings.listBookings({ branchFilter }),
        this.directory.listVerifications({ branchFilter, status: 'Pending' }),
        this.disputes.listDisputes({ branchFilter, status: 'Investigating' }),
        branchFilter && branchFilter.length === 0 ? Promise.resolve({ data: [] }) : paymentsQuery,
        branchFilter && branchFilter.length === 0 ? Promise.resolve({ data: [] }) : approvalsQuery,
        this.db.from('security_incidents').select('incident_id').in('status', ['Open', 'Investigating']),
        this.identity.listAuditLogs({ limit: 8 }),
        this.directory.listCustomers({ branchFilter }),
      ]);

    const filteredPayments = (paymentsRes.data ?? []).filter(
      (p) => !branchFilter || (p.branch_id && branchFilter.includes(p.branch_id))
    );
    const completedVolume = filteredPayments
      .filter((p) => p.status === 'Completed')
      .reduce((acc, p) => acc + Number(p.total_amount ?? 0), 0);

    const filteredApprovals = (approvalsRes.data ?? []).filter(
      (a) => !branchFilter || (a.branch_id && branchFilter.includes(a.branch_id))
    );

    const branchBreakdown = branchesRes.map((b) => {
      const bWorkers = workersRes.filter((w) => w.branch_id === b.branch_id).length;
      const bBookings = bookingsRes.filter(
        (bk) => bk.branch_id === b.branch_id && ['Requested', 'Accepted', 'In Progress'].includes(bk.status)
      ).length;
      const bVol = filteredPayments
        .filter((p) => p.branch_id === b.branch_id && p.status === 'Completed')
        .reduce((acc, p) => acc + Number(p.total_amount ?? 0), 0);
      return {
        branch_id: b.branch_id,
        code: b.code,
        name: b.name,
        activeBookings: bBookings,
        workersCount: bWorkers,
        volumeBdt: bVol,
      };
    });

    return {
      totalCustomers: custRes.length,
      totalWorkers: workersRes.length,
      verifiedWorkers: workersRes.filter((w) => w.verification_status === 'Verified').length,
      pendingVerifications: verifRes.length,
      activeBookings: bookingsRes.filter((b) => ['Requested', 'Accepted', 'In Progress'].includes(b.status)).length,
      openDisputes: disputesRes.length,
      completedPaymentsVolume: completedVolume,
      pendingFinancialApprovals: filteredApprovals.length,
      openSecurityIncidents: (incidentsRes.data ?? []).length,
      branchBreakdown,
      recentAuditLogs: auditRes,
    };
  }

  async globalSearch(query: string, branchFilter: string[] | null) {
    const q = query.trim().toLowerCase();
    if (!q) return [];
    if (branchFilter && branchFilter.length === 0) return [];

    try {
      const rpcRes = await this.db.rpc('admin_global_search', {
        p_query: q,
        p_branch_ids: branchFilter,
      });
      if (!rpcRes.error && Array.isArray(rpcRes.data)) {
        return rpcRes.data as Array<{
          type: 'customer' | 'worker' | 'booking' | 'branch';
          id: string;
          title: string;
          subtitle: string;
          href: string;
        }>;
      }
    } catch {
      // Fallback when RPC is not yet deployed or mocked in unit tests
    }

    return this.globalSearchLegacy(q, branchFilter);
  }

  async globalSearchLegacy(q: string, branchFilter: string[] | null) {
    let bookingQuery = this.db
      .from('service_requests')
      .select('service_request_id, branch_id, status, users!service_requests_client_id_fkey(full_name), worker_profiles(branch_id, users(full_name))')
      .order('created_at', { ascending: false })
      .limit(50);
    if (branchFilter && branchFilter.length > 0) {
      bookingQuery = bookingQuery.in('branch_id', branchFilter);
    }

    const [customers, workers, bookingsRes, branches] = await Promise.all([
      this.directory.listCustomers({ branchFilter, search: q }),
      this.directory.listWorkers({ branchFilter, search: q }),
      bookingQuery,
      this.directory.listBranches(branchFilter),
    ]);

    const hits: Array<{ type: 'customer' | 'worker' | 'booking' | 'branch'; id: string; title: string; subtitle: string; href: string }> = [];
    for (const c of customers.slice(0, 4)) {
      hits.push({ type: 'customer', id: c.user_id, title: c.full_name, subtitle: `${c.customer_type} • ${c.email ?? c.user_id}`, href: `/customers?q=${encodeURIComponent(c.user_id)}` });
    }
    for (const w of workers.slice(0, 4)) {
      hits.push({ type: 'worker', id: w.worker_profile_id, title: w.full_name, subtitle: `${w.title} • ${w.branch_name ?? 'Unassigned'}`, href: `/workers?q=${encodeURIComponent(w.worker_profile_id)}` });
    }
    const bookingHits: Array<{ service_request_id: string; client_name: string; worker_name: string; status: string }> = [];
    for (const r of bookingsRes.data ?? []) {
      const row = r as Record<string, unknown>;
      const wp = Array.isArray(row.worker_profiles) ? row.worker_profiles[0] : row.worker_profiles;
      const wpRec = (wp ?? null) as Record<string, unknown> | null;
      const effBranchId = (row.branch_id as string | null) ?? (wpRec?.branch_id as string | null) ?? null;
      if (branchFilter && (!effBranchId || !branchFilter.includes(effBranchId))) continue;
      const joinedClient = row['users!service_requests_client_id_fkey'] ?? row.users;
      const cObj = (Array.isArray(joinedClient) ? joinedClient[0] : joinedClient) as { full_name?: string } | null;
      const wuRaw = wpRec?.users;
      const wuObj = (Array.isArray(wuRaw) ? wuRaw[0] : wuRaw) as { full_name?: string } | null;
      const srId = String(row.service_request_id ?? '');
      const clientName = cObj?.full_name ?? 'Client';
      if (!srId.toLowerCase().includes(q) && !clientName.toLowerCase().includes(q)) continue;
      bookingHits.push({
        service_request_id: srId,
        client_name: clientName,
        worker_name: wuObj?.full_name ?? 'Assigned Specialist',
        status: String(row.status ?? ''),
      });
      if (bookingHits.length >= 4) break;
    }
    for (const b of bookingHits) {
      hits.push({ type: 'booking', id: b.service_request_id, title: `Booking ${b.service_request_id.slice(0, 8)}`, subtitle: `${b.client_name} -> ${b.worker_name} (${b.status})`, href: `/bookings?id=${encodeURIComponent(b.service_request_id)}` });
    }
    for (const br of branches.filter((x) => x.name.toLowerCase().includes(q) || x.code.toLowerCase().includes(q))) {
      hits.push({ type: 'branch', id: br.branch_id, title: br.name, subtitle: `Branch Code: ${br.code}`, href: '/branches' });
    }
    return hits.slice(0, 12);
  }

  async listIncidents(): Promise<SecurityIncidentItem[]> {
    const { data, error } = await this.db
      .from('security_incidents')
      .select(SECURITY_INCIDENT_COLUMNS)
      .order('created_at', { ascending: false })
      .limit(100);
    if (error) throw new Error(error.message);
    return (data ?? []) as SecurityIncidentItem[];
  }

  async createIncident(input: { title: string; severity: string; summary: string; affectedUserId?: string; branchId?: string }): Promise<SecurityIncidentItem> {
    const { data, error } = await this.db
      .from('security_incidents')
      .insert({
        title: input.title,
        severity: input.severity,
        status: 'Open',
        source: 'Manual',
        affected_user_id: input.affectedUserId ?? null,
        branch_id: input.branchId ?? null,
        summary: input.summary,
      })
      .select(SECURITY_INCIDENT_COLUMNS)
      .single();
    if (error || !data) throw new Error(error?.message ?? 'Failed creating incident');
    return data as SecurityIncidentItem;
  }

  async updateIncident(input: { incidentId: string; status: string }): Promise<SecurityIncidentItem> {
    const resolvedAt = input.status === 'Resolved' || input.status === 'Closed' ? new Date().toISOString() : null;
    const { data, error } = await this.db
      .from('security_incidents')
      .update({ status: input.status, resolved_at: resolvedAt })
      .eq('incident_id', input.incidentId)
      .select(SECURITY_INCIDENT_COLUMNS)
      .single();
    if (error || !data) throw new Error(error?.message ?? 'Failed updating incident');
    return data as SecurityIncidentItem;
  }

  async getSystemSettings() {
    const { data, error } = await this.db
      .from('system_settings')
      .select('setting_key, setting_value, description, updated_at')
      .order('setting_key');
    if (error) throw new Error(error.message);
    return data ?? [];
  }

  async upsertSystemSetting(key: string, value: unknown, actorUserId: string) {
    const { error } = await this.db.from('system_settings').upsert({
      setting_key: key,
      setting_value: value,
      updated_by: actorUserId,
      updated_at: new Date().toISOString(),
    }, { onConflict: 'setting_key' });
    if (error) throw new Error(error.message);
  }

  async listBackupLogs() {
    const { data, error } = await this.db
      .from('backup_verification_logs')
      .select('verification_id, environment, restore_target, status, verified_at, rpo_minutes, rto_minutes')
      .order('verified_at', { ascending: false })
      .limit(25);
    if (error) throw new Error(error.message);
    return data ?? [];
  }
}

