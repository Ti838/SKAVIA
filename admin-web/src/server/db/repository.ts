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

export interface UserIdentityRecord {
  user_id: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  status: string;
  account_status: string | null;
  verification_status: string | null;
  active_mode: string;
  location: string | null;
  created_at: string;
}

export interface AdminAccountRecord extends UserIdentityRecord {
  roles: AdminRoleName[];
  isPrimarySuperAdmin: boolean;
  loginUsername: string | null;
  assignedBranches: BranchSummary[];
  assignedWorkspaces: AdminWorkspaceKey[];
  defaultWorkspace: AdminWorkspaceKey | null;
  permissionVersion: number;
  mfaEnforced: boolean;
  passkeyEnrolled: boolean;
  lastLoginAt: string | null;
  lastLoginIp: string | null;
  overrides: PermissionOverrideRecord[];
}

export interface AdminInvitationRecord {
  invitation_id: string;
  full_name: string;
  email: string;
  role_name: InvitableAdminRole;
  assigned_branch_ids: string[];
  assigned_workspace_keys: AdminWorkspaceKey[];
  default_workspace_key: AdminWorkspaceKey;
  assigned_branch_names: string[];
  permission_profile: Array<{ permissionKey: PermissionKey; effect: 'ALLOW' | 'DENY' }>;
  note: string | null;
  token_hash: string;
  status: InvitationStatus;
  delivery_status: InvitationDeliveryStatus;
  delivery_error: string | null;
  require_approval: boolean;
  invited_by: string;
  approved_by: string | null;
  activated_user_id: string | null;
  expires_at: string;
  sent_at: string | null;
  opened_at: string | null;
  setup_started_at: string | null;
  approved_at: string | null;
  activated_at: string | null;
  revoked_at: string | null;
  archived_at: string | null;
  archived_by: string | null;
  created_at: string;
}

export interface AdminPasskeyRecord {
  credential_id: string;
  user_id: string;
  friendly_name: string;
  public_key: string;
  counter: number;
  transports: string[];
  device_type: string;
  backed_up: boolean;
  aaguid: string | null;
  last_used_at: string | null;
  revoked_at: string | null;
  created_at: string;
}

export interface WebAuthnChallengeRecord {
  challenge_id: string;
  user_id: string | null;
  invitation_id: string | null;
  challenge: string;
  purpose: 'register' | 'authenticate' | 'step_up' | 'invite_activate';
  expires_at: string;
  consumed_at: string | null;
}

export type LoginEventOutcome =
  | 'Success'
  | 'Blocked_NoAdminRole'
  | 'Blocked_NoMFA'
  | 'Blocked_Suspended'
  | 'Blocked_WrongSurface'
  | 'Blocked_PendingApproval'
  | 'Passkey_Success'
  | 'Passkey_Failed'
  | 'RecoveryCode_Used'
  | 'New_Device_Detected'
  | 'Invite_Activated'
  | 'Failed';

export interface AdminLoginEventRecord {
  event_id: string;
  user_id: string | null;
  email: string | null;
  surface: string | null;
  outcome: string;
  mfa_method: string | null;
  ip_address: string | null;
  user_agent: string | null;
  failure_reason: string | null;
  created_at: string;
}

export interface AdminSessionRecord {
  session_id: string;
  user_id: string;
  app_scope: string;
  ip_address: string | null;
  device_label: string | null;
  permission_version_snapshot: number;
  step_up_expires_at: string | null;
  is_revoked?: boolean;
  revoked_at: string | null;
  revoked_by: string | null;
  created_at: string;
  expires_at: string;
}

export interface CustomerDirectoryItem {
  user_id: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  status: string;
  account_status: string;
  location: string | null;
  customer_type: 'Individual' | 'Business Client' | 'Organization';
  company_name: string | null;
  trade_license: string | null;
  booking_count: number;
  branch_ids: string[];
  created_at: string;
}

export interface WorkerDirectoryItem {
  worker_profile_id: string;
  user_id: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  branch_id: string | null;
  branch_name: string | null;
  category_id: string | null;
  category_name: string | null;
  title: string;
  location: string;
  expected_rate: number;
  verification_status: string;
  account_status: string;
  rating_average: number;
  total_reviews: number;
  completed_jobs: number;
  is_available: boolean;
  skills: string[];
  created_at: string;
}

