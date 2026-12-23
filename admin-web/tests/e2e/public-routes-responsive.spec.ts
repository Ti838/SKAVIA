import { expect, test } from '@playwright/test';

const VIEWPORTS = [
  { name: 'mobile-360', width: 360, height: 800 },
  { name: 'tablet-768', width: 768, height: 1024 },
  { name: 'desktop-1440', width: 1440, height: 900 },
  { name: 'ultrawide-1920', width: 1920, height: 1080 },
];

test.describe('SKAVIA Public Routes, Responsive & Theme Verification', () => {
  test('all 8 branch pages, pricing calculator, policy pages, and ?branch=AGRI deep-link render without overflow', async ({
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
      expect(overflow).toBe(false);
    }

    // Legacy CORP -> BIZ redirect
    await page.goto('/branches/corp');
    await expect(page).toHaveURL(/\/branches\/biz$/);

    // Pricing calculator interactive test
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

    // Deep-link ?branch=AGRI on services-catalog
    await page.goto('/services-catalog?branch=AGRI');
    await expect(page.getByRole('heading', { name: /Published Trade Services/i })).toBeVisible();

    // Theme toggle light <-> dark check
    const darkToggle = page.getByRole('button', { name: /dark/i }).first();
    if (await darkToggle.isVisible()) {
      await darkToggle.click();
      await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
    }
  });

  for (const vp of VIEWPORTS) {
    test(`zero horizontal overflow on ${vp.name} (${vp.width}x${vp.height})`, async ({ page }) => {
      await page.setViewportSize({ width: vp.width, height: vp.height });
      for (const path of ['/', '/our-branches', '/pricing', '/branches/agri', '/download']) {
        await page.goto(path);
        const overflow = await page.evaluate(
          () => document.documentElement.scrollWidth > window.innerWidth
        );
        expect(overflow, `Overflow detected on ${path} at ${vp.name}`).toBe(false);
      }
    });
  }
});
