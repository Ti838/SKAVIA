import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import type {
  AdminRoleName,
  AdminWorkspaceKey,
  AppReleaseChannel,
  AppReleasePlatform,
  AppReleaseStatus,
  BranchSummary,
  InvitableAdminRole,
  InvitationDeliveryStatus,
  InvitationStatus,
  PermissionKey,
  ReleaseTelemetryEventType,
} from '@/lib/contracts';
import type {
  AdminAccountRecord,
  AdminInvitationRecord,
  AdminLoginEventRecord,
  AdminNotificationRecord,
  AdminPasskeyRecord,
  AdminRepository,
  AdminSessionRecord,
  AuditLogEntry,
  AuditWriteInput,
  BookingListItem,
  CustomerDirectoryItem,
  DashboardMetrics,
  DisputeItem,
  FinanceLedgerSnapshot,
  FinanceRequestArchiveFilter,
  FinanceRequestArchiveTarget,
  FinanceRequestArchiveType,
  LoginEventOutcome,
  ProjectSummaryItem,
  SecurityIncidentItem,
  ServiceTaxonomyItem,
  VerificationQueueItem,
  WebAuthnChallengeRecord,
  WorkerDirectoryItem,
} from './repository';
import { readAllUserIds } from './read-all';
import { REAL_SPECIALIST_FILTER } from '@/lib/worker-placeholder';
import { FinanceApprovalsStore } from './stores/finance-approvals-store';
import { FinanceLedgerStore } from './stores/finance-ledger-store';
import { FinancePayoutsStore } from './stores/finance-payouts-store';
import { FinanceRefundsStore } from './stores/finance-refunds-store';
import { SupabaseGovernanceStore } from './stores/governance-store';
import { SupabaseIdentityStore } from './stores/identity-store';
import { SupabaseInvitationsStore } from './stores/invitations-store';
import { SupabaseOperationsDirectoryStore } from './stores/operations-directory-store';
import { BookingsStore } from './stores/bookings-store';
import { DisputesStore } from './stores/disputes-store';
import { ProjectsStore } from './stores/projects-store';
import { ServiceCatalogStore } from './stores/service-catalog-store';
import { SupabasePasskeysStore } from './stores/passkeys-store';
import { SupabaseReleasesStore } from './stores/releases-store';
import { SupabaseReleasesTelemetryStore } from './stores/releases-telemetry-store';
import { SupabaseSupportStore } from './stores/support-store';
import { SupabaseHrStore } from './stores/hr-store';
import { SupabaseLegalPolicyStore } from './stores/legal-policy-store';
import { CompanyDeskStore } from './stores/company-desk-store';

/**
 * Facade implementing [AdminRepository] by composing cohesive domain stores
 * ([SupabaseIdentityStore], [SupabaseInvitationsStore], [SupabasePasskeysStore],
 *  [SupabaseOperationsDirectoryStore], [BookingsStore], [ProjectsStore], [DisputesStore], [ServiceCatalogStore],
 *  the finance stores, [SupabaseGovernanceStore], [SupabaseReleasesStore],
 *  [SupabaseReleasesTelemetryStore]).
 */
export class SupabaseAdminRepository implements AdminRepository {
  private readonly db: SupabaseClient;
  private readonly identity: SupabaseIdentityStore;
  private readonly invitations: SupabaseInvitationsStore;
  private readonly passkeys: SupabasePasskeysStore;
  private readonly directory: SupabaseOperationsDirectoryStore;
  private readonly bookings: BookingsStore;
  private readonly projects: ProjectsStore;
  private readonly disputes: DisputesStore;
  private readonly serviceCatalog: ServiceCatalogStore;
  private readonly financeLedger: FinanceLedgerStore;
  private readonly financeApprovals: FinanceApprovalsStore;
  private readonly financeRefunds: FinanceRefundsStore;
  private readonly financePayouts: FinancePayoutsStore;
  private readonly governance: SupabaseGovernanceStore;
  private readonly releases: SupabaseReleasesStore;
  private readonly releaseTelemetry: SupabaseReleasesTelemetryStore;
  private readonly support: SupabaseSupportStore;
  private readonly hr: SupabaseHrStore;
  private readonly legalPolicies: SupabaseLegalPolicyStore;
  private readonly companyDesk: CompanyDeskStore;

