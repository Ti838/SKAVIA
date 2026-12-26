import type {
  AdminRoleName,
  AdminWorkspaceKey,
  BranchSummary,
  InvitableAdminRole,
  InvitationDeliveryStatus,
  InvitationStatus,
  PermissionKey,
  PermissionOverrideRecord,
} from '@/lib/contracts';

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