export interface VerificationQueueItem {
  verification_id: string;
  worker_profile_id: string;
  worker_user_id: string;
  worker_name: string;
  branch_id: string | null;
  branch_name: string | null;
  document_type: string;
  document_number: string;
  document_file_url: string;
  status: 'Pending' | 'Approved' | 'Rejected';
  reviewed_by: string | null;
  review_notes: string | null;
  reviewed_at: string | null;
  created_at: string;
}

export interface BookingListItem {
  service_request_id: string;
  requirement_id: string | null;
  branch_id: string | null;
  branch_name: string | null;
  client_id: string;
  client_name: string;
  worker_profile_id: string;
  worker_name: string;
  status: string;
  scheduled_at: string | null;
  agreed_price: number;
  service_notes: string | null;
  cancellation_reason: string | null;
  created_at: string;
}

export interface ProjectSummaryItem {
  project_id: string;
  client_id: string;
  client_name: string;
  branch_id: string | null;
  branch_name: string | null;
  title: string;
  description: string | null;
  status: string;
  deadline: string | null;
  total_budget: number;
  teams: Array<{
    team_id: string;
    name: string;
    status: string;
    members: Array<{
      team_member_id: string;
      worker_profile_id: string;
      worker_name: string;
      role_in_team: string;
      is_team_leader: boolean;
      allocation_type?: 'PERCENTAGE' | 'FIXED_AMOUNT';
      allocation_value?: number;
    }>;
  }>;
  tasks: Array<{
    task_id: string;
    title: string;
    status: string;
    priority: string;
    deadline: string | null;
  }>;
}

export interface DisputeItem {
  dispute_id: string;
  complaint_id: string;
  branch_id: string | null;
  branch_name: string | null;
  filed_by: string;
  filed_by_name: string;
  service_request_id: string | null;
  category: string;
  complaint_description: string;
  assigned_admin_id: string | null;
  status: string;
  resolution: string | null;
  resolved_at: string | null;
  created_at: string;
  notes: Array<{
    note_id: string;
    author_id: string;
    note_type: string;
    content: string;
    created_at: string;
  }>;
}

export interface ServiceTaxonomyItem {
  categories: Array<{
    category_id: string;
    branch_id: string | null;
    branch_name: string | null;
    name: string;
    slug: string;
    icon_name: string;
    is_active: boolean;
  }>;
  services: Array<{
    service_id: string;
    category_id: string;
    name: string;
    description: string | null;
    base_price: number;
    is_published: boolean;
    is_price_public: boolean;
  }>;
  skills: Array<{
    skill_id: string;
    category_id: string | null;
    service_id: string | null;
    name: string;
  }>;
}

