'use client';

import Link from 'next/link';
import {
  Building2,
  CreditCard,
  Headphones,
  PackageCheck,
  Shield,
  Users,
  Wrench,
} from 'lucide-react';
import DashboardScreen from '@/features/dashboard/DashboardScreen';
import { useAdminSession } from '@/components/shell/SessionProvider';

export function RolePortalOverview({
  portalTitle,
  portalSubtitle,
  roleTag,
}: {
  portalTitle: string;
  portalSubtitle: string;
  roleTag: string;
}) {
  const { session } = useAdminSession();

  const quickActions = [
    {
      label: 'Admin Governance',
      href: '/admins',
      show: session.isPrimarySuperAdmin,
      icon: <Wrench className="h-4 w-4" />,
    },
    {
      label: 'Security & Audit',
      href: '/security',
      show: session.isPrimarySuperAdmin,
      icon: <Shield className="h-4 w-4" />,
    },
    {
      label: 'APK Releases',
      href: '/releases',
      show: session.isPrimarySuperAdmin,
      icon: <PackageCheck className="h-4 w-4" />,
    },
    {
      label: 'Finance & Payouts',
      href: '/finance',
      show: session.effectivePermissions.includes('payment.view'),
      icon: <CreditCard className="h-4 w-4" />,
    },
    {
      label: 'Support & Helpline',
      href: '/support',
      show: session.effectivePermissions.includes('complaint.view'),
      icon: <Headphones className="h-4 w-4" />,
    },
    {
      label: 'HR & Staff',
      href: '/hr',
      show: session.isPrimarySuperAdmin || session.effectivePermissions.includes('admin.view'),
      icon: <Users className="h-4 w-4" />,
    },
    {
      label: 'Branches',
      href: '/branches',
      show: session.effectivePermissions.includes('branch.view'),
      icon: <Building2 className="h-4 w-4" />,
    },
  ].filter((a) => a.show);

  return (
    <div className="space-y-6">
      <div className="rounded-2xl border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] bg-white dark:bg-[var(--bg-surface)] p-5 flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div>
          <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-mono uppercase tracking-wider bg-blue-500/10 text-blue-700 dark:text-blue-400 border border-blue-500/20">
            {roleTag}
          </span>
          <h1 className="text-xl font-bold tracking-tight mt-2 text-neutral-950 dark:text-white">
            {portalTitle}
          </h1>
          <p className="text-xs text-neutral-500 dark:text-neutral-400 mt-0.5">
            {portalSubtitle}
          </p>
          {session.branchScoped && (
            <p className="text-xs font-medium text-amber-600 dark:text-amber-400 mt-1">
              Branch Scope:{' '}
              {session.assignedBranches.map((b) => b.name).join(', ') || 'No branches assigned'}
            </p>
          )}
        </div>

        <div className="flex flex-wrap gap-2">
          {quickActions.map((action) => (
            <Link
              key={action.href}
              href={action.href}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-semibold border border-[var(--border-subtle)] dark:border-[var(--border-subtle)] hover:bg-neutral-100 dark:hover:bg-neutral-900 transition-colors"
            >
              {action.icon}
              {action.label}
            </Link>
          ))}
        </div>
      </div>

      <DashboardScreen />
    </div>
  );
}
