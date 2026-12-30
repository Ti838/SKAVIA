'use client';

import { useEffect, useState, type CSSProperties, type ReactNode } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';
import {
  Activity,
  BadgeCheck,
  BarChart3,
  Bell,
  Briefcase,
  Building2,
  CalendarClock,
  CreditCard,
  FileCheck,
  Headphones,
  Layers,
  LayoutDashboard,
  MessageSquare,
  PackageCheck,
  PanelLeftClose,
  PanelLeftOpen,
  Scale,
  Settings,
  Shield,
  Users,
  UserCheck,
  Wrench,
  X,
} from 'lucide-react';
import type { AdminWorkspaceKey, PermissionKey } from '@/lib/types';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import type { TranslationDictionary } from '@/lib/l10n/translations';
import { useAdminSession } from './SessionProvider';
import { TopBar } from './TopBar';
import { PlatformFooter } from '@/components/navigation/PlatformFooter';

/** The sidebar is the logo's ink in both themes, so its colours are fixed here. */
const SIDEBAR_COLOURS = {
  '--bg-sidebar': '#04133F',
  '--bg-surface-subtle': 'rgba(255,255,255,0.08)',
  '--border-subtle': 'rgba(255,255,255,0.12)',
  '--border-strong': 'rgba(255,255,255,0.24)',
  '--text-primary': '#FFFFFF',
  '--text-secondary': '#C9D7F3',
  '--text-muted': '#9DB2DC',
  backgroundColor: '#04133F',
  color: '#FFFFFF',
} as CSSProperties;

interface NavItemDef {
  key: keyof TranslationDictionary;
  title?: string;
  href: string;
  permission?: PermissionKey;
  primarySuperAdminOnly?: boolean;
  roles?: string[];
  workspace?: AdminWorkspaceKey;
  icon: ReactNode;
  section: 'Operations' | 'Platform' | 'Governance';
}

const NAV_ITEM_DEFS: NavItemDef[] = [
  {
    key: 'navDashboard',
    href: '/dashboard',
    workspace: 'dashboard',
    permission: 'branch.analytics.view',
    icon: <LayoutDashboard className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navBookings',
    href: '/bookings',
    workspace: 'projects',
    permission: 'booking.view',
    icon: <CalendarClock className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navVerifications',
    href: '/verifications',
    workspace: 'verifications',
    permission: 'worker.verify',
    icon: <BadgeCheck className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navTeams',
    href: '/teams',
    workspace: 'projects',
    permission: 'project.team.manage',
    icon: <Briefcase className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navDisputes',
    href: '/disputes',
    workspace: 'support',
    permission: 'dispute.view',
    icon: <Scale className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navSupport',
    href: '/support',
    workspace: 'support',
    permission: 'complaint.view',
    icon: <Headphones className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navMessages',
    href: '/messages',
    workspace: 'support',
    permission: 'complaint.view',
    roles: ['Super Admin', 'Company Admin'],
    icon: <MessageSquare className="h-4 w-4" />,
    section: 'Operations',
  },
  {
    key: 'navHr',
    href: '/hr',
    workspace: 'hr',
    permission: 'hr.view',
    icon: <Users className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navCustomers',
    href: '/customers',
    workspace: 'companies',
    permission: 'customer.view',
    icon: <Users className="h-4 w-4" />,
    section: 'Platform',
  },
  {
    key: 'navWorkers',
    href: '/workers',
    workspace: 'verifications',
    permission: 'worker.view',
    icon: <UserCheck className="h-4 w-4" />,
    section: 'Platform',
  },
  {
    key: 'navBranches',
    href: '/branches',
    workspace: 'branches',
    permission: 'branch.view',
    icon: <Building2 className="h-4 w-4" />,
    section: 'Platform',
  },
  {
    key: 'navServices',
    href: '/services',
    workspace: 'services',
    permission: 'service.view',
    icon: <Layers className="h-4 w-4" />,
    section: 'Platform',
  },
  {
    key: 'navFinance',
    href: '/finance',
    workspace: 'finance',
    permission: 'payment.view',
    icon: <CreditCard className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navReports',
    href: '/reports',
    workspace: 'reports',
    permission: 'report.view',
    icon: <BarChart3 className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navAdmins',
    href: '/admins',
    workspace: 'admins',
    permission: 'admin.view',
    icon: <Wrench className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navSecurity',
    href: '/security',
    workspace: 'security',
    permission: 'security.audit.view',
    primarySuperAdminOnly: true,
    icon: <Shield className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navNotifications',
    href: '/notifications',
    workspace: 'emails',
    permission: 'system.settings.manage',
    icon: <Bell className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navReleases',
    href: '/releases',
    workspace: 'settings',
    permission: 'release.view',
    primarySuperAdminOnly: true,
    icon: <PackageCheck className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navSettings',
    title: 'Legal policies',
    href: '/legal-policies',
    workspace: 'settings',
    permission: 'system.settings.manage',
    primarySuperAdminOnly: true,
    icon: <FileCheck className="h-4 w-4" />,
    section: 'Governance',
  },
  {
    key: 'navSettings',
    href: '/settings',
    icon: <Settings className="h-4 w-4" />,
    section: 'Governance',
  },
];

