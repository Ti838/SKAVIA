import { expect, test } from '@playwright/test';

const EIGHT_BRANCH_CODES = [
  'AGRI',
  'BIZ',
  'CONS',
  'DIGI',
  'EVNT',
  'HOME',
  'LOGI',
  'TECH',
];

test.describe('SKAVIA 4-Surface Architecture E2E Security & UI', () => {
  test('public site shows branding, branches, download, legal routes, and no admin links', async ({
    page,
    request,
  }) => {
    await page.goto('/');
    await expect(page.getByRole('heading', { name: /Every Skilled Service\./i })).toBeVisible();
    await expect(page.getByAltText('SKAVIA Official Emblem').first()).toBeVisible();
    await expect(page.getByRole('link', { name: /Download Official Mobile App/i })).toBeVisible();

    // Branch display names are database-managed; verify the stable canonical codes.
    const branchSection = page.locator('#branches');
    const branchHeading = branchSection.getByRole('heading', {
      name: /^\d+ branches currently published$/,
    });
    await expect(branchHeading).toBeVisible();
    const displayedBranchCount = Number(
      (await branchHeading.textContent())?.match(/^\d+/)?.[0]
    );
    expect(Number.isInteger(displayedBranchCount)).toBe(true);
    await expect(branchSection.locator('article')).toHaveCount(displayedBranchCount);
    if (displayedBranchCount === 0) {
      await expect(
        branchSection.getByText(
          'No active branches are currently available in the service catalog.'
        )
      ).toBeVisible();
    } else if (displayedBranchCount === EIGHT_BRANCH_CODES.length) {
      for (const branchCode of EIGHT_BRANCH_CODES) {
        await expect(branchSection.getByText(branchCode, { exact: true })).toHaveCount(1);
      }
    }

    // Zero admin login or dashboard links on public site
    await expect(page.locator('a[href*="/login"], a[href*="/dashboard"], a[href*="/admins"]')).toHaveCount(0);

    // Legal pages accessible
    const healthResponse = await request.get('/api/health');
    const privacyLink = page.locator('footer').getByRole('link', { name: 'Privacy Policy' });
    await expect(privacyLink).toHaveAttribute('href', '/privacy');
    const termsLink = page.locator('footer').getByRole('link', { name: 'Terms & Conditions' });
    await expect(termsLink).toHaveAttribute('href', '/terms');
    await page.goto('/privacy');
    await expect(page).toHaveURL(/\/privacy$/);
    if (healthResponse.ok()) {
      await expect(page.getByRole('heading', { name: /Privacy Policy/i })).toBeVisible();
    } else {
      await expect(
        page.getByText('The current policy could not be loaded. Please retry later.')
      ).toBeVisible();
    }

    await page.goto('/terms');
    await expect(page).toHaveURL(/\/terms$/);
    if (healthResponse.ok()) {
      await expect(page.getByRole('heading', { name: /Terms/i })).toBeVisible();
    } else {
      await expect(
        page.getByText('The current policy could not be loaded. Please retry later.')
      ).toBeVisible();
    }

    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth > window.innerWidth
    );
    expect(overflow).toBe(false);
  });

  test('role-specific portal login routes stay separate without a portal chooser or public signup', async ({
    page,
  }) => {
    await page.goto('/login');
    await expect(page.getByRole('heading', { name: 'SKAVIA Super Admin Portal' })).toBeVisible();
    await expect(page.getByRole('link', { name: 'A product of BITA STUDIO' })).toBeVisible();
    await expect(page.getByLabel('Admin Email or Username')).toBeVisible();
    await expect(page.getByRole('textbox', { name: 'Password' })).toBeVisible();
    await expect(page.getByRole('button', { name: /Passkey \/ Biometric/i })).toBeVisible();
    await expect(page.getByRole('button', { name: /Google Workspace/i })).toBeVisible();
    await expect(page.getByText('Choose a SKAVIA Portal')).toHaveCount(0);
    await expect(
      page.locator(
        'a[href="/super-admin-login"], a[href="/company-admin-login"], a[href="/branch-manager-login"], a[href="/staff-login"]'
      )
    ).toHaveCount(0);
    await expect(page.getByRole('radio', { name: 'System' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to Bengali' }).click();
    await expect(page.getByRole('heading', { name: 'স্ক্যাভিয়া সুপার অ্যাডমিন পোর্টাল' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to English' }).click();
    await expect(page.getByRole('heading', { name: 'SKAVIA Super Admin Portal' })).toBeVisible();

    await page.goto('/super-admin-login');
    await expect(page.getByRole('heading', { name: 'SKAVIA Super Admin Governance' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to Bengali' }).click();
    await expect(page.getByRole('heading', { name: 'স্ক্যাভিয়া সুপার অ্যাডমিন গভর্ন্যান্স' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to English' }).click();
    await page.goto('/company-admin-login');
    await expect(page.getByRole('heading', { name: 'SKAVIA Company Admin' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to Bengali' }).click();
    await expect(page.getByRole('heading', { name: 'স্ক্যাভিয়া কোম্পানি অ্যাডমিন' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to English' }).click();
    await page.goto('/branch-manager-login');
    await expect(page.getByRole('heading', { name: 'SKAVIA Branch Manager' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to Bengali' }).click();
    await expect(page.getByRole('heading', { name: 'স্ক্যাভিয়া ব্রাঞ্চ ম্যানেজার' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to English' }).click();

    for (const [target, portal] of [
      ['/customer', 'Customer'],
      ['/worker', 'Worker'],
      ['/business-portal', 'Business'],
      ['/team-leader', 'Team Leader'],
    ] as const) {
      await page.goto(`/portal-login?target=${target}`);
      await expect(
        page.getByRole('heading', { name: `SKAVIA ${portal} Portal Sign-In` })
      ).toBeVisible();
      await expect(
        page.getByRole('button', { name: `Continue to ${portal} Portal` })
      ).toBeVisible();
      await expect(page.getByRole('link', { name: 'A product of BITA STUDIO' })).toBeVisible();
      await expect(page.getByRole('link', { name: 'Customer', exact: true })).toHaveCount(0);
    }

    await page.goto('/staff-login');
    await expect(page.getByRole('heading', { name: 'SKAVIA Staff & HR Portal' })).toBeVisible();
    await expect(page.getByLabel('Staff email')).toBeVisible();
    await expect(page.getByRole('textbox', { name: 'Password' })).toBeVisible();
    await expect(page.getByRole('link', { name: 'Admin portals' })).toHaveCount(0);
    await expect(page.getByRole('radio', { name: 'System' })).toBeVisible();
    await page.getByRole('button', { name: 'Show password' }).click();
    await expect(page.getByRole('textbox', { name: 'Password' })).toHaveAttribute('type', 'text');
    await page.getByRole('button', { name: 'Hide password' }).click();
    await expect(page.getByRole('textbox', { name: 'Password' })).toHaveAttribute('type', 'password');
    await page.getByRole('button', { name: 'Switch language to Bengali' }).click();
    await expect(page.getByRole('heading', { name: 'স্ক্যাভিয়া স্টাফ ও এইচআর পোর্টাল' })).toBeVisible();
    await page.getByRole('button', { name: 'Switch language to English' }).click();

    // No public self-signup routes on admin login
    await expect(page.getByText(/Create Account|Register Now/i)).toHaveCount(0);

    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth > window.innerWidth
    );
    expect(overflow).toBe(false);
  });

  test('/activate cleanly rejects missing or invalid invitation tokens', async ({ page }) => {
    await page.goto('/activate');
    await expect(page.getByText(/Invitation Unavailable/i)).toBeVisible();
    await expect(page.getByText(/No activation token found in this link/i)).toBeVisible();

    await page.goto('/activate?token=invalid_token_value_1234567890123456');
    await expect(page.getByText(/Invitation Unavailable/i)).toBeVisible();
    await expect(page.getByLabel('Confirm Password')).toHaveCount(0);
  });

  test('unauthenticated /dashboard redirects to /login without exposing portal chrome', async ({
    page,
  }) => {
    await page.goto('/dashboard');
    await expect(page).toHaveURL(/\/login$/);
    await expect(page.getByRole('heading', { name: 'SKAVIA Super Admin Portal' })).toBeVisible();
    // Unauthenticated /releases redirects to /login
    await page.goto('/releases');
    await expect(page).toHaveURL(/\/login$/);
  });

  test('all four portal workspaces reject unauthenticated visitors', async ({ page }) => {
    for (const [workspace, login] of [
      ['/super-admin', '/login'],
      ['/company-admin', '/login'],
      ['/branch-manager', '/login'],
      ['/staff', '/staff-login'],
      ['/hr', '/staff-login'],
    ] as const) {
      await page.goto(workspace);
      await expect(page).toHaveURL(new RegExp(`${login.replace('/', '\\/')}$`));
    }
  });

  test('protected API routes fail closed and www.skavia.com blocks admin surfaces', async ({
    request,
  }) => {
    for (const endpoint of [
      '/api/admin/dashboard',
      '/api/admin/customers',
      '/api/admin/workers',
      '/api/admin/verifications',
      '/api/admin/finance',
      '/api/admin/admins',
      '/api/admin/invitations',
      '/api/admin/security/overview',
      '/api/admin/releases',
    ]) {
      const res = await request.get(endpoint);
      expect([401, 503]).toContain(res.status());
      const body = await res.json();
      expect(body.error).toBeTruthy();
      expect(body.error.correlationId).toBeTruthy();
    }

    // Strict public hostname checks via Edge middleware
    const publicDashboard = await request.get('/dashboard', {
      headers: { 'x-forwarded-host': 'www.skavia.com' },
      maxRedirects: 0,
    });
    expect(publicDashboard.status()).toBe(404);

    const publicReleases = await request.get('/releases', {
      headers: { 'x-forwarded-host': 'www.skavia.com' },
      maxRedirects: 0,
    });
    expect(publicReleases.status()).toBe(404);

    const publicAdminApi = await request.get('/api/admin/dashboard', {
      headers: { 'x-forwarded-host': 'www.skavia.com' },
      maxRedirects: 0,
    });
    expect(publicAdminApi.status()).toBe(403);
    const body = await publicAdminApi.json();
    expect(body.error.code).toBe('SURFACE_FORBIDDEN');

    const publicDist = await request.get('/api/public/distribution');
    expect(publicDist.status()).toBe(200);
    const distJson = await publicDist.json();
    expect(distJson.android).toBeTruthy();

    const publicUpdate = await request.get(
      '/api/public/app-update?platform=android&channel=stable&build=1'
    );
    expect([200, 503]).toContain(publicUpdate.status());
  });
});
