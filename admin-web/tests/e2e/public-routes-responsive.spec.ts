import { expect, test } from '@playwright/test';
import fs from 'node:fs';
import path from 'node:path';

const VIEWPORTS = [
  { name: 'mobile-320', width: 320, height: 568 },
  { name: 'mobile-360', width: 360, height: 800 },
  { name: 'mobile-390', width: 390, height: 844 },
  { name: 'mobile-430', width: 430, height: 932 },
  { name: 'tablet-600', width: 600, height: 960 },
  { name: 'tablet-768', width: 768, height: 1024 },
  { name: 'tablet-1024', width: 1024, height: 768 },
  { name: 'laptop-1280', width: 1280, height: 800 },
  { name: 'laptop-1366', width: 1366, height: 768 },
  { name: 'desktop-1440', width: 1440, height: 900 },
  { name: 'desktop-1600', width: 1600, height: 900 },
  { name: 'desktop-1920', width: 1920, height: 1080 },
  { name: 'ultrawide-2560', width: 2560, height: 1440 },
];

const SCREENSHOT_VIEWPORTS = new Set([
  'mobile-320',
  'tablet-768',
  'desktop-1440',
  'ultrawide-2560',
]);

const SCREENSHOT_DIR =
  'C:/Users/Hp/.gemini/antigravity/brain/47bd6903-7918-4c07-a8de-74b97df4527f/scratch/screenshots';

test.describe('SKAVIA Public Routes, Responsive & Theme Verification', () => {
  test('all 8 branch pages, pricing calculator, policy pages, and ?branch=AGRI deep-link render without overflow and persist theme', async ({
    page,
  }) => {
    const branchRoutes = [
      '/branches/home',
      '/branches/technical',
      '/branches/agri',
      '/branches/logi',
      '/branches/digi',
      '/branches/biz',
      '/branches/cons',
      '/branches/evnt',
    ];

    for (const route of branchRoutes) {
      const res = await page.goto(route);
      expect(res?.status()).toBe(200);
      await expect(page.locator('h1')).toBeVisible();
      const overflow = await page.evaluate(
        () => document.documentElement.scrollWidth > window.innerWidth
      );
      expect(overflow, `Overflow on ${route}`).toBe(false);
    }

    // Legacy CORP -> BIZ redirect
    await page.goto('/branches/corp');
    await expect(page).toHaveURL(/\/branches\/biz$/);

    // Pricing calculator interactive test (85/15/0 rule)
    await page.goto('/pricing');
    await expect(page.getByRole('heading', { name: /Pricing & Platform Fees/i })).toBeVisible();
    const quoteInput = page.locator('#quote-bdt-input');
    await quoteInput.fill('10000');
    await expect(page.getByText('৳8,500')).toBeVisible();
    await expect(page.getByText('৳1,500')).toBeVisible();

    // Policy pages
    await page.goto('/refund-policy');
    await expect(page.getByRole('heading', { name: /Refund & Cancellation Policy/i })).toBeVisible();
    await page.goto('/community-guidelines');
    await expect(page.getByRole('heading', { name: /Community Guidelines/i })).toBeVisible();
    await page.goto('/cookie-policy');
    await expect(page.locator('h1')).toBeVisible();

    // Deep-link ?branch=AGRI on services-catalog
    await page.goto('/services-catalog?branch=AGRI');
    await expect(page.getByRole('heading', { name: /Published Trade Services/i })).toBeVisible();

    // Theme toggle light <-> dark check + reload persistence
    const darkToggle = page.getByRole('button', { name: /dark/i }).first();
    if (await darkToggle.isVisible()) {
      await darkToggle.click();
      await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
      fs.mkdirSync(SCREENSHOT_DIR, { recursive: true });
      await page.screenshot({
        path: path.join(SCREENSHOT_DIR, 'catalog-dark-desktop.png'),
        fullPage: false,
      });
      await page.reload();
      await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
    }
  });

  for (const vp of VIEWPORTS) {
    test(`zero horizontal overflow & visible nav controls across public & login routes on ${vp.name} (${vp.width}x${vp.height})`, async ({
      page,
    }) => {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      const routes = [
        '/',
        '/our-branches',
        '/pricing',
        '/branches/agri',
        '/services-catalog',
        '/download',
        '/login',
        '/super-admin',
      ];

      for (const routePath of routes) {
        const res = await page.goto(routePath);
        expect(res?.status(), `Unexpected status for ${routePath}`).toBeLessThan(400);
        const overflow = await page.evaluate(
          () => document.documentElement.scrollWidth > window.innerWidth
        );
        expect(overflow, `Overflow detected on ${routePath} at ${vp.name}`).toBe(false);

        if (routePath === '/' && vp.width < 1024) {
          const menuBtn = page.getByRole('button', { name: 'Open navigation menu' });
          await expect(menuBtn).toBeVisible();
          const box = await menuBtn.boundingBox();
          expect(box, `Menu button bounding box missing at ${vp.name}`).not.toBeNull();
          expect(
            box!.x + box!.width,
            `Menu button clipped past right edge at ${vp.name}`
          ).toBeLessThanOrEqual(vp.width);
        }

        if (SCREENSHOT_VIEWPORTS.has(vp.name) && (routePath === '/' || routePath === '/login')) {
          fs.mkdirSync(SCREENSHOT_DIR, { recursive: true });
          const safeRoute = routePath === '/' ? 'home' : routePath.replace(/\//g, '_').replace(/^_/, '');
          await page.screenshot({
            path: path.join(SCREENSHOT_DIR, `${safeRoute}-${vp.name}.png`),
            fullPage: false,
          });
        }
      }
    });
  }
});