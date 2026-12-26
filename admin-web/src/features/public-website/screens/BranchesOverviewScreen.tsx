'use client';

import { SakugaLink } from '@/components/sakuga';
import { HeroAtmosphere } from '../components/HeroAtmosphere';
import { HomeBranches } from '../components/HomeSections';
import { PublicPageShell } from '../components/PublicPageShell';
import type { DbBranchRow } from '../data/services-catalog-data';

export function BranchesOverviewScreen({ liveBranches = [] }: { liveBranches?: DbBranchRow[] }) {
  return (
    <PublicPageShell>
      {(t) => (
        <>
          <section className="relative overflow-hidden px-4 py-16 sm:px-6 sm:py-20 lg:px-8">
            <HeroAtmosphere dark={t.dark} variant="subpage" />
            <div className="relative z-10 mx-auto max-w-[76rem] space-y-4">
              <h1 className="max-w-4xl font-heading text-3xl font-bold tracking-tight text-white sm:text-5xl">
                SKAVIA branches
                <span className="mt-1 block sm:mt-2">for every kind of work.</span>
              </h1>
              <p className="max-w-2xl text-base leading-relaxed text-blue-100 sm:text-lg">
                Eight branches, each for one kind of work. Pick yours to see what we do.
              </p>
              <div className="pt-2">
                <SakugaLink
                  href="/download"
                  className="inline-flex min-h-12 items-center rounded-xl bg-white px-6 text-sm font-semibold text-[#0134AB] hover:bg-blue-50"
                >
                  Get the app to book
                </SakugaLink>
              </div>
            </div>
          </section>
          <HomeBranches liveBranches={liveBranches} />
        </>
      )}
    </PublicPageShell>
  );
}
