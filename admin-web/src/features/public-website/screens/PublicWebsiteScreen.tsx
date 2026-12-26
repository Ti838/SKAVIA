'use client';

import type { PublicLiveSnapshot } from '@/server/public/public-live-snapshot';
import {
  HomeAudiences,
  HomeBranches,
  HomeHelp,
  HomeHero,
  HomePayment,
  HomeSteps,
} from '../components/HomeSections';
import { PublicPageShell } from '../components/PublicPageShell';

export function PublicWebsiteScreen({ liveSnapshot }: { liveSnapshot?: PublicLiveSnapshot }) {
  return (
    <PublicPageShell>
      {() => (
        <>
          <HomeHero />
          <HomeBranches liveBranches={liveSnapshot?.branches} />
          <HomeSteps />
          <HomePayment />
          <HomeAudiences />
          <HomeHelp supportHelpline={liveSnapshot?.supportHelpline} />
        </>
      )}
    </PublicPageShell>
  );
}