export interface FinanceLedgerSnapshot {
  summary: {
    completedPaymentsTotal: number;
    skaviaFeeTotal: number;
    workerEarningsTotal: number;
    pendingApprovalsCount: number;
    pendingPayoutsAmount: number;
    pendingRefundsAmount: number;
  };
  payments: Array<{
    payment_id: string;
    branch_id: string | null;
    client_id: string;
    client_name: string;
    total_amount: number;
    skavia_fee: number;
    commission_percent_snapshot: number;
    status: string;
    paid_at: string | null;
    created_at: string;
    gateway_name: string | null;
    gateway_tx_id: string | null;
    invoice_number: string | null;
  }>;
  approvals: Array<{
    approval_id: string;
    action_type: string;
    entity_type: string;
    entity_id: string;
    branch_id: string | null;
    payload: Record<string, unknown>;
    idempotency_key: string;
    status: string;
    maker_user_id: string;
    checker_user_id: string | null;
    maker_reason: string;
    checker_notes: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    decided_at: string | null;
  }>;
  commissionRules: Array<{
    rule_id: string;
    branch_id: string | null;
    category_id: string | null;
    fee_percent: number;
    is_active: boolean;
    effective_from: string;
    approved_by: string | null;
  }>;
  payoutRequests: Array<{
    payout_id: string;
    worker_profile_id: string;
    worker_name: string;
    amount: number;
    channel: string;
    destination_masked: string;
    status: string;
    approval_id: string | null;
    gateway_payout_ref: string | null;
    branch_id: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    processed_at: string | null;
  }>;
  refundRequests: Array<{
    refund_id: string;
    payment_id: string;
    dispute_id: string | null;
    refund_amount: number;
    approved_refund_amount: number | null;
    refund_trans_id: string | null;
    branch_id: string | null;
    reason: string;
    status: string;
    approval_id: string | null;
    gateway_refund_id: string | null;
    archived_at: string | null;
    archived_by: string | null;
    created_at: string;
    refunded_at: string | null;
  }>;
  reconciliationRuns: Array<{
    run_id: string;
    period_start: string;
    period_end: string;
    total_payments: number;
    total_worker_earnings: number;
    total_skavia_fee: number;
    total_refunds: number;
    total_payouts: number;
    variance_amount: number;
    status: string;
    notes: string | null;
    created_at: string;
  }>;
  receipts: Array<{
    receipt_id: string;
    payment_id: string;
    receipt_number: string;
    client_id: string;
    client_name: string;
    amount_bdt: number;
    currency: string;
    payment_method: string;
    gateway_tx_id: string;
    status: string;
    email_delivery_status: string | null;
    paid_at: string;
  }>;
  creditNotes: Array<{
    credit_note_id: string;
    refund_request_id: string;
    payment_id: string;
    credit_note_number: string;
    client_id: string;
    refund_amount: number;
    currency: string;
    gateway_refund_id: string | null;
    reason: string | null;
    issued_at: string;
  }>;
}

export type FinanceRequestArchiveType = 'approval' | 'payout' | 'refund';
export type FinanceRequestArchiveFilter = 'active' | 'archived' | 'all';

export interface FinanceRequestArchiveTarget {
  requestType: FinanceRequestArchiveType;
  entityId: string;
  status: string;
  branchId: string | null;
  actionType: string | null;
  relatedApprovalId: string | null;
  archivedAt: string | null;
}

export interface SupportTicketItem {
  ticket_id: string;
  ticket_number: string;
  requester_id: string;
  requester_name: string;
  requester_email: string | null;
  requester_role: string;
  category: string;
  priority: string;
  subject: string;
  description: string;
  attachment_urls: string[];
  status: string;
  assigned_to: string | null;
  assigned_to_name: string | null;
  branch_id: string | null;
  service_request_id: string | null;
  project_id: string | null;
  escalated_to_admin: boolean;
  first_response_at: string | null;
  resolved_at: string | null;
  closed_at: string | null;
  reopened_count: number;
  archived_at: string | null;
  archived_by: string | null;
  created_at: string;
  updated_at: string;
  messages: Array<{
    message_id: string;
    sender_id: string;
    sender_role: string;
    is_internal_note: boolean;
    body: string;
    attachment_urls: string[];
    created_at: string;
  }>;
}

export interface ContactInquiryItem {
  inquiry_id: string;
  name: string;
  contact: string;
  inquiry_type: string;
  branch_code: string;
  message: string;
  status: string;
  created_at: string;
}

export interface DepartmentItem {
  department_id: string;
  code: string;
  name: string;
  description: string | null;
  head_user_id: string | null;
  is_active: boolean;
  created_at: string;
}

export interface JobPostingItem {
  posting_id: string;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  title: string;
  employment_type: string;
  location: string;
  description: string;
  requirements: string | null;
  status: string;
  created_at: string;
}

export interface JobApplicationItem {
  application_id: string;
  posting_id: string;
  posting_title: string;
  applicant_name: string;
  applicant_email: string;
  applicant_phone: string | null;
  resume_url: string | null;
  cover_note: string | null;
  stage: string;
  review_notes: string | null;
  created_at: string;
}

export interface StaffInvitationItem {
  invitation_id: string;
  application_id: string | null;
  full_name: string;
  email: string;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  designation: string;
  staff_role: string;
  employee_category: string;
  permission_keys: StaffPermissionKey[];
  employment_type: string;
  status: string;
  delivery_status: string;
  delivery_error: string | null;
  expires_at: string;
  sent_at: string | null;
  activated_at: string | null;
  created_at: string;
}

