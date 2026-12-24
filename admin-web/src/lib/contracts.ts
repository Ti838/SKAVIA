import { z } from 'zod';

export const PORTAL_SURFACES = ['public', 'superadmin', 'admin'] as const;

export type PortalSurface = (typeof PORTAL_SURFACES)[number];

export const ADMIN_ROLE_NAMES = [
  'Super Admin',
  'Company Admin',
  'Branch Manager',
] as const;

export type AdminRoleName = (typeof ADMIN_ROLE_NAMES)[number];

export const INVITABLE_ADMIN_ROLES = ['Company Admin', 'Branch Manager'] as const;

export type InvitableAdminRole = (typeof INVITABLE_ADMIN_ROLES)[number];

export const EMPLOYEE_CATEGORIES = [
  'Customer Support',
  'Finance and Accounts',
  'Operations',
  'HR and Recruitment',
  'Technical Support',
  'Marketing',
] as const;

export type EmployeeCategory = (typeof EMPLOYEE_CATEGORIES)[number];

export const STAFF_PERMISSION_KEYS = [
  'staff.self',
  'hr.directory.view',
  'hr.recruitment.manage',
  'hr.leave.manage',
  'hr.staff.manage',
] as const;

export type StaffPermissionKey = (typeof STAFF_PERMISSION_KEYS)[number];

export const ADMIN_WORKSPACE_KEYS = [
  'dashboard', 'companies', 'branches', 'admins', 'hr', 'finance', 'payments',
  'support', 'verifications', 'services', 'projects', 'emails', 'security',
  'reports', 'settings',
] as const;
export type AdminWorkspaceKey = (typeof ADMIN_WORKSPACE_KEYS)[number];

export const INVITABLE_ROLE_WORKSPACE_CEILINGS: Record<
  InvitableAdminRole,
  readonly AdminWorkspaceKey[]
> = {
  'Company Admin': [
    'dashboard', 'companies', 'branches', 'admins', 'hr', 'finance', 'payments',
    'support', 'verifications', 'services', 'projects', 'reports',
  ],
  'Branch Manager': [
    'dashboard', 'branches', 'hr', 'finance', 'payments', 'support',
    'verifications', 'services', 'projects', 'reports',
  ],
};

export const INVITATION_STATUSES = [
  'Draft',
  'Invited',
  'Delivered',
  'Opened',
  'SetupInProgress',
  'PendingApproval',
  'Active',
  'Expired',
  'Revoked',
  'Suspended',
  'Failed',
] as const;

export type InvitationStatus = (typeof INVITATION_STATUSES)[number];

export const INVITATION_DELIVERY_STATUSES = [
  'Pending',
  'Sent',
  'Delivered',
  'DeliveryFailed',
  'NotConfigured',
] as const;

export type InvitationDeliveryStatus = (typeof INVITATION_DELIVERY_STATUSES)[number];

export const PERMISSION_KEYS = [
  'analytics.global.view',
  'branch.analytics.view',
  'branch.view',
  'branch.manage',
  'branch.staff.assign',
  'customer.view',
  'customer.update',
  'customer.suspend',
  'worker.view',
  'worker.verify',
  'worker.suspend',
  'worker.branch.assign',
  'worker.availability.view',
  'service.view',
  'service.manage',
  'service.branch.manage',
  'pricing.manage',
  'commission.manage',
  'booking.view',
  'booking.manage',
  'project.team.manage',
  'complaint.view',
  'complaint.manage',
  'dispute.view',
  'dispute.resolve',
  'payment.view',
  'payment.refund.request',
  'payment.refund.approve',
  'payout.view',
  'payout.request',
  'payout.approve',
  'report.view',
  'admin.view',
  'admin.invite',
  'admin.create',
  'admin.suspend',
  'admin.permission.update',
  'security.audit.view',
  'security.incident.manage',
  'security.session.revoke',
  'system.settings.manage',
  'system.backup.view',
  'release.view',
  'release.manage',
  'release.publish',
  'hr.view',
  'hr.manage',
  'staff.self',
] as const;

export type PermissionKey = (typeof PERMISSION_KEYS)[number];

