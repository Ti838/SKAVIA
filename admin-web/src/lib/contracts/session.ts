import { z } from 'zod';
import type { PortalSurface, AdminRoleName, AdminWorkspaceKey } from './roles';
import type { PermissionKey } from './permissions';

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
