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
import { useTranslation } from '@/lib/l10n/LanguageContext';

export function RolePortalOverview({
  portalTitle,
  portalTitleBn,
  portalSubtitle,
  portalSubtitleBn,
  roleTag,
  roleTagBn,
}: {
  portalTitle: string;
  portalTitleBn: string;
  portalSubtitle: string;
  portalSubtitleBn: string;
  roleTag: string;
  roleTagBn: string;
}) {
  const { session } = useAdminSession();
  const { isBengali } = useTranslation();

  const quickActions = [
    {
      label: isBengali ? 'অ্যাডমিন পরিচালনা' : 'Admin Governance',
      href: '/admins',
      show: session.isPrimarySuperAdmin,
      icon: <Wrench className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'নিরাপত্তা ও অডিট' : 'Security & Audit',
      href: '/security',
      show: session.isPrimarySuperAdmin,
      icon: <Shield className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'এপিকে রিলিজ' : 'APK Releases',
      href: '/releases',
      show: session.isPrimarySuperAdmin,
      icon: <PackageCheck className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'অর্থ ও পেআউট' : 'Finance & Payouts',
      href: '/finance',
      show: session.effectivePermissions.includes('payment.view'),
      icon: <CreditCard className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'সহায়তা ও হেল্পলাইন' : 'Support & Helpline',
      href: '/support',
      show: session.effectivePermissions.includes('complaint.view'),
      icon: <Headphones className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'এইচআর ও স্টাফ' : 'HR & Staff',
      href: '/hr',
      show: session.isPrimarySuperAdmin || session.effectivePermissions.includes('admin.view'),
      icon: <Users className="h-4 w-4" />,
    },
    {
      label: isBengali ? 'শাখাসমূহ' : 'Branches',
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
            {isBengali ? roleTagBn : roleTag}
          </span>
          <h1 className="text-xl font-bold tracking-tight mt-2 text-neutral-950 dark:text-white">
            {isBengali ? portalTitleBn : portalTitle}
          </h1>
          <p className="text-xs text-neutral-500 dark:text-neutral-400 mt-0.5">
            {isBengali ? portalSubtitleBn : portalSubtitle}
          </p>
          {session.branchScoped && (
            <p className="text-xs font-medium text-amber-600 dark:text-amber-400 mt-1">
              {isBengali ? 'শাখার পরিধি:' : 'Branch Scope:'}{' '}
              {session.assignedBranches.map((b) => b.name).join(', ') || (isBengali ? 'কোনো শাখা নির্ধারিত নেই' : 'No branches assigned')}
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
