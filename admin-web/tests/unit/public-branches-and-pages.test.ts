import { describe, expect, it } from 'vitest';
import sitemap from '@/app/sitemap';
import {
  BRANCH_LANDING_MAP,
  getBranchSlugForCode,
} from '@/features/public-website/data/branch-landing-data';

describe('SKAVIA Public Branches, Legacy CORP->BIZ & Sitemap Completeness', () => {
  it('resolves all 8 SKAVIA branches and legacy CORP->BIZ mapping', () => {
    expect(getBranchSlugForCode('HOME')).toBe('home');
    expect(getBranchSlugForCode('TECH')).toBe('technical');
    expect(getBranchSlugForCode('AGRI')).toBe('agri');
    expect(getBranchSlugForCode('LOGI')).toBe('logi');
    expect(getBranchSlugForCode('DIGI')).toBe('digi');
    expect(getBranchSlugForCode('BIZ')).toBe('biz');
    expect(getBranchSlugForCode('CORP')).toBe('biz');
    expect(getBranchSlugForCode('CONS')).toBe('cons');
    expect(getBranchSlugForCode('EVNT')).toBe('evnt');
  });

  it('provides structured landing metadata for AGRI, LOGI, DIGI, BIZ, CONS, and EVNT', () => {
    expect(Object.keys(BRANCH_LANDING_MAP).sort()).toEqual([
      'agri',
      'biz',
      'cons',
      'digi',
      'evnt',
      'logi',
    ]);
    for (const meta of Object.values(BRANCH_LANDING_MAP)) {
      expect(meta.safeguards.length).toBeGreaterThanOrEqual(3);
      expect(meta.summary.length).toBeGreaterThan(20);
    }
  });

  it('includes all 8 branches, pricing, refund policy, and community guidelines in sitemap.xml', () => {
    const urls = sitemap().map((entry) => entry.url);
    const expectedPaths = [
      '/branches/home',
      '/branches/technical',
      '/branches/agri',
      '/branches/logi',
      '/branches/digi',
      '/branches/biz',
      '/branches/cons',
      '/branches/evnt',
      '/pricing',
      '/refund-policy',
      '/community-guidelines',
      '/cookie-policy',
    ];
    for (const p of expectedPaths) {
      expect(urls.some((u) => u.endsWith(p))).toBe(true);
    }
  });
});