  constructor(supabaseUrl: string, serviceRoleKey: string) {
    this.db = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    this.identity = new SupabaseIdentityStore(this.db);
    this.invitations = new SupabaseInvitationsStore(this.db);
    this.passkeys = new SupabasePasskeysStore(this.db);
    this.directory = new SupabaseOperationsDirectoryStore(this.db);
    this.bookings = new BookingsStore(this.db);
    this.projects = new ProjectsStore(this.db);
    this.disputes = new DisputesStore(this.db);
    this.serviceCatalog = new ServiceCatalogStore(this.db);
    this.financeLedger = new FinanceLedgerStore(this.db);
    this.financeRefunds = new FinanceRefundsStore(this.db);
    this.financeApprovals = new FinanceApprovalsStore(this.db, this.financeRefunds);
    this.financePayouts = new FinancePayoutsStore(this.db);
    this.governance = new SupabaseGovernanceStore(this.db, this.identity, this.directory, this.bookings, this.disputes);
    this.releases = new SupabaseReleasesStore(this.db);
    this.releaseTelemetry = new SupabaseReleasesTelemetryStore(this.db);
    this.support = new SupabaseSupportStore(this.db);
    this.hr = new SupabaseHrStore(this.db);
    this.legalPolicies = new SupabaseLegalPolicyStore(this.db);
    this.companyDesk = new CompanyDeskStore(this.db);
  }

  listDeskConversations() { return this.companyDesk.listConversations(); }
  getDeskThread(conversationId: string) { return this.companyDesk.getThread(conversationId); }
  markDeskThreadRead(conversationId: string) { return this.companyDesk.markRead(conversationId); }
  sendDeskReply(input: Parameters<CompanyDeskStore['sendReply']>[0]) {
    return this.companyDesk.sendReply(input);
  }

  listLegalPolicies() { return this.legalPolicies.list(); }
  createLegalPolicy(input: Parameters<SupabaseLegalPolicyStore['create']>[0]) {
    return this.legalPolicies.create(input);
  }
  updateLegalPolicyDraft(input: Parameters<SupabaseLegalPolicyStore['updateDraft']>[0]) {
    return this.legalPolicies.updateDraft(input);
  }
  transitionLegalPolicy(input: Parameters<SupabaseLegalPolicyStore['transition']>[0]) {
    return this.legalPolicies.transition(input);
  }

  // Auth & Session + Admin IAM + Audit
  resolveAdminIdentity(userId: string) {
    return this.identity.resolveAdminIdentity(userId);
  }
  lookupPrimarySuperAdminByUsername(username: string) {
    return this.identity.lookupPrimarySuperAdminByUsername(username);
  }
  recordLoginEvent(event: {
    userId: string | null;
    email: string | null;
    surface?: string | null;
    outcome: LoginEventOutcome;
    mfaMethod?: string | null;
    ipAddress?: string | null;
    userAgent?: string | null;
    failureReason?: string | null;
  }): Promise<void> {
    return this.identity.recordLoginEvent(event);
  }
  listLoginEvents(limit?: number): Promise<AdminLoginEventRecord[]> {
    return this.identity.listLoginEvents(limit);
  }
  checkAndRegisterDevice(input: {
    userId: string;
    fingerprint: string;
    deviceLabel: string;
    ipAddress: string;
  }) {
    return this.identity.checkAndRegisterDevice(input);
  }
  createAdminSession(input: {
    userId: string;
    deviceLabel?: string;
    ipAddress?: string | null;
    permissionVersion: number;
    stepUpExpiresAt: string | null;
    expiresAt: string;
  }): Promise<AdminSessionRecord> {
    return this.identity.createAdminSession(input);
  }
  getAdminSession(sessionId: string): Promise<AdminSessionRecord | null> {
    return this.identity.getAdminSession(sessionId);
  }
  refreshSessionStepUp(sessionId: string, stepUpExpiresAt: string): Promise<void> {
    return this.identity.refreshSessionStepUp(sessionId, stepUpExpiresAt);
  }
  revokeSession(sessionId: string, revokedBy: string): Promise<void> {
    return this.identity.revokeSession(sessionId, revokedBy);
  }
  listSessions(userId?: string): Promise<AdminSessionRecord[]> {
    return this.identity.listSessions(userId);
  }
  writeAuditLog(entry: AuditWriteInput): Promise<void> {
    return this.identity.writeAuditLog(entry);
  }
  listAuditLogs(filters: { action?: string; userId?: string; limit?: number; since?: string }): Promise<AuditLogEntry[]> {
    return this.identity.listAuditLogs(filters);
  }
  listAdmins(): Promise<AdminAccountRecord[]> {
    return this.identity.listAdmins();
  }
  provisionAdmin(input: { userId: string; email: string; fullName: string; roleName: AdminRoleName; branchIds: string[]; actorUserId: string }): Promise<AdminAccountRecord> {
    return this.identity.provisionAdmin(input);
  }
  updateAdminPermissions(targetUserId: string, input: Record<string, unknown>, actorUserId: string): Promise<AdminAccountRecord> {
    return this.identity.updateAdminPermissions(targetUserId, input, actorUserId);
  }