export const STEP_UP_REQUIRED_PERMISSIONS: ReadonlySet<PermissionKey> = new Set([
  'branch.manage',
  'branch.staff.assign',
  'customer.suspend',
  'worker.suspend',
  'pricing.manage',
  'commission.manage',
  'dispute.resolve',
  'payment.refund.request',
  'payment.refund.approve',
  'payout.request',
  'payout.approve',
  'admin.invite',
  'admin.create',
  'admin.suspend',
  'admin.permission.update',
  'security.audit.view',
  'security.incident.manage',
  'security.session.revoke',
  'system.settings.manage',
  'release.manage',
  'release.publish',
]);

export interface PermissionOverrideRecord {
  permission_key: PermissionKey;
  effect: 'ALLOW' | 'DENY';
  expires_at: string | null;
}

export interface BranchSummary {
  branch_id: string;
  name: string;
  code: string;
  description: string | null;
  manager_id: string | null;
  is_active: boolean;
  created_at: string;
}

export interface AdminSessionContext {
  sessionId: string;
  userId: string;
  email: string;
  fullName: string;
  roles: AdminRoleName[];
  primaryRole: AdminRoleName;
  isPrimarySuperAdmin: boolean;
  loginUsername?: string | null;
  portalSurface: PortalSurface;
  effectivePermissions: PermissionKey[];
  branchScoped: boolean;
  assignedBranches: BranchSummary[];
  assignedWorkspaces: AdminWorkspaceKey[];
  defaultWorkspace: AdminWorkspaceKey | null;
  permissionVersion: number;
  mfaVerified: boolean;
  mfaMethod: string | null;
  stepUpExpiresAt: string | null;
  expiresAt: string;
}

export const SessionExchangeInputSchema = z.object({
  idToken: z.string().min(20),
  deviceLabel: z.string().max(120).optional(),
  surface: z.enum(['superadmin', 'admin']).optional(),
});

export const StepUpInputSchema = z.object({
  idToken: z.string().min(20),
});

export const AdminInviteCreateSchema = z
  .object({
    fullName: z.string().trim().min(2).max(150),
    email: z.string().trim().email().max(150),
    roleName: z.enum(INVITABLE_ADMIN_ROLES),
    branchIds: z.array(z.string().uuid()).default([]).refine((ids) => new Set(ids).size === ids.length, {
      message: 'Branch assignments must be unique.',
    }),
    workspaceKeys: z.array(z.enum(ADMIN_WORKSPACE_KEYS)).min(1).default(['dashboard']).refine(
      (keys) => new Set(keys).size === keys.length,
      { message: 'Workspace assignments must be unique.' }
    ),
    defaultWorkspace: z.enum(ADMIN_WORKSPACE_KEYS).default('dashboard'),
    permissionProfile: z
      .array(
        z.object({
          permissionKey: z.enum(PERMISSION_KEYS),
          effect: z.enum(['ALLOW', 'DENY']),
        })
      )
      .default([])
      .refine((items) => new Set(items.map((item) => item.permissionKey)).size === items.length, {
        message: 'Permission overrides must be unique.',
      }),
    note: z.string().trim().max(500).optional(),
    expiresInHours: z.number().int().min(1).max(168).default(24),
    requireApproval: z.boolean().default(true),
  })
  .refine((data) => data.roleName !== 'Branch Manager' || data.branchIds.length === 1, {
    message: 'Branch Manager invitations require exactly one assigned branch.',
    path: ['branchIds'],
  })
  .refine((data) => data.roleName !== 'Company Admin' || data.branchIds.length === 0, {
    message: 'Company Admin invitations are company-scoped and cannot be branch-assigned.',
    path: ['branchIds'],
  })
  .refine((data) => data.workspaceKeys.includes(data.defaultWorkspace), {
    message: 'Default workspace must be included in the assigned workspaces.',
    path: ['defaultWorkspace'],
  });

export const InvitationActivateSchema = z.object({
  token: z.string().trim().min(24).max(256),
  idToken: z.string().min(20),
  fullName: z.string().trim().min(2).max(150).optional(),
  acceptedTerms: z.literal(true),
  deviceLabel: z.string().max(120).optional(),
});

