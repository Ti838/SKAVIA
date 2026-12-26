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
