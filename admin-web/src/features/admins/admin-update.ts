import {
  INVITABLE_ROLE_WORKSPACE_CEILINGS,
  type AdminRoleName,
  type AdminWorkspaceKey,
  type PermissionKey,
} from '@/lib/contracts';

/**
 * What the admin drawer sends. Only what was actually chosen is included, so a role
 * change never adds a permission override. Returns null when nothing changed.
 */
export function buildAdminUpdate(input: {
  currentRole: AdminRoleName | undefined;
  role: AdminRoleName;
  permissionKey: PermissionKey | '';
  effect: 'ALLOW' | 'DENY';
  reason: string;
  expiresDays: string;
  now?: number;
}) {
  const patch: {
    roleName?: AdminRoleName;
    override?: { permissionKey: PermissionKey; effect: 'ALLOW' | 'DENY'; reason: string; expiresAt: string | null };
  } = {};
  if (input.role !== input.currentRole) patch.roleName = input.role;
  if (input.permissionKey) {
    const days = Number(input.expiresDays);
    patch.override = {
      permissionKey: input.permissionKey,
      effect: input.effect,
      reason: input.reason.trim(),
      expiresAt: days > 0 ? new Date((input.now ?? Date.now()) + days * 86_400_000).toISOString() : null,
    };
  }
  return patch.roleName || patch.override ? patch : null;
}

/** Drops workspaces the role may not hold, which the server would refuse. */
export function workspaceUpdate(role: AdminRoleName, keys: AdminWorkspaceKey[], defaultKey: string) {
  const workspaceKeys =
    role === 'Super Admin' ? keys : keys.filter((key) => INVITABLE_ROLE_WORKSPACE_CEILINGS[role].includes(key));
  return {
    workspaceKeys,
    defaultWorkspace: workspaceKeys.find((key) => key === defaultKey) ?? null,
  };
}
