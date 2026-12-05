import type { AdminRoleName, PortalSurface } from '@/lib/contracts';
import { getServerEnvConfig } from '../config/env';
import { AuthorizationError } from './rbac';

export type ResolvedSurface = PortalSurface | 'local';

function normalizeHost(rawHost: string | null | undefined): string {
  if (!rawHost) return '';
  return (rawHost.split(',')[0] ?? '').trim().toLowerCase().replace(/:\d+$/, '');
}

/**
 * Resolves which SKAVIA surface handles the incoming request based on hostname
 * (when multi-host DNS is configured, e.g. www / superadmin / admin)
 * or explicit development surface headers/query parameters on single-origin / localhost.
 */
export function resolvePortalSurfaceFromRequest(
  req: { headers: Pick<Headers, 'get'>; url?: string },
  explicitBodySurface?: PortalSurface | null
): ResolvedSurface {
  const cfg = getServerEnvConfig();
  const host = normalizeHost(
    req.headers.get('x-forwarded-host') || req.headers.get('host')
  );

  const superadminHost = normalizeHost(cfg.superadminHost);
  const adminHost = normalizeHost(cfg.adminHost);
  const publicHost = normalizeHost(cfg.publicHost);

  if ((superadminHost && host === superadminHost) || host.startsWith('superadmin.')) {
    return 'superadmin';
  }
  if ((adminHost && host === adminHost) || host.startsWith('admin.')) {
    return 'admin';
  }
  if ((publicHost && host === publicHost) || host.startsWith('www.')) {
    return 'public';
  }

  const headerSurface = req.headers.get('x-skavia-surface')?.trim().toLowerCase();
  const candidate = (explicitBodySurface || headerSurface || '').toLowerCase();
  if (candidate === 'superadmin' || candidate === 'admin' || candidate === 'public') {
    return candidate;
  }

  if (req.url) {
    try {
      const parsed = new URL(req.url, 'http://localhost');
      const queryPortal = (
        parsed.searchParams.get('portal') || parsed.searchParams.get('surface')
      )?.toLowerCase();
      if (queryPortal === 'superadmin' || queryPortal === 'admin' || queryPortal === 'public') {
        return queryPortal;
      }
    } catch {
      // Ignore unparseable relative URLs
    }
  }

  // Bare localhost / 127.0.0.1 preview without explicit subdomain or query surface
  return 'local';
}

export function surfaceToStrictPortal(
  surface: ResolvedSurface,
  primaryRole: AdminRoleName
): PortalSurface {
  if (surface === 'superadmin') return 'superadmin';
  if (surface === 'admin') return 'admin';
  if (surface === 'public') return 'public';
  return primaryRole === 'Super Admin' ? 'superadmin' : 'admin';
}

/**
 * Enforces strict separation between multi-host portal surfaces when dedicated hostnames are active:
 *  - Public website (`NEXT_PUBLIC_PUBLIC_HOST`) -> no admin login allowed
 *  - Super Admin portal (`NEXT_PUBLIC_SUPERADMIN_HOST`) -> primary Super Admin only
 *  - Internal Admin portal (`NEXT_PUBLIC_ADMIN_HOST`) -> Company Admin & Branch Manager only
 */
export function assertSurfaceRoleCompatibility(params: {
  surface: ResolvedSurface;
  primaryRole: AdminRoleName;
  roles: AdminRoleName[];
  isPrimarySuperAdmin: boolean;
}): void {
  const { surface, primaryRole, roles, isPrimarySuperAdmin } = params;

  if (surface === 'public') {
    throw new AuthorizationError(
      'WRONG_PORTAL_SURFACE',
      'Public website surface never permits administrative authentication.',
      403
    );
  }

  if (surface === 'superadmin') {
    const isSuper = roles.includes('Super Admin');
    if (!isSuper || !isPrimarySuperAdmin) {
      throw new AuthorizationError(
        'SUPERADMIN_SURFACE_REQUIRED',
        'Access denied: Super Admin portal is strictly restricted to the single primary Super Admin.',
        403
      );
    }
    return;
  }

  if (surface === 'admin') {
    // Primary Super Admin possesses root governance and is fully authorized on all administrative surfaces
    if (primaryRole === 'Super Admin' || roles.includes('Super Admin')) {
      return;
    }
    if (primaryRole !== 'Company Admin' && primaryRole !== 'Branch Manager') {
      throw new AuthorizationError(
        'ADMIN_SURFACE_REQUIRED',
        'Internal Admin Portal requires Company Admin or Branch Manager privileges.',
        403
      );
    }
  }
}
