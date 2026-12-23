import { test, expect } from '@playwright/test';
import fs from 'node:fs';
import path from 'node:path';

const ROUTES = [
  '/',
  '/about',
  '/how-it-works',
  '/our-branches',
  '/branches/home',
  '/branches/technical',
  '/branches/agri',
  '/branches/logi',
  '/branches/digi',
  '/branches/biz',
  '/branches/cons',
  '/branches/evnt',
  '/services-catalog',
  '/pricing',
  '/specialists',
  '/business',
  '/careers',
  '/experience',
  '/faq',
  '/contact',
  '/download',
  '/privacy',
  '/terms',
  '/refund-policy',
  '/community-guidelines',
  '/cookie-policy',
  '/login',
  '/super-admin-login',
  '/company-admin-login',
  '/branch-manager-login',
  '/staff-login',
];

const OUT_DIR = 'C:/Users/Hp/.gemini/antigravity/brain/47bd6903-7918-4c07-a8de-74b97df4527f/scratch/screenshots/sweep';

test.setTimeout(180000);
test('exhaustive public + auth visual & overflow sweep (light + dark, 320/768/1440)', async ({ page }) => {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  const vps = [
    { name: '320', width: 320, height: 568 },
    { name: '768', width: 768, height: 1024 },
    { name: '1440', width: 1440, height: 900 },
  ];
  const failures: string[] = [];

  for (const vp of vps) {
    await page.setViewportSize({ width: vp.width, height: vp.height });
    for (const theme of ['light', 'dark'] as const) {
      await page.addInitScript((t) => {
        try { localStorage.setItem('skavia-theme', t); localStorage.setItem('theme', t); } catch {}
      }, theme);
      for (const route of ROUTES) {
        const res = await page.goto(route, { waitUntil: 'domcontentloaded' });
        await page.evaluate((t) => {
          document.documentElement.setAttribute('data-theme', t);
          if (t === 'dark') document.documentElement.classList.add('dark');
          else document.documentElement.classList.remove('dark');
        }, theme);
        const status = res?.status() ?? 0;
        if (status >= 400) failures.push(`${route} [${vp.name}/${theme}] HTTP ${status}`);
        const overflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
        if (overflow) failures.push(`${route} [${vp.name}/${theme}] HORIZONTAL OVERFLOW`);
        // Capture key representative screenshots across sections
        if (
          (vp.name === '320' && theme === 'light' && ['/about','/pricing','/services-catalog','/contact','/download','/staff-login'].includes(route)) ||
          (vp.name === '1440' && theme === 'dark' && ['/','/pricing','/branches/agri','/services-catalog','/login','/staff-login'].includes(route))
        ) {
          const slug = route === '/' ? 'home' : route.slice(1).replace(/\//g, '_');
          await page.screenshot({ path: path.join(OUT_DIR, `${slug}-${vp.name}-${theme}.png`), fullPage: false });
        }
      }
    }
  }
  expect(failures, failures.join('\n')).toEqual([]);
});