  // Invitations & Activation Lifecycle
  createAdminInvitation(input: {
    fullName: string;
    email: string;
    roleName: InvitableAdminRole;
    branchIds: string[];
    workspaceKeys: AdminWorkspaceKey[];
    defaultWorkspace: AdminWorkspaceKey;
    permissionProfile: Array<{ permissionKey: PermissionKey; effect: 'ALLOW' | 'DENY' }>;
    note?: string;
    tokenHash: string;
    requireApproval: boolean;
    expiresAt: string;
    invitedBy: string;
  }): Promise<AdminInvitationRecord> {
    return this.invitations.createAdminInvitation(input);
  }
  listAdminInvitations(invitedBy?: string, archivedOnly?: boolean): Promise<AdminInvitationRecord[]> {
    return this.invitations.listAdminInvitations(invitedBy, archivedOnly);
  }
  archiveAdminInvitation(input: Parameters<AdminRepository['archiveAdminInvitation']>[0]) {
    return this.invitations.archiveAdminInvitation(input);
  }
  getInvitationById(invitationId: string): Promise<AdminInvitationRecord | null> {
    return this.invitations.getInvitationById(invitationId);
  }
  getInvitationByTokenHash(tokenHash: string): Promise<AdminInvitationRecord | null> {
    return this.invitations.getInvitationByTokenHash(tokenHash);
  }
  updateInvitationState(
    invitationId: string,
    patch: Partial<{
      token_hash: string;
      status: InvitationStatus;
      delivery_status: InvitationDeliveryStatus;
      delivery_error: string | null;
      approved_by: string | null;
      activated_user_id: string | null;
      expires_at: string;
      sent_at: string | null;
      opened_at: string | null;
      setup_started_at: string | null;
      approved_at: string | null;
      activated_at: string | null;
      revoked_at: string | null;
    }>
  ): Promise<AdminInvitationRecord> {
    return this.invitations.updateInvitationState(invitationId, patch);
  }
  claimInvitationForSetup(invitationId: string): Promise<boolean> {
    return this.invitations.claimInvitationForSetup(invitationId);
  }
  activateInvitedAdmin(input: {
    invitationId: string;
    userId: string;
    email: string;
    fullName: string;
    status: 'PendingApproval' | 'Active';
  }): Promise<void> {
    return this.invitations.activateInvitedAdmin(input);
  }

  // WebAuthn / Passkeys & Recovery Codes
  createWebAuthnChallenge(input: {
    userId: string | null;
    invitationId?: string | null;
    challenge: string;
    purpose: 'register' | 'authenticate' | 'step_up' | 'invite_activate';
    expiresAt: string;
  }): Promise<WebAuthnChallengeRecord> {
    return this.passkeys.createWebAuthnChallenge(input);
  }
  consumeWebAuthnChallenge(
    challengeId: string,
    purpose: 'register' | 'authenticate' | 'step_up' | 'invite_activate'
  ): Promise<WebAuthnChallengeRecord | null> {
    return this.passkeys.consumeWebAuthnChallenge(challengeId, purpose);
  }
  savePasskeyCredential(input: {
    credentialId: string;
    userId: string;
    friendlyName: string;
    publicKey: string;
    counter: number;
    transports: string[];
    deviceType: string;
    backedUp: boolean;
    aaguid: string | null;
  }): Promise<AdminPasskeyRecord> {
    return this.passkeys.savePasskeyCredential(input);
  }
  listPasskeysForUser(userId: string): Promise<AdminPasskeyRecord[]> {
    return this.passkeys.listPasskeysForUser(userId);
  }
  listAllPasskeys(): Promise<AdminPasskeyRecord[]> {
    return this.passkeys.listAllPasskeys();
  }
  getPasskeyById(credentialId: string): Promise<AdminPasskeyRecord | null> {
    return this.passkeys.getPasskeyById(credentialId);
  }
  touchPasskeyUsage(credentialId: string, newCounter: number): Promise<void> {
    return this.passkeys.touchPasskeyUsage(credentialId, newCounter);
  }
  revokePasskey(credentialId: string, revokedBy: string): Promise<void> {
    return this.passkeys.revokePasskey(credentialId, revokedBy);
  }
  setRecoveryCodeHashes(userId: string, hashes: string[]): Promise<void> {
    return this.passkeys.setRecoveryCodeHashes(userId, hashes);
  }
  getRecoveryCodeHashes(userId: string) {
    return this.passkeys.getRecoveryCodeHashes(userId);
  }

