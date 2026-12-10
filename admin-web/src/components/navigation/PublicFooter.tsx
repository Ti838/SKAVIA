'use client';

import Image from 'next/image';
import Link from 'next/link';
import { BadgeCheck, KeyRound, ShieldCheck, Smartphone } from 'lucide-react';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';

export function PublicFooter() {
  const branches = [
    { code: 'HOME', name: 'SKAVIA Home', desc: 'Plumbing & sanitary', href: '/branches/home' },
    { code: 'TECH', name: 'SKAVIA Technical', desc: 'HVAC & electrical', href: '/branches/technical' },
    { code: 'AGRI', name: 'SKAVIA Agriculture', desc: 'Irrigation & automation', href: '/services-catalog' },
    { code: 'LOGI', name: 'SKAVIA Logistics', desc: 'Transport & tool supply', href: '/services-catalog' },
    { code: 'DIGI', name: 'SKAVIA Digital', desc: 'IP CCTV & POS networking', href: '/services-catalog' },
    { code: 'BIZ', name: 'SKAVIA Business', desc: 'Turnkey commercial fit-outs', href: '/business' },
    { code: 'CONS', name: 'SKAVIA Construction', desc: 'Civil renovation & partitions', href: '/services-catalog' },
    { code: 'EVNT', name: 'SKAVIA Events', desc: 'Staging & power grids', href: '/services-catalog' },
  ];

  return (
    <footer
      className="border-t py-16 px-4 sm:px-6 lg:px-8 transition-colors"
      style={{
        backgroundColor: 'var(--bg-surface)',
        color: 'var(--text-secondary)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      <div className="max-w-7xl mx-auto space-y-12">
        {/* Main 5-Column Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-8">
          {/* Brand Column */}
          <div className="lg:col-span-2 space-y-4">
            <Link href="/" className="inline-flex items-center gap-2.5">
              <SkaviaBrandMark variant="emblem" size={30} />
              <div className="flex flex-col">
                <span className="font-heading font-extrabold text-base tracking-tight text-[var(--text-primary)]">
                  SKAVIA
                </span>
                <span className="text-[10px] font-mono tracking-wider text-[var(--text-muted)] uppercase">
                  Workforce &amp; Services
                </span>
              </div>
            </Link>

            <p className="text-xs leading-relaxed max-w-sm text-[var(--text-secondary)]">
              Accountable on-demand trade maintenance and commercial workforce platform.
              Operates across 8 internal specialization branches with NID &amp; skill review,
              4-digit arrival OTP handshakes, and SSLCommerz verified checkout.
            </p>

            <div className="pt-2 flex flex-wrap gap-2 text-[11px] font-mono text-neutral-500">
              <span className="inline-flex items-center gap-1 rounded-md border border-[var(--border-subtle)] px-2 py-0.5 bg-[var(--bg-surface-subtle)] text-[var(--text-muted)]">
                <ShieldCheck className="h-3 w-3 text-teal-600 dark:text-teal-400" /> NID Verified
              </span>
              <span className="inline-flex items-center gap-1 rounded-md border border-[var(--border-subtle)] px-2 py-0.5 bg-[var(--bg-surface-subtle)] text-[var(--text-muted)]">
                <KeyRound className="h-3 w-3 text-blue-600 dark:text-blue-400" /> 4-Digit Arrival OTP
              </span>
              <span className="inline-flex items-center gap-1 rounded-md border border-[var(--border-subtle)] px-2 py-0.5 bg-[var(--bg-surface-subtle)] text-[var(--text-muted)]">
                <BadgeCheck className="h-3 w-3 text-amber-600 dark:text-amber-400" /> SSLCommerz Verified
              </span>
            </div>

            {/* Parent Organization Endorsement: BITA STUDIO */}
            <div className="pt-2">
              <a
                href="https://bita-studio.vercel.app/"
                target="_blank"
                rel="noopener noreferrer"
                className="group inline-flex items-center gap-3 rounded-2xl border border-[var(--border-subtle)] p-2.5 bg-[var(--bg-surface-subtle)] hover:border-[var(--brand-primary)]/50 transition-all shadow-xs"
              >
                <Image
                  src="/images/bita-studio-logo.png"
                  alt="BITA STUDIO"
                  width={36}
                  height={36}
                  className="h-8 w-auto object-contain transition-transform group-hover:scale-105"
                />
                <div className="flex flex-col">
                  <span className="text-[10px] font-mono tracking-wider uppercase text-[var(--text-muted)] group-hover:text-[var(--brand-primary)] transition-colors font-medium">
                    A Product of BITA STUDIO
                  </span>
                  <span className="text-xs font-bold text-[var(--text-primary)]">
                    Building Ideas. Engineering the Future.
                  </span>
                </div>
              </a>
            </div>
          </div>

          {/* 8 Specialization Branches */}
          <div className="space-y-3">
            <p className="text-xs font-mono uppercase tracking-wider font-semibold text-[var(--text-primary)]">
              Specialized Branches
            </p>
            <ul className="space-y-2 text-xs">
              {branches.map((b) => (
                <li key={b.code}>
                  <Link
                    href={b.href}
                    className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors"
                  >
                    {b.name}
                  </Link>
                </li>
              ))}
            </ul>
          </div>

          {/* Solutions & Discovery */}
          <div className="space-y-3">
            <p className="text-xs font-mono uppercase tracking-wider font-semibold text-[var(--text-primary)]">
              Platform &amp; Services
            </p>
            <ul className="space-y-2 text-xs">
              <li>
                <Link href="/services-catalog" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Trade Services Catalog
                </Link>
              </li>
              <li>
                <Link href="/how-it-works" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  How It Works (4 Steps)
                </Link>
              </li>
              <li>
                <Link href="/experience" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Customer Trust &amp; Safety
                </Link>
              </li>
              <li>
                <Link href="/business" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Enterprise Turnkey SLAs
                </Link>
              </li>
              <li>
                <Link href="/specialists" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Specialist 85% Earnings Charter
                </Link>
              </li>
              <li>
                <Link href="/download" className="inline-flex items-center gap-1 font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline">
                  <Smartphone className="h-3 w-3" />
                  <span>Download Mobile APK</span>
                </Link>
              </li>
            </ul>
          </div>

          {/* Governance & Support */}
          <div className="space-y-3">
            <p className="text-xs font-mono uppercase tracking-wider font-semibold text-[var(--text-primary)]">
              Governance &amp; Support
            </p>
            <ul className="space-y-2 text-xs">
              <li>
                <Link href="/about" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  About SKAVIA
                </Link>
              </li>
              <li>
                <Link href="/careers" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Careers &amp; Open Roles
                </Link>
              </li>
              <li>
                <Link href="/contact" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Operations Command Desk
                </Link>
              </li>
              <li>
                <Link href="/faq" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Knowledge Base &amp; FAQ
                </Link>
              </li>
              <li>
                <Link href="/privacy" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Privacy Policy
                </Link>
              </li>
              <li>
                <Link href="/terms" className="text-[var(--text-secondary)] hover:text-[var(--text-primary)] transition-colors">
                  Terms &amp; Conditions
                </Link>
              </li>
            </ul>
          </div>
        </div>

        {/* Bottom Bar: Copyright and BITA STUDIO Engineering Backing */}
        <div className="pt-8 border-t border-[var(--border-subtle)] flex flex-col sm:flex-row items-center justify-between gap-4 text-xs text-[var(--text-muted)]">
          <div className="flex flex-wrap items-center gap-4">
            <p>© {new Date().getFullYear()} SKAVIA. Headquartered in Dhaka, Bangladesh.</p>
          </div>
          <a
            href="https://bita-studio.vercel.app/"
            target="_blank"
            rel="noopener noreferrer"
            className="group inline-flex items-center gap-2 hover:opacity-100 transition"
          >
            <span className="text-[11px] text-[var(--text-muted)] group-hover:text-[var(--brand-primary)] transition-colors">
              Engineered by
            </span>
            <span className="text-xs font-extrabold text-[var(--text-secondary)] group-hover:text-[var(--brand-primary)] transition-colors">
              BITA STUDIO
            </span>
          </a>
        </div>
      </div>
    </footer>
  );
}