export const IdentifierLookupSchema = z.object({
  identifier: z.string().trim().min(2).max(150),
  surface: z.enum(['superadmin', 'admin']).optional(),
});

export const RecoveryCodeConsumeSchema = z.object({
  idToken: z.string().min(20),
  recoveryCode: z.string().trim().min(6).max(64),
  surface: z.enum(['superadmin', 'admin']).optional(),
  mode: z.enum(['login', 'step_up']).default('login'),
  deviceLabel: z.string().max(120).optional(),
});

export const BranchCreateSchema = z.object({
  name: z.string().trim().min(3).max(100),
  code: z.string().trim().toUpperCase().regex(/^[A-Z0-9_-]{2,20}$/),
  description: z.string().trim().max(500).optional(),
  managerId: z.string().trim().min(1).nullable().optional(),
});

export const BranchUpdateSchema = z.object({
  name: z.string().trim().min(3).max(100).optional(),
  description: z.string().trim().max(500).nullable().optional(),
  isActive: z.boolean().optional(),
  managerId: z.string().trim().min(1).nullable().optional(),
});

export const CustomerUpdateSchema = z.object({
  fullName: z.string().trim().min(2).max(150).optional(),
  location: z.string().trim().min(2).max(150).optional(),
  accountStatus: z.enum(['active', 'suspended', 'deactivated']).optional(),
  reason: z.string().trim().min(5).max(500).optional(),
});

export const WorkerActionSchema = z.object({
  action: z.enum(['suspend', 'reactivate', 'assign_branch']),
  branchId: z.string().uuid().optional(),
  reason: z.string().trim().min(5).max(500),
});

export const VerificationDecisionSchema = z.object({
  decision: z.enum(['Approved', 'Rejected']),
  reviewNotes: z.string().trim().min(5).max(1000),
  checklist: z
    .object({
      nidMatched: z.boolean(),
      documentLegible: z.boolean(),
      policeClearanceChecked: z.boolean().optional(),
    })
    .optional(),
});

export const BookingActionSchema = z.object({
  action: z.enum(['assign_worker', 'reschedule', 'cancel', 'complete']),
  workerProfileId: z.string().uuid().optional(),
  scheduledAt: z.string().datetime().optional(),
  reason: z.string().trim().min(5).max(500),
});

export const AdminTaskStatusUpdateSchema = z.object({
  taskId: z.string().uuid(),
  status: z.enum(['Assigned', 'In Progress', 'Submitted', 'Verified', 'Rejected']),
  revisionNotes: z.string().trim().max(500).optional(),
});

export const NotificationBroadcastSchema = z.object({
  targetMode: z.enum(['all', 'role', 'user']).default('all'),
  targetRole: z.enum(['Customer', 'Worker', 'Business Client']).optional(),
  targetUserId: z.string().trim().min(1).optional(),
  title: z.string().trim().min(3).max(150),
  body: z.string().trim().min(5).max(1000),
  category: z.enum(['system', 'booking', 'security', 'app_update']).default('system'),
  actionRoute: z.string().trim().max(120).optional(),
});

export const TeamAssemblyMemberSchema = z.object({
  workerProfileId: z.string().uuid(),
  roleInTeam: z.string().trim().min(2).max(100),
  isTeamLeader: z.boolean().default(false),
  allocationType: z.enum(['PERCENTAGE', 'FIXED_AMOUNT']).optional(),
  allocationValue: z.number().nonnegative().optional(),
});

export const TeamAssemblyCreateSchema = z.object({
  projectId: z.string().uuid(),
  teamName: z.string().trim().min(3).max(150),
  members: z.array(TeamAssemblyMemberSchema).min(1),
  initialTasks: z
    .array(
      z.object({
        title: z.string().trim().min(3).max(200),
        description: z.string().max(1000).optional(),
        priority: z.enum(['Low', 'Medium', 'High']).default('Medium'),
        deadline: z.string().optional(),
        assignedWorkerProfileId: z.string().uuid().optional(),
      })
    )
    .default([]),
});

export interface ValidatedTeamAllocation {
  workerProfileId: string;
  roleInTeam: string;
  isTeamLeader: boolean;
  allocationType: 'PERCENTAGE' | 'FIXED_AMOUNT';
  allocationValue: number;
}