  // Dashboard, Search & Security Governance
  getDashboardMetrics(branchFilter: string[] | null): Promise<DashboardMetrics> {
    return this.governance.getDashboardMetrics(branchFilter);
  }
  globalSearch(query: string, branchFilter: string[] | null) {
    return this.governance.globalSearch(query, branchFilter);
  }
  listIncidents(): Promise<SecurityIncidentItem[]> {
    return this.governance.listIncidents();
  }
  createIncident(input: { title: string; severity: string; summary: string; affectedUserId?: string; branchId?: string }): Promise<SecurityIncidentItem> {
    return this.governance.createIncident(input);
  }
  updateIncident(input: { incidentId: string; status: string }): Promise<SecurityIncidentItem> {
    return this.governance.updateIncident(input);
  }
  getSystemSettings() {
    return this.governance.getSystemSettings();
  }
  upsertSystemSetting(key: string, value: unknown, actorUserId: string) {
    return this.governance.upsertSystemSetting(key, value, actorUserId);
  }
  listBackupLogs() {
    return this.governance.listBackupLogs();
  }

  // Operations (Branches, Customers, Workers, Verifications, Bookings, Teams, Disputes, Taxonomy)
  listBranches(branchFilter: string[] | null): Promise<BranchSummary[]> {
    return this.directory.listBranches(branchFilter);
  }
  createBranch(input: { name: string; code: string; description?: string; managerId?: string | null }): Promise<BranchSummary> {
    return this.directory.createBranch(input);
  }
  updateBranch(branchId: string, patch: { name?: string; description?: string | null; isActive?: boolean; managerId?: string | null }): Promise<BranchSummary> {
    return this.directory.updateBranch(branchId, patch);
  }
  listCustomers(filters: { branchFilter: string[] | null; customerType?: string; search?: string; userId?: string }): Promise<CustomerDirectoryItem[]> {
    return this.directory.listCustomers(filters);
  }
  updateCustomer(customerId: string, patch: { fullName?: string; location?: string; accountStatus?: string }): Promise<CustomerDirectoryItem> {
    return this.directory.updateCustomer(customerId, patch);
  }
  listWorkers(filters: { branchFilter: string[] | null; verificationStatus?: string; search?: string; workerProfileId?: string }): Promise<WorkerDirectoryItem[]> {
    return this.directory.listWorkers(filters);
  }
  updateWorker(workerProfileId: string, action: 'suspend' | 'reactivate' | 'assign_branch', branchId?: string): Promise<WorkerDirectoryItem> {
    return this.directory.updateWorker(workerProfileId, action, branchId);
  }
  listVerifications(filters: { branchFilter: string[] | null; status?: string }): Promise<VerificationQueueItem[]> {
    return this.directory.listVerifications(filters);
  }
  getVerificationById(verificationId: string): Promise<VerificationQueueItem | null> {
    return this.directory.getVerificationById(verificationId);
  }
  decideVerification(input: { verificationId: string; adminUserId: string; decision: 'Approved' | 'Rejected'; reviewNotes: string }): Promise<VerificationQueueItem> {
    return this.directory.decideVerification(input);
  }
  createVerificationSignedUrl(fileUrlOrPath: string): Promise<string> {
    return this.directory.createVerificationSignedUrl(fileUrlOrPath);
  }
  listBookings(filters: { branchFilter: string[] | null; status?: string; bookingId?: string }): Promise<BookingListItem[]> {
    return this.bookings.listBookings(filters);
  }
  updateBooking(bookingId: string, patch: { action: 'assign_worker' | 'reschedule' | 'cancel'; workerProfileId?: string; scheduledAt?: string; reason: string; actorUserId: string }): Promise<BookingListItem> {
    return this.bookings.updateBooking(bookingId, patch);
  }
  listProjects(branchFilter: string[] | null): Promise<ProjectSummaryItem[]> {
    return this.projects.listProjects(branchFilter);
  }
  async updateProjectTaskStatus(input: { taskId: string; status: string; revisionNotes?: string }): Promise<void> {
    const { error } = await this.db
      .from('tasks')
      .update({
        status: input.status,
        ...(input.revisionNotes !== undefined ? { revision_notes: input.revisionNotes } : {}),
        updated_at: new Date().toISOString(),
      })
      .eq('task_id', input.taskId);
    if (error) throw new Error(error.message);
  }
  async listNotifications(limit = 50): Promise<AdminNotificationRecord[]> {
    const { data, error } = await this.db
      .from('notifications')
      .select('notification_id, user_id, title, body, type, is_read, created_at')
      .order('created_at', { ascending: false })
      .limit(limit);
    if (error) throw new Error(error.message);
    return (data ?? []).map((n) => ({
      id: String(n.notification_id),
      user_id: String(n.user_id),
      title: String(n.title),
      body: String(n.body),
      category: String(n.type ?? 'system'),
      is_read: Boolean(n.is_read),
      created_at: String(n.created_at),
    }));
  }
  async sendBroadcastNotification(input: {
    targetMode: 'all' | 'role' | 'user';
    targetRole?: 'Customer' | 'Worker' | 'Business Client';
    targetUserId?: string;
    title: string;
    body: string;
    category: string;
    actionRoute?: string;
  }): Promise<{ sentCount: number }> {
    let targetIds: string[] = [];
    if (input.targetMode === 'user' && input.targetUserId) {
      targetIds = [input.targetUserId];
    } else if (input.targetMode === 'role' && input.targetRole) {
      if (input.targetRole === 'Worker') {
        targetIds = await readAllUserIds((from, to) =>
          this.db.from('worker_profiles').select('user_id').or(REAL_SPECIALIST_FILTER).order('user_id').range(from, to));
      } else {
        const typeFilter = input.targetRole === 'Business Client' ? ['Business Client', 'Organization'] : ['Individual'];
        targetIds = await readAllUserIds((from, to) =>
          this.db.from('customer_profiles').select('user_id').in('customer_type', typeFilter).order('user_id').range(from, to));
      }
    } else {
      targetIds = await readAllUserIds((from, to) =>
        this.db.from('users').select('user_id').order('user_id').range(from, to));
    }

    const uniqueIds = Array.from(new Set(targetIds.filter(Boolean)));
    if (uniqueIds.length === 0) return { sentCount: 0 };

    const rows = uniqueIds.map((uid) => ({
      user_id: uid,
      title: input.title,
      body: input.body,
      type: input.category,
      is_read: false,
    }));
    for (let i = 0; i < rows.length; i += 500) {
      const { error } = await this.db.from('notifications').insert(rows.slice(i, i + 500));
      if (error) throw new Error(`Sent to ${i} of ${rows.length} accounts, then failed: ${error.message}`);
    }

    try {
      for (let i = 0; i < uniqueIds.length; i += 500) {
        await this.db.from('user_notifications').insert(
          uniqueIds.slice(i, i + 500).map((uid) => ({
            user_id: uid,
            title: input.title,
            body: input.body,
            category: input.category,
            action_route: input.actionRoute ?? null,
            is_read: false,
          }))
        );
      }
    } catch {
      // Optional table on partial migrations
    }

    return { sentCount: uniqueIds.length };
  }
  assembleProjectTeam(input: {
    projectId: string;
    teamName: string;
    actorUserId?: string;
    expectedPoolBdt?: number;
    members: Array<{
      workerProfileId: string;
      roleInTeam: string;
      isTeamLeader: boolean;
      allocationType?: 'PERCENTAGE' | 'FIXED_AMOUNT';
      allocationValue?: number;
    }>;
    initialTasks: Array<{ title: string; description?: string; priority: 'Low' | 'Medium' | 'High'; deadline?: string; assignedWorkerProfileId?: string }>;
  }): Promise<ProjectSummaryItem> {
    return this.projects.assembleProjectTeam(input);
  }
  listDisputes(filters: { branchFilter: string[] | null; status?: string }): Promise<DisputeItem[]> {
    return this.disputes.listDisputes(filters);
  }
  resolveDispute(input: {
    disputeId: string;
    adminUserId: string;
    status: 'Resolved' | 'Dismissed';
    resolution: string;
    noteType: 'Internal' | 'Decision' | 'RefundRecommendation';
    recommendedRefundAmount?: number;
  }): Promise<DisputeItem> {
    return this.disputes.resolveDispute(input);
  }
  getServiceTaxonomy(): Promise<ServiceTaxonomyItem> {
    return this.serviceCatalog.getServiceTaxonomy();
  }
  mutateServiceTaxonomy(input: Record<string, unknown>): Promise<void> {
    return this.serviceCatalog.mutateServiceTaxonomy(input);
  }

