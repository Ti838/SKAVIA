import type {
  AdminRoleName,
  AdminWorkspaceKey,
  AdminSessionContext,
  AppReleaseChannel,
  AppReleasePlatform,
  AppReleaseStatus,
  BranchSummary,
  EmployeeCategory,
  InvitableAdminRole,
  InvitationDeliveryStatus,
  InvitationStatus,
  PermissionKey,
  PermissionOverrideRecord,
  StaffPermissionKey,
  ReleaseTelemetryEventType,
} from '@/lib/contracts';
import type {
  AppReleaseAnalyticsDto,
  AppReleaseDto,
  ReleaseSigningPolicyDto,
} from '@/lib/types';
import type {
  AdminAccountRecord,
  AdminInvitationRecord,
  AdminLoginEventRecord,
  AdminNotificationRecord,
  AdminPasskeyRecord,
  AdminSessionRecord,
  AuditLogEntry,
  AuditWriteInput,
  BookingListItem,
  ContactInquiryItem,
  CustomerDirectoryItem,
  DashboardMetrics,
  DepartmentItem,
  DisputeItem,
  FinanceLedgerSnapshot,
  FinanceRequestArchiveFilter,
  FinanceRequestArchiveTarget,
  FinanceRequestArchiveType,
  HrOverviewSnapshot,
  JobApplicationItem,
  JobPostingItem,
  LegalPolicyRecord,
  LoginEventOutcome,
  ProjectSummaryItem,
  SecurityIncidentItem,
  ServiceTaxonomyItem,
  StaffInvitationItem,
  StaffLeaveItem,
  StaffProfileItem,
  SupportTicketItem,
  UserIdentityRecord,
  VerificationQueueItem,
  WebAuthnChallengeRecord,
  WorkerDirectoryItem,
} from './records';
import type { DeskConversationDto } from '@/lib/types/company-desk';
import type { DeskReplyResult, DeskThread } from './stores/company-desk-store';

export * from './records';

export interface AdminRepository {
  // Company desk chats ("Talk to SKAVIA Company"); see company-desk-store.ts.
  listDeskConversations(): Promise<DeskConversationDto[]>;
  getDeskThread(conversationId: string): Promise<DeskThread | null>;
  markDeskThreadRead(conversationId: string): Promise<boolean>;
  sendDeskReply(input: {
    conversationId: string;
    messageId: string;
    text: string;
  }): Promise<DeskReplyResult>;
  listLegalPolicies(): Promise<LegalPolicyRecord[]>;
  createLegalPolicy(input: {
    policyCode: string;
    version: string;
    languageCode: string;
    audience: string;
    jurisdiction: string;
    title: string;
    summary: string;
    bodyMarkdown: string;
    isMandatory: boolean;
    requiresReacceptance: boolean;
    actorUserId: string;
  }): Promise<LegalPolicyRecord>;
  updateLegalPolicyDraft(input: {
    policyDocumentId: string;
    policyCode: string;
    version: string;
    languageCode: string;
    audience: string;
    jurisdiction: string;
    title: string;
    summary: string;
    bodyMarkdown: string;
    isMandatory: boolean;
    requiresReacceptance: boolean;
  }): Promise<LegalPolicyRecord>;
  transitionLegalPolicy(input: {
    policyDocumentId: string;
    action: 'submit_for_review' | 'return_to_draft' | 'approve' | 'publish' | 'retire';
    actorUserId: string;
    legalReviewReference?: string;
    effectiveAt?: string;
  }): Promise<LegalPolicyRecord>;