/**
 * Validates and normalizes multi-worker pool shares during Team Assembly
 * per Phase 1 Decision 3: all members share one mode (PERCENTAGE or FIXED_AMOUNT)
 * and total allocation MUST equal 100% of the 85% worker pool.
 */
export function validateWorkerPoolAllocations(params: {
  members: Array<z.infer<typeof TeamAssemblyMemberSchema>>;
  totalProjectBudget: number;
}):
  | { ok: true; members: ValidatedTeamAllocation[]; expectedPoolBdt: number }
  | { ok: false; error: string } {
  const { members, totalProjectBudget } = params;
  if (members.length === 0) {
    return { ok: false, error: 'At least one specialist is required.' };
  }

  const expectedPoolBdt = Math.round(Math.max(0, totalProjectBudget) * 0.85 * 100) / 100;
  const explicitlyConfigured = members.some((m) => m.allocationType !== undefined || m.allocationValue !== undefined);

  if (!explicitlyConfigured) {
    const base = Math.floor((10000 / members.length)) / 100;
    const allocated = members.map((m, idx) => {
      const value =
        idx === 0
          ? Math.round((100 - base * (members.length - 1)) * 100) / 100
          : base;
      return {
        workerProfileId: m.workerProfileId,
        roleInTeam: m.roleInTeam,
        isTeamLeader: m.isTeamLeader,
        allocationType: 'PERCENTAGE' as const,
        allocationValue: value,
      };
    });
    return { ok: true, members: allocated, expectedPoolBdt };
  }

  const resolvedTypes = new Set(members.map((m) => m.allocationType ?? 'PERCENTAGE'));
  if (resolvedTypes.size > 1) {
    return {
      ok: false,
      error: 'All team members must share the same allocation mode (PERCENTAGE or FIXED_AMOUNT).',
    };
  }
  const mode = members[0]?.allocationType ?? 'PERCENTAGE';

  let sum = 0;
  const normalized: ValidatedTeamAllocation[] = [];
  for (const m of members) {
    const val = Math.round(Number(m.allocationValue ?? 0) * 100) / 100;
    if (!Number.isFinite(val) || val <= 0) {
      return {
        ok: false,
        error: 'Each assembled specialist must have a positive share (> 0).',
      };
    }
    sum = Math.round((sum + val) * 100) / 100;
    normalized.push({
      workerProfileId: m.workerProfileId,
      roleInTeam: m.roleInTeam,
      isTeamLeader: m.isTeamLeader,
      allocationType: mode,
      allocationValue: val,
    });
  }

  if (mode === 'PERCENTAGE' && Math.abs(sum - 100) > 0.05) {
    return {
      ok: false,
      error: `Percentage shares must total 100% of the 85% worker pool (received ${sum}%).`,
    };
  }

  if (mode === 'FIXED_AMOUNT') {
    if (expectedPoolBdt <= 0) {
      return {
        ok: false,
        error: 'Project budget must be set before using FIXED_AMOUNT allocations; use PERCENTAGE shares.',
      };
    }
    if (Math.abs(sum - expectedPoolBdt) > 1.0) {
      return {
        ok: false,
        error: `Fixed allocations (৳${sum}) must equal 100% of the 85% worker pool (৳${expectedPoolBdt}).`,
      };
    }
  }

  return { ok: true, members: normalized, expectedPoolBdt };
}

export const DisputeResolveSchema = z.object({
  resolution: z.string().trim().min(10).max(1500),
  status: z.enum(['Resolved', 'Dismissed']),
  noteType: z.enum(['Internal', 'Decision', 'RefundRecommendation']).default('Decision'),
  recommendedRefundAmount: z.number().nonnegative().optional(),
});