  // Finance & Reconciliation
  getFinanceSnapshot(
    branchFilter: string[] | null,
    archiveFilter?: FinanceRequestArchiveFilter
  ): Promise<FinanceLedgerSnapshot> {
    return this.financeLedger.getFinanceSnapshot(branchFilter, archiveFilter);
  }
  getFinanceRequestArchiveTarget(
    requestType: FinanceRequestArchiveType,
    entityId: string
  ): Promise<FinanceRequestArchiveTarget | null> {
    return this.financeLedger.getFinanceRequestArchiveTarget(requestType, entityId);
  }
  archiveFinanceRequest(input: Parameters<AdminRepository['archiveFinanceRequest']>[0]) {
    return this.financeLedger.archiveFinanceRequest(input);
  }
  getRefundAuthorizationTarget(refundId: string) {
    return this.financeLedger.getRefundAuthorizationTarget(refundId);
  }
  getPaymentAuthorizationTarget(paymentId: string) {
    return this.financeLedger.getPaymentAuthorizationTarget(paymentId);
  }
  getApprovalRequestById(approvalId: string) {
    return this.financeApprovals.getApprovalRequestById(approvalId);
  }
  createApprovalRequest(input: {
    actionType: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE' | 'SYSTEM_CONFIG';
    entityType: string;
    entityId: string;
    branchId: string | null;
    payload: Record<string, unknown>;
    idempotencyKey: string;
    makerUserId: string;
    makerReason: string;
  }) {
    return this.financeApprovals.createApprovalRequest(input);
  }
  decideApprovalRequest(input: { approvalId: string; checkerUserId: string; decision: 'Approved' | 'Rejected'; checkerNotes: string }) {
    return this.financeApprovals.decideApprovalRequest(input);
  }
  reconcileApprovedRefund(refundId: string) {
    return this.financeRefunds.reconcileApprovedRefund(refundId);
  }
  settlePayoutRequest(input: { payoutId: string; actorUserId: string; gatewayPayoutRef: string; notes?: string }) {
    return this.financePayouts.settlePayoutRequest(input);
  }
  listCashCommissionDues(branchFilter: string[] | null) {
    return this.financePayouts.listCashCommissionDues(branchFilter);
  }
  recordCashCommissionReceipt(input: { workerProfileId: string; amount: number; method: string; reference: string; actorUserId: string }) {
    return this.financePayouts.recordCashCommissionReceipt(input);
  }
  runReconciliation(
    actorUserId: string,
    options?: { periodStart?: string; periodEnd?: string; branchFilter?: string[] | null }
  ) {
    return this.financeLedger.runReconciliation(actorUserId, options);
  }