export interface StaffProfileItem {
  staff_id: string;
  user_id: string;
  employee_code: string;
  full_name: string;
  email: string | null;
  phone: string | null;
  department_id: string | null;
  department_name: string | null;
  branch_id: string | null;
  designation: string;
  staff_role: string;
  employee_category: string;
  permission_keys: StaffPermissionKey[];
  employment_type: string;
  employment_status: string;
  joined_at: string;
  terminated_at: string | null;
  termination_reason: string | null;
}

export interface StaffLeaveItem {
  leave_id: string;
  staff_id: string;
  employee_code: string;
  staff_name: string;
  leave_type: string;
  start_date: string;
  end_date: string;
  reason: string;
  status: string;
  decision_notes: string | null;
  created_at: string;
}

export interface HrOverviewSnapshot {
  departments: DepartmentItem[];
  postings: JobPostingItem[];
  applications: JobApplicationItem[];
  invitations: StaffInvitationItem[];
  staff: StaffProfileItem[];
  leaveRequests: StaffLeaveItem[];
  attendance: Array<{
    attendance_id: string;
    staff_id: string;
    employee_code: string;
    staff_name: string;
    work_date: string;
    check_in_at: string;
    check_out_at: string | null;
    status: string;
    notes: string | null;
  }>;
  schedules: Array<{
    schedule_id: string;
    staff_id: string;
    shift_date: string;
    start_time: string;
    end_time: string;
    location: string;
    notes: string | null;
  }>;
  announcements: Array<{
    announcement_id: string;
    title: string;
    body: string;
    department_id: string | null;
    priority: string;
    is_active: boolean;
    created_at: string;
  }>;
}

export interface AuditLogEntry {
  audit_id: string;
  user_id: string | null;
  action: string;
  entity_type: string;
  entity_id: string | null;
  details: Record<string, unknown> | null;
  ip_address: string | null;
  created_at: string;
}

export type LegalPolicyStatus = 'Draft' | 'LegalReview' | 'Approved' | 'Published' | 'Retired';

export interface LegalPolicyRecord {
  policy_document_id: string;
  policy_code: string;
  version: string;
  language_code: string;
  audience: string;
  jurisdiction: string;
  title: string;
  summary: string;
  body_markdown: string;
  content_sha256: string;
  is_mandatory: boolean;
  requires_reacceptance: boolean;
  status: LegalPolicyStatus;
  effective_at: string | null;
  expires_at: string | null;
  created_by: string | null;
  approved_by: string | null;
  approved_at: string | null;
  legal_review_reference: string | null;
  published_by: string | null;
  published_at: string | null;
  retired_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface SecurityIncidentItem {
  incident_id: string;
  title: string;
  severity: string;
  status: string;
  source: string;
  affected_user_id: string | null;
  branch_id: string | null;
  summary: string;
  created_at: string;
  resolved_at: string | null;
}

export interface DashboardMetrics {
  totalCustomers: number;
  totalWorkers: number;
  verifiedWorkers: number;
  pendingVerifications: number;
  activeBookings: number;
  openDisputes: number;
  completedPaymentsVolume: number;
  pendingFinancialApprovals: number;
  openSecurityIncidents: number;
  branchBreakdown: Array<{
    branch_id: string;
    code: string;
    name: string;
    activeBookings: number;
    workersCount: number;
    volumeBdt: number;
  }>;
  recentAuditLogs: AuditLogEntry[];
}

export interface AdminNotificationRecord {
  id: string;
  user_id: string;
  title: string;
  body: string;
  category: string;
  is_read: boolean;
  created_at: string;
}

export interface AuditWriteInput {
  userId: string | null;
  action: string;
  entityType: string;
  entityId?: string | null;
  details?: Record<string, unknown>;
  ipAddress?: string | null;
}

export interface AdminRepository {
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
  listCustomers(filters: { branchFilter: string[] | null; customerType?: string; search?: string }): Promise<CustomerDirectoryItem[]>;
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
  updateBooking(bookingId: string, patch: { action: 'assign_worker' | 'reschedule' | 'cancel' | 'complete'; workerProfileId?: string; scheduledAt?: string; reason: string; actorUserId: string }): Promise<BookingListItem>;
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