export const ServiceManageSchema = z.object({
  type: z.enum(['category', 'service', 'skill']),
  action: z.enum(['create', 'update', 'toggle']),
  id: z.string().uuid().optional(),
  branchId: z.string().uuid().optional(),
  categoryId: z.string().uuid().optional(),
  name: z.string().trim().min(2).max(150).optional(),
  slug: z.string().trim().min(2).max(100).optional(),
  iconName: z.string().trim().min(1).max(50).optional(),
  description: z.string().max(2000).optional(),
  basePrice: z.number().nonnegative().optional(),
  isPublished: z.boolean().optional(),
  isPricePublic: z.boolean().optional(),
  publicationConfirmed: z.boolean().optional(),
  isActive: z.boolean().optional(),
});

export const ApprovalRequestCreateSchema = z.object({
  actionType: z.enum([
    'PAYOUT_APPROVAL',
    'REFUND_APPROVAL',
    'COMMISSION_CHANGE',
    'SYSTEM_CONFIG',
  ]),
  entityId: z.string().min(1),
  reason: z.string().trim().min(8).max(500),
  idempotencyKey: z.string().min(12).max(120),
  amount: z.number().positive().optional(),
  feePercent: z.number().min(0).max(0.5).optional(),
  branchId: z.string().uuid().nullable().optional(),
}).superRefine((input, ctx) => {
  if (input.actionType === 'COMMISSION_CHANGE' && input.feePercent === undefined) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      path: ['feePercent'],
      message: 'A commission percentage is required for a commission change.',
    });
  }
});

export const ApprovalDecisionSchema = z.object({
  approvalId: z.string().uuid(),
  decision: z.enum(['Approved', 'Rejected']),
  checkerNotes: z.string().trim().min(5).max(500),
});

export const PayoutSettleSchema = z.object({
  gatewayPayoutRef: z.string().trim().min(4).max(120),
  notes: z.string().trim().max(500).optional(),
});

export const RunReconciliationSchema = z.object({
  periodStart: z.string().datetime().optional(),
  periodEnd: z.string().datetime().optional(),
  branchId: z.string().uuid().optional().nullable(),
});

export const AdminProvisionSchema = z.object({
  userId: z.string().trim().min(4),
  email: z.string().email(),
  fullName: z.string().trim().min(2).max(150),
  roleName: z.enum(ADMIN_ROLE_NAMES),
  branchIds: z.array(z.string().uuid()).default([]),
});

export const AdminPermissionUpdateSchema = z.object({
  roleName: z.enum(ADMIN_ROLE_NAMES).optional(),
  branchIds: z.array(z.string().uuid()).optional(),
  workspaceKeys: z.array(z.enum(ADMIN_WORKSPACE_KEYS)).optional(),
  defaultWorkspace: z.enum(ADMIN_WORKSPACE_KEYS).nullable().optional(),
  override: z
    .object({
      permissionKey: z.enum(PERMISSION_KEYS),
      effect: z.enum(['ALLOW', 'DENY']),
      reason: z.string().trim().min(5).max(500),
      expiresAt: z.string().datetime().nullable().optional(),
    })
    .optional(),
  suspendReason: z.string().trim().min(5).max(500).optional(),
  reactivate: z.boolean().optional(),
});

export const IncidentCreateSchema = z.object({
  title: z.string().trim().min(5).max(200),
  severity: z.enum(['Low', 'Medium', 'High', 'Critical']),
  summary: z.string().trim().min(10).max(2000),
  affectedUserId: z.string().optional(),
  branchId: z.string().uuid().optional(),
});

export const IncidentUpdateSchema = z.object({
  incidentId: z.string().uuid(),
  status: z.enum(['Investigating', 'Contained', 'Resolved', 'Closed']),
  containmentNote: z.string().trim().min(5).max(1000).optional(),
});

export const APP_RELEASE_PLATFORMS = ['android', 'windows', 'linux', 'macos', 'ios'] as const;
export type AppReleasePlatform = (typeof APP_RELEASE_PLATFORMS)[number];

export const APP_RELEASE_CHANNELS = ['stable', 'beta', 'internal'] as const;
export type AppReleaseChannel = (typeof APP_RELEASE_CHANNELS)[number];

export const APP_RELEASE_STATUSES = [
  'draft',
  'validated',
  'published',
  'suspended',
  'archived',
] as const;
export type AppReleaseStatus = (typeof APP_RELEASE_STATUSES)[number];