  // App Release Management & APK Distribution
  getReleaseSigningPolicy() {
    return this.releases.getReleaseSigningPolicy();
  }
  upsertReleaseSigningPolicy(input: {
    expectedPackageName: string;
    pinnedSigningCertSha256: string | null;
    actorUserId: string;
  }) {
    return this.releases.upsertReleaseSigningPolicy(input);
  }
  createApkUploadSession(input: { fileName: string; channel: AppReleaseChannel }) {
    return this.releases.createApkUploadSession(input);
  }
  uploadApkObjectDirect(input: {
    storagePath: string;
    bytes: Buffer;
    contentType?: string;
  }) {
    return this.releases.uploadApkObjectDirect(input);
  }
  readApkObjectBytes(storagePath: string) {
    return this.releases.readApkObjectBytes(storagePath);
  }
  listReleases(filters?: {
    platform?: AppReleasePlatform;
    channel?: AppReleaseChannel;
    status?: AppReleaseStatus;
  }) {
    return this.releases.listReleases(filters);
  }
  getReleaseById(releaseId: string) {
    return this.releases.getReleaseById(releaseId);
  }
  getCurrentPublishedRelease(params: {
    platform: AppReleasePlatform;
    channel: AppReleaseChannel;
  }) {
    return this.releases.getCurrentPublishedRelease(params);
  }
  createReleaseRecord(input: Parameters<SupabaseReleasesStore['createReleaseRecord']>[0]) {
    return this.releases.createReleaseRecord(input);
  }
  markReleaseValidated(input: Parameters<SupabaseReleasesStore['markReleaseValidated']>[0]) {
    return this.releases.markReleaseValidated(input);
  }
  publishRelease(input: {
    releaseId: string;
    actorUserId: string;
    notifyUsers?: boolean;
  }) {
    return this.releases.publishRelease(input);
  }
  suspendRelease(input: { releaseId: string; actorUserId: string; reason: string }) {
    return this.releases.suspendRelease(input);
  }
  rollbackRelease(input: { targetReleaseId: string; actorUserId: string; reason: string }) {
    return this.releases.rollbackRelease(input);
  }
  archiveRelease(input: { releaseId: string; actorUserId: string }) {
    return this.releases.archiveRelease(input);
  }
  deleteDraftRelease(input: { releaseId: string; actorUserId: string }) {
    return this.releases.deleteDraftRelease(input);
  }
  createPublishedApkSignedUrl(storagePath: string, fileName?: string) {
    return this.releaseTelemetry.createPublishedApkSignedUrl(storagePath, fileName);
  }
  recordReleaseTelemetryEvent(input: {
    releaseId?: string | null;
    platform: AppReleasePlatform;
    channel: AppReleaseChannel;
    installedBuild?: number | null;
    installedVersion?: string | null;
    targetBuild?: number | null;
    eventType: ReleaseTelemetryEventType;
    deviceFingerprintHash?: string | null;
    androidApiLevel?: number | null;
    userId?: string | null;
    metadata?: Record<string, unknown>;
  }) {
    return this.releaseTelemetry.recordReleaseTelemetryEvent(input);
  }
  getReleaseAnalytics(filters?: {
    platform?: AppReleasePlatform;
    channel?: AppReleaseChannel;
  }) {
    return this.releaseTelemetry.getReleaseAnalytics(filters);
  }

