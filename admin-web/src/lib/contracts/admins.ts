import { z } from 'zod';
import { ADMIN_ROLE_NAMES, INVITABLE_ADMIN_ROLES, ADMIN_WORKSPACE_KEYS } from './roles';
import { PERMISSION_KEYS } from './permissions';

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