export const RELEASE_TELEMETRY_EVENT_TYPES = [
  'update_check',
  'download_started',
  'download_completed',
  'checksum_verified',
  'checksum_failed',
  'installer_launched',
  'install_failed',
  'app_active',
] as const;
export type ReleaseTelemetryEventType = (typeof RELEASE_TELEMETRY_EVENT_TYPES)[number];

export const ReleaseUploadSessionSchema = z.object({
  platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
  fileName: z
    .string()
    .trim()
    .min(5)
    .max(200)
    .regex(
      /\.(apk|zip|tar\.gz|tgz|appimage|deb|exe|msi|dmg|ipa)$/i,
      'Only supported application release packages (.apk, .exe, .msi, .deb, .AppImage, .zip, .tar.gz, .dmg, .ipa) are permitted.'
    ),
  fileSizeBytes: z
    .number()
    .int()
    .positive()
    .max(250 * 1024 * 1024, 'Release package exceeds maximum 250 MB upload cap.'),
  channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
});

export const ReleaseCreateSchema = z
  .object({
    platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
    storagePath: z.string().trim().min(5).max(600),
    fileName: z.string().trim().min(5).max(200),
    arch: z.string().trim().max(32).optional(),
    installerType: z.string().trim().max(32).optional(),
    channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
    versionName: z
      .string()
      .trim()
      .min(1)
      .max(60)
      .regex(/^[0-9]+\.[0-9]+(\.[0-9]+)?([\-+._A-Za-z0-9]*)?$/, 'Invalid semantic version string.'),
    buildNumber: z.number().int().positive(),
    minSupportedBuild: z.number().int().positive(),
    releaseNotes: z.string().trim().min(10).max(5000),
    isMandatory: z.boolean().default(false),
    notifyUsers: z.boolean().default(true),
    publishImmediately: z.boolean().default(false),
    allowInitialSigningPin: z.boolean().default(false),
  })
  .refine((data) => data.minSupportedBuild <= data.buildNumber, {
    message: 'Minimum supported build cannot exceed the release build number.',
    path: ['minSupportedBuild'],
  });

export const ReleaseLifecycleActionSchema = z.discriminatedUnion('action', [
  z.object({
    action: z.literal('validate'),
    allowInitialSigningPin: z.boolean().optional(),
  }),
  z.object({
    action: z.literal('publish'),
    notifyUsers: z.boolean().optional(),
    confirmed: z.literal(true),
    idempotencyKey: z.string().trim().min(6).max(120).optional(),
  }),
  z.object({
    action: z.literal('suspend'),
    reason: z.string().trim().min(5).max(500),
    confirmed: z.literal(true),
  }),
  z.object({
    action: z.literal('rollback'),
    targetReleaseId: z.string().uuid(),
    reason: z.string().trim().min(5).max(500),
    confirmed: z.literal(true),
  }),
  z.object({
    action: z.literal('archive'),
    confirmed: z.literal(true),
  }),
]);

export const ReleaseSigningPinSchema = z.object({
  expectedPackageName: z
    .string()
    .trim()
    .min(3)
    .max(150)
    .default('com.example.skavia'),
  pinnedSigningCertSha256: z
    .string()
    .trim()
    .toLowerCase()
    .regex(/^[a-f0-9]{64}$/, 'Certificate fingerprint must be a 64-character lowercase SHA-256 hex digest.'),
  notes: z.string().trim().max(300).optional(),
  confirmed: z.literal(true),
});

export const PublicReleaseTelemetrySchema = z.object({
  releaseId: z.string().uuid().optional().nullable(),
  platform: z.enum(APP_RELEASE_PLATFORMS).default('android'),
  channel: z.enum(APP_RELEASE_CHANNELS).default('stable'),
  installedBuild: z.number().int().nonnegative().optional(),
  installedVersion: z.string().trim().max(60).optional(),
  targetBuild: z.number().int().positive().optional(),
  eventType: z.enum(RELEASE_TELEMETRY_EVENT_TYPES),
  deviceFingerprintHash: z.string().trim().max(64).optional(),
  androidApiLevel: z.number().int().min(19).max(99).optional(),
  metadata: z.record(z.unknown()).optional(),
});