  // Support Ticketing & Inquiries
  listSupportTickets(filters: Parameters<SupabaseSupportStore['listSupportTickets']>[0]) {
    return this.support.listSupportTickets(filters);
  }
  mutateSupportTicket(input: Parameters<SupabaseSupportStore['mutateSupportTicket']>[0]) {
    return this.support.mutateSupportTicket(input);
  }
  listContactInquiries(filters: Parameters<SupabaseSupportStore['listContactInquiries']>[0]) {
    return this.support.listContactInquiries(filters);
  }
  updateContactInquiryStatus(
    inquiryId: string,
    status: string,
    branchFilter?: string[] | null
  ) {
    return this.support.updateContactInquiryStatus(inquiryId, status, branchFilter);
  }

  // HR & Internal Staff
  getHrOverview() {
    return this.hr.getHrOverview();
  }
  createDepartment(input: Parameters<SupabaseHrStore['createDepartment']>[0]) {
    return this.hr.createDepartment(input);
  }
  createJobPosting(input: Parameters<SupabaseHrStore['createJobPosting']>[0]) {
    return this.hr.createJobPosting(input);
  }
  updateJobApplicationStage(input: Parameters<SupabaseHrStore['updateJobApplicationStage']>[0]) {
    return this.hr.updateJobApplicationStage(input);
  }
  revokeStaffInvitation(invitationId: string) {
    return this.hr.revokeStaffInvitation(invitationId);
  }
  createStaffInvitation(input: Parameters<SupabaseHrStore['createStaffInvitation']>[0]) {
    return this.hr.createStaffInvitation(input);
  }
  replaceStaffPermissions(input: Parameters<SupabaseHrStore['replaceStaffPermissions']>[0]) {
    return this.hr.replaceStaffPermissions(input);
  }
  decideLeaveRequest(input: Parameters<SupabaseHrStore['decideLeaveRequest']>[0]) {
    return this.hr.decideLeaveRequest(input);
  }
  offboardStaff(input: Parameters<SupabaseHrStore['offboardStaff']>[0]) {
    return this.hr.offboardStaff(input);
  }
}
