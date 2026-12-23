'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import {
  ArrowRight,
  Search,
  Smartphone,
} from 'lucide-react';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { PublicPageShell } from '../components/PublicPageShell';
import { PUBLIC_SERVICES, type PublicServiceDetail } from '../data/services-catalog-data';

export function ServicesCatalogScreen({
  services = PUBLIC_SERVICES,
}: {
  services?: PublicServiceDetail[];
}) {
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedBranch, setSelectedBranch] = useState<string>('ALL');

  useEffect(() => {
    try {
      const params = new URLSearchParams(window.location.search);
      const rawBranch = params.get('branch')?.trim().toUpperCase();
      if (rawBranch) {
        setSelectedBranch(rawBranch === 'CORP' ? 'BIZ' : rawBranch);
      }
      const rawQ = params.get('q')?.trim();
      if (rawQ) {
        setSearchQuery(rawQ);
      }
    } catch {
      // Ignore SSR/non-browser environments
    }
  }, []);

  useEffect(() => {
    try {
      const params = new URLSearchParams(window.location.search);
      const rawBranch = params.get('branch')?.trim().toUpperCase();
      if (rawBranch) {
        setSelectedBranch(rawBranch === 'CORP' ? 'BIZ' : rawBranch);
      }
      const rawQ = params.get('q')?.trim();
      if (rawQ) {
        setSearchQuery(rawQ);
      }
    } catch {
      // Ignore SSR/non-browser environments
    }
  }, []);
  const activeBranches = Array.from(
    new Map(services.map((service) => [service.branchCode, service.branchNameEn])).entries(),
  );

  const filteredServices = services.filter((s) => {
    const matchesBranch = selectedBranch === 'ALL' || s.branchCode === selectedBranch;
    const query = searchQuery.trim().toLowerCase();
    if (!query) return matchesBranch;

    const matchesName =
      s.nameEn.toLowerCase().includes(query) ||
      s.categoryNameEn.toLowerCase().includes(query) ||
      s.summaryEn.toLowerCase().includes(query);

    return matchesBranch && matchesName;
  });

  return (
    <PublicPageShell>
      {(t) => (
        <div className="space-y-12 pb-16 sm:pb-24">
          {/* Header */}
          <section className="relative px-4 sm:px-6 lg:px-8 pt-6 pb-12 sm:pt-8 sm:pb-16 overflow-hidden">
            <HeroAtmosphere dark={t.dark} variant="subpage" />
            <div className="max-w-4xl mx-auto text-center space-y-4 relative z-10">
              <h1 className="font-heading font-extrabold text-3xl sm:text-5xl lg:text-6xl tracking-tight text-neutral-900 dark:text-white">
                Published Trade Services
                <span className="block mt-1 sm:mt-2 bg-gradient-to-r from-[#003399] via-[#3898EC] to-[#15E7CA] bg-clip-text text-transparent">
                  SKAVIA Catalog
                </span>
              </h1>

              <p className="mt-4 text-base sm:text-lg max-w-2xl mx-auto leading-relaxed text-neutral-600 dark:text-neutral-400">
                These listings are published from SKAVIA&apos;s catalog. A listed base price is shown only when approved for public display; availability and final scope are confirmed for each request.
              </p>
            </div>
          </section>

          {/* Controls: Search and Branch Filters */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto space-y-4">
              {/* Search Bar */}
              <div className="relative max-w-xl mx-auto">
                <Search className="absolute left-4 top-1/2 -translate-y-1/2 h-4 w-4 text-slate-400" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="Search published services or categories..."
                  className={`w-full pl-11 pr-4 py-3 rounded-2xl border text-xs sm:text-sm outline-none transition-all ${
                    t.dark
                      ? 'bg-slate-900/90 border-slate-800 text-white placeholder-slate-500 focus:border-[#15E7CA]'
                      : 'bg-white border-slate-200 text-slate-900 placeholder-slate-400 focus:border-[var(--brand-primary)]'
                  }`}
                />
              </div>

              {/* Branch Filter Pills */}
              <div className="flex items-center justify-center flex-wrap gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setSelectedBranch('ALL')}
                  className={`px-3.5 py-1.5 rounded-full text-xs font-semibold transition-all ${
                    selectedBranch === 'ALL'
                      ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                      : t.dark
                      ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                      : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                  }`}
                >
                  All Trades
                </button>

                {activeBranches.map(([code, name]) => (
                  <button
                    key={code}
                    type="button"
                    onClick={() => setSelectedBranch(code)}
                    className={`px-3 py-1.5 rounded-full text-xs font-medium transition-all ${
                      selectedBranch === code
                        ? 'bg-[var(--brand-primary)] text-[var(--on-brand-primary)] shadow-md'
                        : t.dark
                        ? 'bg-slate-900/60 border border-slate-800 text-slate-300 hover:bg-slate-800'
                        : 'bg-white border border-slate-200 text-slate-700 hover:bg-slate-50'
                    }`}
                  >
                    <span>{name}</span>
                  </button>
                ))}
              </div>
            </div>
          </section>

          {/* Service Cards Grid */}
          <section className="px-4 sm:px-6 lg:px-8">
            <div className="max-w-6xl mx-auto">
              {filteredServices.length === 0 ? (
                <div className={`text-center py-16 px-4 rounded-3xl border ${t.railBorder} ${t.cardBg}`}>
                  <p className={`text-base font-semibold ${t.textPrimary}`}>
                    No published services found
                  </p>
                  <p className={`text-sm mt-1 max-w-md mx-auto ${t.textSecondary}`}>
                    {services.length === 0
                      ? 'There are no public service listings yet. Please check again later.'
                      : 'No published listing matches your search. Try another search or branch.'}
                  </p>
                  {(selectedBranch !== 'ALL' || searchQuery.trim() !== '') && (
                    <button
                      type="button"
                      onClick={() => {
                        setSelectedBranch('ALL');
                        setSearchQuery('');
                      }}
                      className="mt-5 inline-flex items-center gap-2 rounded-full bg-[var(--brand-primary)] px-5 py-2 text-xs font-semibold text-[var(--on-brand-primary)] transition hover:brightness-110"
                    >
                      Reset filters
                    </button>
                  )}
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                  {filteredServices.map((service) => (
                    <div
                      key={service.slug}
                      className={`rounded-3xl border p-6 flex flex-col justify-between transition-all hover:border-[#15E7CA]/40 hover:shadow-xl ${t.railBorder} ${t.cardBg}`}
                    >
                      <div className="space-y-4">
                        {/* Listing source */}
                        <div className="flex items-center justify-between gap-2">
                          <span
                            className="inline-flex items-center gap-1 text-[11px] font-mono-code font-semibold px-2.5 py-0.5 rounded-full"
                            style={{
                              backgroundColor: service.branchCode === 'TECH' ? '#3898EC15' : '#15E7CA15',
                              color: service.branchCode === 'TECH' ? '#3898EC' : '#15E7CA',
                            }}
                          >
                            <span>{service.branchCode}</span> &middot;{' '}
                            <span>{service.branchNameEn}</span>
                          </span>

                          <span className="text-[11px] font-mono-code text-slate-400">Published listing</span>
                        </div>

                        {/* Title & Description */}
                        <div>
                          <h3 className={`text-lg font-bold leading-snug ${t.textPrimary}`}>
                            {service.nameEn}
                          </h3>
                          <p className={`text-xs mt-2 leading-relaxed ${t.textSecondary}`}>
                            {service.summaryEn}
                          </p>
                        </div>

                        {/* Pricing Highlight */}
                        <div
                          className={`p-3.5 rounded-2xl border ${
                            t.dark ? 'border-slate-800 bg-slate-900/50' : 'border-slate-200 bg-slate-50'
                          }`}
                        >
                          <div className="flex items-center justify-between">
                            <span className="text-[11px] font-mono-code uppercase tracking-wider text-slate-400">
                              {service.isPricePublic ? 'Published base price' : 'Price'}
                            </span>
                            <span className="text-sm font-bold font-mono-code text-[var(--brand-primary)] dark:text-[#15E7CA]">
                              {service.priceRangeEn}
                            </span>
                          </div>
                        </div>

                      </div>

                      {/* Card Action Links */}
                      <div className="pt-6 border-t mt-6 flex items-center justify-between gap-3" style={{ borderColor: 'var(--border-subtle)' }}>
                        <Link
                          href={`/services-catalog/${service.slug}`}
                          className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--brand-primary)] dark:text-[var(--brand-primary)] hover:underline"
                        >
                          <span>Service details</span>
                          <ArrowRight className="h-3 w-3" />
                        </Link>

                        <Link
                          href="/download"
                          className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-full text-xs font-semibold text-[var(--on-brand-primary)] bg-[var(--brand-primary)] hover:brightness-110 shadow-sm transition"
                        >
                          <Smartphone className="h-3 w-3" />
                          <span>Request in App</span>
                        </Link>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </section>

        </div>
      )}
    </PublicPageShell>
  );
}
