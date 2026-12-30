import React from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
vi.hoisted(async () => { const r = await import('react'); (globalThis as Record<string, unknown>).React = r.default ?? r; });
import { describe, expect, it, vi, beforeEach } from 'vitest';
import { PERMISSION_KEYS, STAFF_PERMISSION_KEYS, type AdminSessionContext } from '@/lib/contracts';
import { LanguageProvider } from '@/lib/l10n/LanguageContext';
import { SessionProvider } from '@/components/shell/SessionProvider';
import { AdminShell } from '@/components/shell/AdminShell';
import { PublicThemeProvider } from '@/features/public-website/components/PublicThemeProvider';

import AdminsScreen from '@/features/admins/AdminsScreen';
import BookingsScreen from '@/features/bookings/BookingsScreen';
import BranchesScreen from '@/features/branches/BranchesScreen';
import CustomersScreen from '@/features/customers/CustomersScreen';
import DashboardScreen from '@/features/dashboard/DashboardScreen';
import DisputesScreen from '@/features/disputes/DisputesScreen';
import FinanceScreen from '@/features/finance/FinanceScreen';
import { LegalPoliciesScreen } from '@/features/legal/LegalPoliciesScreen';
import NotificationsScreen from '@/features/notifications/NotificationsScreen';
import ReleasesScreen from '@/features/releases/ReleasesScreen';
import ReportsScreen from '@/features/reports/ReportsScreen';
import SecurityScreen from '@/features/security/SecurityScreen';
import ServicesScreen from '@/features/services/ServicesScreen';
import SettingsScreen from '@/features/settings/SettingsScreen';
import SupportDeskScreen from '@/features/support/SupportDeskScreen';
import TeamsScreen from '@/features/teams/TeamsScreen';
import VerificationsScreen from '@/features/verifications/VerificationsScreen';
import WorkersScreen from '@/features/workers/WorkersScreen';
import { RolePortalOverview } from '@/features/portals/RolePortalOverview';
import HrPortalScreen from '@/features/hr/HrPortalScreen';
import StaffPortalScreen from '@/features/staff/StaffPortalScreen';

vi.mock('next/navigation', () => ({
  usePathname: () => '/dashboard',
  useRouter: () => ({
    push: vi.fn(),
    replace: vi.fn(),
    refresh: vi.fn(),
    prefetch: vi.fn(),
  }),
  useSearchParams: () => new URLSearchParams(),
}));

const e = React.createElement;

function makeSession(overrides: Partial<AdminSessionContext>): AdminSessionContext {
  return {
    sessionId: 'sess-test-1',
    userId: 'usr-test-1',
    email: 'admin@skavia.test',
    fullName: 'Test Admin',
    roles: ['Super Admin'],
    primaryRole: 'Super Admin',
    isPrimarySuperAdmin: true,
    portalSurface: 'superadmin',
    effectivePermissions: [...PERMISSION_KEYS],
    branchScoped: false,
    assignedBranches: [
      {
        branch_id: 'br-agri',
        code: 'AGRI',
        name: 'SKAVIA Agriculture',
        description: 'Agricultural engineering',
        manager_id: null,
        is_active: true,
        created_at: new Date().toISOString(),
      },
    ],
    assignedWorkspaces: [
      'dashboard',
      'companies',
      'branches',
      'admins',
      'services',
      'projects',
      'verifications',
      'finance',
      'payments',
      'support',
      'hr',
      'security',
      'reports',
      'settings',
    ],
    defaultWorkspace: 'dashboard',
    permissionVersion: 1,
    mfaVerified: true,
    mfaMethod: 'passkey',
    stepUpExpiresAt: new Date(Date.now() + 600_000).toISOString(),
    expiresAt: new Date(Date.now() + 3_600_000).toISOString(),
    ...overrides,
  };
}

function renderInAdminShell(node: React.ReactNode, session: AdminSessionContext): string {
  return renderToStaticMarkup(
    e(
      PublicThemeProvider,
      null,
      e(
        LanguageProvider,
        null,
        e(
          SessionProvider,
          { initialSession: session, children: e(AdminShell, null, node) }
        )
      )
    )
  );
}