  // Auth & Session
  resolveAdminIdentity(userId: string): Promise<{
    user: UserIdentityRecord;
    roles: AdminRoleName[];
    isPrimarySuperAdmin: boolean;
    loginUsername: string | null;
    rolePermissions: PermissionKey[];
    branchScoped: boolean;
    assignedBranches: BranchSummary[];
    assignedWorkspaces: AdminWorkspaceKey[];
    defaultWorkspace: AdminWorkspaceKey | null;
    overrides: PermissionOverrideRecord[];
    permissionVersion: number;
    mfaEnforced: boolean;
    lastLoginAt: string | null;
    lastLoginIp: string | null;
    passkeyCount: number;
  } | null>;
  lookupPrimarySuperAdminByUsername(username: string): Promise<{
    userId: string;
    email: string;
    loginUsername: string;
  } | null>;
  recordLoginEvent(event: {
    userId: string | null;
    email: string | null;
    surface?: string | null;
    outcome: LoginEventOutcome;
    mfaMethod?: string | null;
    ipAddress?: string | null;
    userAgent?: string | null;
    failureReason?: string | null;
  }): Promise<void>;
  listLoginEvents(limit?: number): Promise<AdminLoginEventRecord[]>;
  checkAndRegisterDevice(input: {
    userId: string;
    fingerprint: string;
    deviceLabel: string;
    ipAddress: string;
  }): Promise<{ isNewDevice: boolean }>;
  createAdminSession(input: {
    userId: string;
    deviceLabel?: string;
    ipAddress?: string | null;
    permissionVersion: number;
    stepUpExpiresAt: string | null;
    expiresAt: string;
  }): Promise<AdminSessionRecord>;
  getAdminSession(sessionId: string): Promise<AdminSessionRecord | null>;
  refreshSessionStepUp(sessionId: string, stepUpExpiresAt: string): Promise<void>;
  revokeSession(sessionId: string, revokedBy: string): Promise<void>;
  listSessions(userId?: string): Promise<AdminSessionRecord[]>;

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
  }): Promise<AdminInvitationRecord>;
  listAdminInvitations(invitedBy?: string, archivedOnly?: boolean): Promise<AdminInvitationRecord[]>;
  archiveAdminInvitation(input: {
    invitationId: string;
    actorUserId: string;
    archived: boolean;
    expectedStatus: InvitationStatus;
  }): Promise<AdminInvitationRecord | null>;
  getInvitationById(invitationId: string): Promise<AdminInvitationRecord | null>;
  getInvitationByTokenHash(tokenHash: string): Promise<AdminInvitationRecord | null>;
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
  ): Promise<AdminInvitationRecord>;
  claimInvitationForSetup(invitationId: string): Promise<boolean>;
  activateInvitedAdmin(input: {
    invitationId: string;
    userId: string;
    email: string;
    fullName: string;
    status: 'PendingApproval' | 'Active';
  }): Promise<void>;

  // WebAuthn / Passkeys & Recovery Codes
  createWebAuthnChallenge(input: {
    userId: string | null;
    invitationId?: string | null;
    challenge: string;
    purpose: 'register' | 'authenticate' | 'step_up' | 'invite_activate';
    expiresAt: string;
  }): Promise<WebAuthnChallengeRecord>;
  consumeWebAuthnChallenge(
    challengeId: string,
    purpose: 'register' | 'authenticate' | 'step_up' | 'invite_activate'
  ): Promise<WebAuthnChallengeRecord | null>;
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
  }): Promise<AdminPasskeyRecord>;
  listPasskeysForUser(userId: string): Promise<AdminPasskeyRecord[]>;
  listAllPasskeys(): Promise<AdminPasskeyRecord[]>;
  getPasskeyById(credentialId: string): Promise<AdminPasskeyRecord | null>;
  touchPasskeyUsage(credentialId: string, newCounter: number): Promise<void>;
  revokePasskey(credentialId: string, revokedBy: string): Promise<void>;
  setRecoveryCodeHashes(userId: string, hashes: string[]): Promise<void>;
  getRecoveryCodeHashes(userId: string): Promise<{ hashes: string[]; generatedAt: string | null }>;

  // Audit
  writeAuditLog(entry: AuditWriteInput): Promise<void>;
  listAuditLogs(filters: { action?: string; userId?: string; limit?: number; since?: string }): Promise<AuditLogEntry[]>;

  // Dashboard & Search
  getDashboardMetrics(branchFilter: string[] | null): Promise<DashboardMetrics>;
  globalSearch(query: string, branchFilter: string[] | null): Promise<
    Array<{ type: 'customer' | 'worker' | 'booking' | 'branch'; id: string; title: string; subtitle: string; href: string }>
  >;

  // Branches
  listBranches(branchFilter: string[] | null): Promise<BranchSummary[]>;
  createBranch(input: { name: string; code: string; description?: string; managerId?: string | null }): Promise<BranchSummary>;
  updateBranch(branchId: string, patch: { name?: string; description?: string | null; isActive?: boolean; managerId?: string | null }): Promise<BranchSummary>;

  // Customers & Workers
  listCustomers(filters: { branchFilter: string[] | null; customerType?: string; search?: string; userId?: string }): Promise<CustomerDirectoryItem[]>;
  updateCustomer(customerId: string, patch: { fullName?: string; location?: string; accountStatus?: string }): Promise<CustomerDirectoryItem>;
  listWorkers(filters: { branchFilter: string[] | null; verificationStatus?: string; search?: string; workerProfileId?: string }): Promise<WorkerDirectoryItem[]>;
  updateWorker(workerProfileId: string, action: 'suspend' | 'reactivate' | 'assign_branch', branchId?: string): Promise<WorkerDirectoryItem>;

  // Verifications
  listVerifications(filters: { branchFilter: string[] | null; status?: string }): Promise<VerificationQueueItem[]>;
  getVerificationById(verificationId: string): Promise<VerificationQueueItem | null>;
  decideVerification(input: { verificationId: string; adminUserId: string; decision: 'Approved' | 'Rejected'; reviewNotes: string }): Promise<VerificationQueueItem>;
  createVerificationSignedUrl(fileUrlOrPath: string): Promise<string>;

  // Bookings & Turnkey Teams
  listBookings(filters: { branchFilter: string[] | null; status?: string; bookingId?: string }): Promise<BookingListItem[]>;
  updateBooking(bookingId: string, patch: { action: 'assign_worker' | 'reschedule' | 'cancel'; workerProfileId?: string; scheduledAt?: string; reason: string; actorUserId: string }): Promise<BookingListItem>;
  listProjects(branchFilter: string[] | null): Promise<ProjectSummaryItem[]>;
  updateProjectTaskStatus(input: { taskId: string; status: string; revisionNotes?: string }): Promise<void>;
  listNotifications(limit?: number): Promise<AdminNotificationRecord[]>;
  sendBroadcastNotification(input: {
    targetMode: 'all' | 'role' | 'user';
    targetRole?: 'Customer' | 'Worker' | 'Business Client';
    targetUserId?: string;
    title: string;
    body: string;
    category: string;
    actionRoute?: string;
  }): Promise<{ sentCount: number }>;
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
  }): Promise<ProjectSummaryItem>;

  // HR, Recruitment, Staff & Departments
  getHrOverview(): Promise<HrOverviewSnapshot>;
  createDepartment(input: { code: string; name: string; description?: string }): Promise<DepartmentItem>;
  createJobPosting(input: {
    departmentId?: string | null;
    branchId?: string | null;
    title: string;
    employmentType: 'FullTime' | 'PartTime' | 'Contract' | 'Intern';
    location: string;
    description: string;
    requirements?: string;
    status: 'Draft' | 'Published' | 'Closed';
    createdBy: string;
  }): Promise<JobPostingItem>;
  updateJobApplicationStage(input: {
    applicationId: string;
    stage: 'Applied' | 'Shortlisted' | 'Interview' | 'Offered' | 'Hired' | 'Rejected';
    reviewNotes?: string;
    actorUserId: string;
  }): Promise<JobApplicationItem>;
  revokeStaffInvitation(invitationId: string): Promise<boolean>;
  createStaffInvitation(input: {
    applicationId?: string | null;
    fullName: string;
    email: string;
    departmentId?: string | null;
    branchId?: string | null;
    designation: string;
    employeeCategory: EmployeeCategory;
    permissionKeys: StaffPermissionKey[];
    staffRole: 'Staff' | 'HR Manager' | 'Support Agent' | 'Finance Officer' | 'Operations Coordinator' | 'Team Leader';
    employmentType: 'FullTime' | 'PartTime' | 'Contract' | 'Intern';
    expiresInHours: number;
    invitedBy: string;
    invitedByName: string;
    activationOrigin: string;
  }): Promise<{ invitation: StaffInvitationItem; emailStatus: string; manualActivationUrl?: string }>;
  replaceStaffPermissions(input: {
    staffId: string;
    permissionKeys: StaffPermissionKey[];
    actorUserId: string;
    reason: string;
  }): Promise<void>;
  decideLeaveRequest(input: {
    leaveId: string;
    status: 'Approved' | 'Rejected';
    decisionNotes?: string;
    actorUserId: string;
  }): Promise<StaffLeaveItem>;
  offboardStaff(input: { staffId: string; reason: string; actorUserId: string }): Promise<StaffProfileItem>;

  // Disputes & Support Desk
  listDisputes(filters: { branchFilter: string[] | null; status?: string }): Promise<DisputeItem[]>;
  resolveDispute(input: {
    disputeId: string;
    adminUserId: string;
    status: 'Resolved' | 'Dismissed';
    resolution: string;
    noteType: 'Internal' | 'Decision' | 'RefundRecommendation';
    recommendedRefundAmount?: number;
  }): Promise<DisputeItem>;
  listSupportTickets(filters: {
    branchFilter: string[] | null;
    status?: string;
    priority?: string;
    requesterRole?: string;
    search?: string;
    archivedOnly?: boolean;
  }): Promise<SupportTicketItem[]>;
  mutateSupportTicket(input: {
    ticketId: string;
    actorUserId: string;
    status?: 'OPEN' | 'ASSIGNED' | 'IN_PROGRESS' | 'WAITING_FOR_USER' | 'RESOLVED' | 'CLOSED';
    priority?: 'Low' | 'Medium' | 'High' | 'Urgent';
    assignedTo?: string | null;
    escalate?: boolean;
    replyBody?: string;
    isInternalNote?: boolean;
    archive?: boolean;
  }): Promise<SupportTicketItem>;
  listContactInquiries(filters: { branchFilter?: string[] | null; status?: string }): Promise<ContactInquiryItem[]>;
  updateContactInquiryStatus(
    inquiryId: string,
    status: string,
    branchFilter?: string[] | null
  ): Promise<ContactInquiryItem | null>;

  // Services & Finance
  getServiceTaxonomy(): Promise<ServiceTaxonomyItem>;
  mutateServiceTaxonomy(input: Record<string, unknown>): Promise<void>;
  getFinanceSnapshot(
    branchFilter: string[] | null,
    archiveFilter?: FinanceRequestArchiveFilter
  ): Promise<FinanceLedgerSnapshot>;
  getFinanceRequestArchiveTarget(
    requestType: FinanceRequestArchiveType,
    entityId: string
  ): Promise<FinanceRequestArchiveTarget | null>;
  archiveFinanceRequest(input: {
    requestType: FinanceRequestArchiveType;
    entityId: string;
    actorUserId: string;
    archived: boolean;
    expectedStatus: string;
  }): Promise<boolean>;
  getRefundAuthorizationTarget(refundId: string): Promise<{ branchId: string | null } | null>;
  getPaymentAuthorizationTarget(paymentId: string): Promise<{ branchId: string | null } | null>;
  getApprovalRequestById(approvalId: string): Promise<FinanceLedgerSnapshot['approvals'][number] | null>;
  createApprovalRequest(input: {
    actionType: 'PAYOUT_APPROVAL' | 'REFUND_APPROVAL' | 'COMMISSION_CHANGE' | 'SYSTEM_CONFIG';
    entityType: string;
    entityId: string;
    branchId: string | null;
    payload: Record<string, unknown>;
    idempotencyKey: string;
    makerUserId: string;
    makerReason: string;
  }): Promise<{ approval_id: string; status: string }>;
  decideApprovalRequest(input: {
    approvalId: string;
    checkerUserId: string;
    decision: 'Approved' | 'Rejected';
    checkerNotes: string;
  }): Promise<{ approval_id: string; status: string; executionDetail?: string }>;
  reconcileApprovedRefund(refundId: string): Promise<string>;
  settlePayoutRequest(input: {
    payoutId: string;
    actorUserId: string;
    gatewayPayoutRef: string;
    notes?: string;
  }): Promise<{ payout_id: string; status: string; gateway_payout_ref: string; settled_earnings_count: number }>;
  listCashCommissionDues(branchFilter: string[] | null): Promise<import('@/lib/contracts').CashCommissionDue[]>;
  recordCashCommissionReceipt(input: {
    workerProfileId: string;
    amount: number;
    method: string;
    reference: string;
    actorUserId: string;
  }): Promise<{ ledger_id: string; already_recorded: boolean; amount: number; outstanding: number }>;
  runReconciliation(
    actorUserId: string,
    options?: { periodStart?: string; periodEnd?: string; branchFilter?: string[] | null }
  ): Promise<{ run_id: string; status: string; variance_amount: number }>;

  // Admin IAM & Security
  listAdmins(): Promise<AdminAccountRecord[]>;
  provisionAdmin(input: { userId: string; email: string; fullName: string; roleName: AdminRoleName; branchIds: string[]; actorUserId: string }): Promise<AdminAccountRecord>;
  updateAdminPermissions(targetUserId: string, input: Record<string, unknown>, actorUserId: string): Promise<AdminAccountRecord>;
  listIncidents(): Promise<SecurityIncidentItem[]>;
  createIncident(input: { title: string; severity: string; summary: string; affectedUserId?: string; branchId?: string }): Promise<SecurityIncidentItem>;
  updateIncident(input: { incidentId: string; status: string }): Promise<SecurityIncidentItem>;
  getSystemSettings(): Promise<Array<{ setting_key: string; setting_value: unknown; description: string | null; updated_at: string }>>;
  upsertSystemSetting(key: string, value: unknown, actorUserId: string): Promise<void>;
  listBackupLogs(): Promise<Array<{ verification_id: string; environment: string; restore_target: string; status: string; verified_at: string; rpo_minutes: number | null; rto_minutes: number | null }>>;

  // App Release Management & APK Distribution
  getReleaseSigningPolicy(): Promise<ReleaseSigningPolicyDto>;
  upsertReleaseSigningPolicy(input: {
    expectedPackageName: string;
    pinnedSigningCertSha256: string | null;
    actorUserId: string;
  }): Promise<ReleaseSigningPolicyDto>;
  createApkUploadSession(input: {
    fileName: string;
    channel: AppReleaseChannel;
  }): Promise<{
    storagePath: string;
    signedUploadUrl: string;
    token: string;
    bucket: string;
  }>;
  uploadApkObjectDirect(input: {
    storagePath: string;
    bytes: Buffer;
    contentType?: string;
  }): Promise<void>;
  readApkObjectBytes(storagePath: string): Promise<Buffer>;
  listReleases(filters?: {
    platform?: AppReleasePlatform;
    channel?: AppReleaseChannel;
    status?: AppReleaseStatus;
  }): Promise<AppReleaseDto[]>;
  getReleaseById(releaseId: string): Promise<AppReleaseDto | null>;
  getCurrentPublishedRelease(params: {
    platform: AppReleasePlatform;
    channel: AppReleaseChannel;
  }): Promise<AppReleaseDto | null>;
  createReleaseRecord(input: {
    platform: AppReleasePlatform;
    channel: AppReleaseChannel;
    packageName: string;
    versionName: string;
    buildNumber: number;
    minSupportedBuild: number;
    minSdkVersion: number | null;
    targetSdkVersion: number | null;
    releaseNotes: string;
    isMandatory: boolean;
    notifyUsers: boolean;
    status: AppReleaseStatus;
    storagePath: string;
    fileName: string;
    fileSizeBytes: number;
    sha256Checksum: string;
    signingCertSha256: string;
    signingSchemes: string[];
    arch?: string | null;
    installerType?: string | null;
    actorUserId: string;
  }): Promise<AppReleaseDto>;
  markReleaseValidated(input: {
    releaseId: string;
    packageName: string;
    versionName: string;
    buildNumber: number;
    minSdkVersion: number | null;
    targetSdkVersion: number | null;
    fileSizeBytes: number;
    sha256Checksum: string;
    signingCertSha256: string;
    signingSchemes: string[];
    actorUserId: string;
  }): Promise<AppReleaseDto>;
  publishRelease(input: {
    releaseId: string;
    actorUserId: string;
    notifyUsers?: boolean;
  }): Promise<{ release: AppReleaseDto; notifiedUsersCount: number }>;
  suspendRelease(input: {
    releaseId: string;
    actorUserId: string;
    reason: string;
  }): Promise<AppReleaseDto>;
  rollbackRelease(input: {
    targetReleaseId: string;
    actorUserId: string;
    reason: string;
  }): Promise<{ activeRelease: AppReleaseDto; suspendedReleaseId: string | null }>;
  archiveRelease(input: {
    releaseId: string;
    actorUserId: string;
  }): Promise<AppReleaseDto>;
  deleteDraftRelease(input: {
    releaseId: string;
    actorUserId: string;
  }): Promise<void>;
  createPublishedApkSignedUrl(storagePath: string, fileName?: string): Promise<string>;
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
  }): Promise<void>;
  getReleaseAnalytics(filters?: {
    platform?: AppReleasePlatform;
    channel?: AppReleaseChannel;
  }): Promise<AppReleaseAnalyticsDto>;
}

export type AdminSessionWithPermissions = AdminSessionContext;