export function AdminShell({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const { session } = useAdminSession();
  const { t, isBengali } = useTranslation();
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);

  useEffect(() => {
    try {
      if (window.localStorage.getItem('skavia_admin_sidebar_collapsed') === '1') {
        setSidebarCollapsed(true);
      }
    } catch {}
  }, []);

  useEffect(() => {
    if (!mobileNavOpen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setMobileNavOpen(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [mobileNavOpen]);

  function toggleSidebarCollapse() {
    setSidebarCollapsed((prev) => {
      const next = !prev;
      try {
        window.localStorage.setItem('skavia_admin_sidebar_collapsed', next ? '1' : '0');
      } catch {}
      return next;
    });
  }

  const portalHome = session.isPrimarySuperAdmin
    ? '/super-admin'
    : session.primaryRole === 'Company Admin'
      ? '/company-admin'
      : '/branch-manager';
  const portalHomeTitle = session.isPrimarySuperAdmin
    ? isBengali
      ? 'সুপার অ্যাডমিন পোর্টাল'
      : 'Super Admin Portal'
    : session.primaryRole === 'Company Admin'
      ? isBengali
        ? 'কোম্পানি অ্যাডমিন পোর্টাল'
        : 'Company Admin Portal'
      : isBengali
        ? 'ব্রাঞ্চ ম্যানেজার পোর্টাল'
        : 'Branch Manager Portal';

  const visibleItems = NAV_ITEM_DEFS.filter((item) => {
    if (item.primarySuperAdminOnly && !session.isPrimarySuperAdmin) return false;
    if (item.roles && !item.roles.includes(session.primaryRole)) return false;
    if (
      !session.isPrimarySuperAdmin &&
      item.workspace &&
      !session.assignedWorkspaces.includes(item.workspace)
    ) return false;
    return !item.permission || session.effectivePermissions.includes(item.permission);
  }).map((item) => {
    if (item.key === 'navDashboard') {
      return { ...item, href: portalHome, title: portalHomeTitle };
    }
    if (item.href === '/admins' && session.primaryRole === 'Company Admin') {
      return {
        ...item,
        title: isBengali ? 'ব্রাঞ্চ ম্যানেজার আমন্ত্রণ' : 'Branch Manager Invitations',
      };
    }
    return item;
  });

  const sections: Array<NavItemDef['section']> = ['Operations', 'Platform', 'Governance'];
  const sectionLabelKeys: Record<NavItemDef['section'], keyof TranslationDictionary> = {
    Operations: 'sectionOperations',
    Platform: 'sectionPlatform',
    Governance: 'sectionGovernance',
  };

  const renderSidebarContent = (collapsed = false) => (
    <div
      className="flex flex-col h-full"
      style={SIDEBAR_COLOURS}
    >
      <div className="h-16 px-5 flex items-center justify-between border-b border-[var(--border-subtle)]">
        <Link href="/dashboard" className="flex items-center gap-2.5">
          <div className="h-9 w-9 shrink-0 rounded-xl bg-white flex items-center justify-center p-1">
            <SkaviaBrandMark variant="emblem" size={24} />
          </div>
          {!collapsed && (
            <div>
              <p className="font-heading text-base font-extrabold tracking-tight text-white">SKAVIA</p>
            <p className="text-[11px] font-medium text-[var(--text-muted)]">
              {session.isPrimarySuperAdmin ? 'Super Admin Portal' : session.primaryRole}
            </p>
            </div>
          )}
        </Link>
        <button
          type="button"
          onClick={toggleSidebarCollapse}
          aria-label={collapsed ? 'Expand sidebar' : 'Collapse sidebar'}
          title={collapsed ? 'Expand sidebar' : 'Collapse sidebar'}
          className="hidden lg:inline-flex rounded-lg p-1.5 text-[var(--text-muted)] hover:text-[var(--text-primary)] hover:bg-[var(--bg-surface-subtle)] transition"
        >
          {collapsed ? <PanelLeftOpen className="h-4 w-4" /> : <PanelLeftClose className="h-4 w-4" />}
        </button>
        <button
          type="button"
          onClick={() => setMobileNavOpen(false)}
          aria-label="Close mobile menu"
          className="lg:hidden p-1 text-[var(--text-secondary)] hover:text-white"
        >
          <X className="h-5 w-5" />
        </button>
      </div>

      <nav
        className="flex-1 overflow-y-auto px-3 py-4 space-y-5 [scrollbar-width:none] [-ms-overflow-style:none] [&::-webkit-scrollbar]:hidden"
        aria-label="Sidebar Navigation"
      >
        {sections.map((section) => {
          const items = visibleItems.filter((i) => i.section === section);
          if (items.length === 0) return null;
          return (
            <div key={section}>
              {!collapsed && (
              <p className="px-3 mb-1.5 text-xs font-semibold text-[var(--text-muted)]">
                {t[sectionLabelKeys[section]]}
              </p>
              )}
              <ul className="space-y-0.5">
                {items.map((item) => {
                  const active = pathname === item.href || pathname.startsWith(`${item.href}/`);
                  return (
                    <li key={item.href}>
                      <Link
                        href={item.href}
                        title={collapsed ? (item.title ?? t[item.key]) : undefined}
                        onClick={() => setMobileNavOpen(false)}
                        className={`sakuga-spring-tap flex items-center gap-2.5 rounded-xl px-3 py-2.5 text-sm font-medium transition-colors ${
                          active
                            ? 'bg-[#0145C9] text-white font-semibold'
                            : 'text-[var(--text-secondary)] hover:text-[var(--text-primary)] hover:bg-[var(--bg-surface-subtle)]'
                        }`}
                      >
                        <span className={`shrink-0 ${active ? 'text-[#15E7CA]' : 'text-[var(--text-secondary)]'}`}>
                          {item.icon}
                        </span>
                        {!collapsed && <span className="truncate">{item.title ?? t[item.key]}</span>}
                      </Link>
                    </li>
                  );
                })}
              </ul>
            </div>
          );
        })}
      </nav>

      <div
        className="p-3.5 border-t border-[var(--border-subtle)]"
        style={{ backgroundColor: 'var(--bg-surface-subtle)' }}
      >
        <div className="flex items-center gap-2.5">
          <div className="h-8 w-8 rounded-full bg-[var(--bg-surface-subtle)] border border-[var(--border-strong)] flex items-center justify-center text-xs font-bold text-[var(--text-secondary)] shrink-0">
            {session.fullName.slice(0, 2).toUpperCase()}
          </div>
          {!collapsed && (
          <div className="min-w-0">
            <p className="text-xs font-semibold text-[var(--text-primary)] truncate">
              {session.fullName}
            </p>
            <p className="text-[11px] text-[var(--text-muted)] flex items-center gap-1 truncate">
              <Activity className="h-3 w-3 text-emerald-500 shrink-0" />
              {session.primaryRole}
            </p>
          </div>
          )}
        </div>
      </div>
    </div>
  );

  return (
    <div
      className="min-h-screen flex"
      style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-primary)' }}
    >
      {/* Desktop Fixed Sidebar */}
      <aside className={`hidden lg:block shrink-0 border-r border-[var(--border-subtle)] transition-all duration-200 ${sidebarCollapsed ? 'w-[68px]' : 'w-64'}`}>
        <div className="sticky top-0 h-screen">{renderSidebarContent(sidebarCollapsed)}</div>
      </aside>

      {/* Mobile Drawer Sidebar */}
      {mobileNavOpen && (
        <div className="fixed inset-0 z-50 lg:hidden flex">
          <div className="w-64 h-full shadow-sm border-r border-[var(--border-subtle)]">{renderSidebarContent(false)}</div>
          <div className="flex-1 bg-black/50 backdrop-blur-xs" onClick={() => setMobileNavOpen(false)} />
        </div>
      )}

      {/* Main Content Workspace */}
      <div className="flex-1 min-w-0 flex flex-col" style={{ backgroundColor: 'var(--bg-canvas)' }}>
        <TopBar onOpenMobileNav={() => setMobileNavOpen(true)} />
        <main className="flex-1 p-4 lg:p-6 max-w-[1480px] w-full mx-auto">
          {children}
        </main>
        <PlatformFooter />
      </div>
    </div>
  );
}

