import { test, expect } from '@playwright/test';
import fs from 'node:fs';
import path from 'node:path';

const OUT_DIR = 'C:/Users/Hp/.gemini/antigravity/brain/47bd6903-7918-4c07-a8de-74b97df4527f/scratch/screenshots/dynamic';

test('dynamic & edge-case public routes render cleanly without overflow', async ({ page }) => {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  const viewports = [
    { name: '320', width: 320, height: 568 },
    { name: '1440', width: 1440, height: 900 },
  ];

  for (const vp of viewports) {
    await page.setViewportSize({ width: vp.width, height: vp.height });

    // 1. /verify/[token] with invalid/expired token
    const verifyRes = await page.goto('/verify/invalid-token-000');
    expect(verifyRes?.status()).toBe(200);
    await expect(page.getByRole('heading', { name: /Document Not Found or Unverified/i })).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth)).toBe(false);
    await page.screenshot({ path: path.join(OUT_DIR, `verify-invalid-${vp.name}.png`), fullPage: false });

    // 2. /services-catalog/[slug] with unavailable slug -> clean 404 page without overflow
    const slugRes = await page.goto('/services-catalog/non-existent-slug-999');
    expect(slugRes?.status()).toBe(404);
    expect(await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth)).toBe(false);

    // 3. /branches/[code] with invalid branch -> clean 404 without overflow
    const branchRes = await page.goto('/branches/unknown-branch-999');
    expect(branchRes?.status()).toBe(404);
    expect(await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth)).toBe(false);

    // 4. /access-denied & /desktop-auth
    for (const r of ['/access-denied', '/desktop-auth']) {
      const res = await page.goto(r);
      expect(res?.status()).toBeLessThan(400);
      expect(await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth)).toBe(false);
    }
    await page.screenshot({ path: path.join(OUT_DIR, `access-denied-${vp.name}.png`), fullPage: false });
  }
});