describe('All 23 Admin Web Portal Screens — Deterministic Role, Shell & Permission Render', () => {
  beforeEach(() => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async () =>
        new Response(JSON.stringify({ ok: true, items: [] }), {
          status: 200,
          headers: { 'content-type': 'application/json' },
        })
      )
    );
  });

  const superAdmin = makeSession({
    primaryRole: 'Super Admin',
    isPrimarySuperAdmin: true,
    portalSurface: 'superadmin',
  });

  const companyAdmin = makeSession({
    primaryRole: 'Company Admin',
    roles: ['Company Admin'],
    isPrimarySuperAdmin: false,
    branchScoped: false,
    portalSurface: 'admin',
  });

  const branchManager = makeSession({
    primaryRole: 'Branch Manager',
    roles: ['Branch Manager'],
    isPrimarySuperAdmin: false,
    branchScoped: true,
    portalSurface: 'admin',
    effectivePermissions: [
      'branch.analytics.view',
      'booking.view',
      'worker.view',
      'worker.verify',
      'customer.view',
      'dispute.view',
      'payment.view',
      'service.view',
    ],
  });

  const portalScreens: Array<{ name: string; element: React.ReactNode }> = [
    { name: '/admins', element: e(AdminsScreen) },
    { name: '/bookings', element: e(BookingsScreen) },
    { name: '/branches', element: e(BranchesScreen) },
    {
      name: '/branch-manager',
      element: e(RolePortalOverview, {
        portalTitle: 'SKAVIA Branch Manager Portal',
        portalTitleBn: 'স্কাভিয়া ব্রাঞ্চ ম্যানেজার পোর্টাল',
        portalSubtitle: 'Scoped branch operations',
        portalSubtitleBn: 'শাখা পরিচালনা',
        roleTag: 'BRANCH MANAGER',
        roleTagBn: 'ব্রাঞ্চ ম্যানেজার',
      }),
    },
    {
      name: '/company-admin',
      element: e(RolePortalOverview, {
        portalTitle: 'SKAVIA Company Admin Portal',
        portalTitleBn: 'স্কাভিয়া কোম্পানি অ্যাডমিন পোর্টাল',
        portalSubtitle: 'Company operations',
        portalSubtitleBn: 'কোম্পানি পরিচালনা',
        roleTag: 'COMPANY ADMIN',
        roleTagBn: 'কোম্পানি অ্যাডমিন',
      }),
    },
    { name: '/customers', element: e(CustomersScreen) },
    { name: '/dashboard', element: e(DashboardScreen) },
    { name: '/disputes', element: e(DisputesScreen) },
    { name: '/finance', element: e(FinanceScreen) },
    { name: '/legal-policies', element: e(LegalPoliciesScreen) },
    { name: '/notifications', element: e(NotificationsScreen) },
    { name: '/releases', element: e(ReleasesScreen) },
    { name: '/reports', element: e(ReportsScreen) },
    { name: '/security', element: e(SecurityScreen) },
    { name: '/services', element: e(ServicesScreen) },
    { name: '/settings', element: e(SettingsScreen) },
    {
      name: '/super-admin',
      element: e(RolePortalOverview, {
        portalTitle: 'SKAVIA Super Admin Portal',
        portalTitleBn: 'স্কাভিয়া সুপার অ্যাডমিন পোর্টাল',
        portalSubtitle: 'Platform governance',
        portalSubtitleBn: 'প্ল্যাটফর্ম পরিচালনা',
        roleTag: 'SUPER ADMIN',
        roleTagBn: 'সুপার অ্যাডমিন',
      }),
    },
    { name: '/support', element: e(SupportDeskScreen) },
    { name: '/teams', element: e(TeamsScreen) },
    { name: '/verifications', element: e(VerificationsScreen) },
    { name: '/workers', element: e(WorkersScreen) },
  ];

  it('renders all 21 (portal) screens inside AdminShell for Super Admin without runtime errors', () => {
    for (const s of portalScreens) {
      const html = renderInAdminShell(s.element, superAdmin);
      expect(html, `Empty render on ${s.name}`).toBeTruthy();
      expect(html).toContain('SKAVIA');
      expect(html).toContain('Sidebar Navigation');
    }
  });

  it('renders /hr (HrPortalScreen) and /staff (StaffPortalScreen) without runtime errors', () => {
    const hrHtml = renderToStaticMarkup(
      e(
        PublicThemeProvider,
        null,
        e(
          LanguageProvider,
          null,
          e(HrPortalScreen, {
            actorLabel: 'HR Manager',
            canInviteStaff: true,
            canManageDepartments: true,
            canManageRecruitment: true,
            canManageLeave: true,
            canOffboardStaff: false,
            canManageStaffPermissions: true,
            staffPermissionKeys: [...STAFF_PERMISSION_KEYS],
            branchManager: false,
            assignedBranchId: null,
          })
        )
      )
    );
    expect(hrHtml.length).toBeGreaterThan(100);

    const staffHtml = renderToStaticMarkup(
      e(PublicThemeProvider, null, e(LanguageProvider, null, e(StaffPortalScreen)))
    );
    expect(staffHtml.length).toBeGreaterThan(100);
  });

  it('enforces role-scoped navigation in AdminShell across Super Admin, Company Admin, and Branch Manager', () => {
    const superHtml = renderInAdminShell(e(DashboardScreen), superAdmin);
    expect(superHtml).toContain('/security');
    expect(superHtml).toContain('/releases');

    const companyHtml = renderInAdminShell(e(DashboardScreen), companyAdmin);
    expect(companyHtml).toContain('/company-admin');
    expect(companyHtml).toContain('Company overview');
    expect(companyHtml).not.toContain('/releases');
    expect(companyHtml).toContain('/messages');

    const branchHtml = renderInAdminShell(e(DashboardScreen), branchManager);
    expect(branchHtml).toContain('/bookings');
    expect(branchHtml).not.toContain('/security');
    expect(branchHtml).not.toContain('/releases');
    expect(branchHtml).not.toContain('/messages');
  });

  it('hides restricted navigation links when permissions are stripped (least-privilege isolation)', () => {
    const minimalSession = makeSession({
      primaryRole: 'Branch Manager',
      roles: ['Branch Manager'],
      isPrimarySuperAdmin: false,
      branchScoped: true,
      portalSurface: 'admin',
      effectivePermissions: ['branch.analytics.view'],
    });
    const minHtml = renderInAdminShell(e(DashboardScreen), minimalSession);
    expect(minHtml).toContain('/branch-manager');
    expect(minHtml).not.toContain('/finance');
    expect(minHtml).not.toContain('/disputes');
    expect(minHtml).not.toContain('/security');
    expect(minHtml).not.toContain('/releases');
  });
});