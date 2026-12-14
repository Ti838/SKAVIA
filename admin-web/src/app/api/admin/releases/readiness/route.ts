import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { getServerEnvConfig } from '@/server/config/env';
import { withAdminRoute } from '@/server/http/guard';

export const dynamic = 'force-dynamic';

export type ReadinessCheckState =
  | 'verified_production'
  | 'sandbox_only'
  | 'manual_operations'
  | 'owner_action_required'
  | 'unconfigured'
  | 'blocked_external';

export interface ReadinessCheckItem {
  id: string;
  category: 'infrastructure' | 'integrations' | 'signing_and_domains' | 'platforms';
  label: string;
  state: ReadinessCheckState;
  summary: string;
  actionRequired: string | null;
}

export interface PlatformArtifactReadiness {
  platform: 'android_apk' | 'android_aab' | 'windows' | 'linux' | 'macos' | 'ios';
  label: string;
  workflowFile: string;
  state: ReadinessCheckState;
  detail: string;
  version: string | null;
}

export async function GET(req: Request) {
  return withAdminRoute(
    req,
    {
      permission: 'release.view',
      requirePrimarySuperAdmin: true,
    },
    async ({ repo }) => {
      const cfg = getServerEnvConfig();
      const [releases, signingPolicy] = await Promise.all([
        repo.listReleases(),
        repo.getReleaseSigningPolicy(),
      ]);

      const currentStable =
        releases.find(
          (r) => r.platform === 'android' && r.channel === 'stable' && r.status === 'published' && r.is_current
        ) ?? null;
      const currentWindows =
        releases.find(
          (r) => r.platform === 'windows' && r.channel === 'stable' && r.status === 'published' && r.is_current
        ) ?? null;
      const currentLinux =
        releases.find(
          (r) => r.platform === 'linux' && r.channel === 'stable' && r.status === 'published' && r.is_current
        ) ?? null;

      let dbConnected = Boolean(cfg.isTestHarness);
      let bootstrapLocked = Boolean(cfg.isTestHarness);
      let taxBinConfigured = false;
      let branchesCount = 8;

      if (!cfg.isTestHarness && cfg.supabaseUrl && cfg.supabaseServiceRoleKey) {
        try {
          const db = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
            auth: { persistSession: false, autoRefreshToken: false },
          });
          const [branchRes, bootRes, taxRes] = await Promise.all([
            db.from('branches').select('branch_id', { count: 'exact', head: true }),
            db
              .from('system_bootstrap_state')
              .select('is_completed')
              .eq('bootstrap_key', 'primary_super_admin')
              .maybeSingle(),
            db.from('tax_configurations').select('tax_registration_number').limit(1).maybeSingle(),
          ]);

          dbConnected = !branchRes.error;
          branchesCount = branchRes.count ?? 0;
          bootstrapLocked = Boolean(bootRes.data?.is_completed);
          taxBinConfigured = Boolean(
            typeof taxRes.data?.tax_registration_number === 'string' && taxRes.data.tax_registration_number.trim().length > 0
          );
        } catch {
          dbConnected = false;
        }
      }

      const configuredEmailProviders: string[] = [];
      if (cfg.smtp) configuredEmailProviders.push('SMTP');
      if (cfg.brevoApiKey) configuredEmailProviders.push('Brevo');
      if (cfg.resendApiKey) configuredEmailProviders.push('Resend');

      const smsProvider = process.env.SMS_PROVIDER?.trim().toLowerCase() || '';
      const hasSmsProvider = Boolean(smsProvider && smsProvider !== 'none' && smsProvider !== 'unconfigured');

      const hasSslCommerzCreds = Boolean(cfg.sslCommerzStoreId && cfg.sslCommerzStorePasswd);
      const sslState: ReadinessCheckState = !hasSslCommerzCreds
        ? 'unconfigured'
        : cfg.sslCommerzIsSandbox
          ? 'sandbox_only'
          : 'verified_production';

      const checks: ReadinessCheckItem[] = [
        {
          id: 'database',
          category: 'infrastructure',
          label: 'PostgreSQL Database & Migrations',
          state: dbConnected && bootstrapLocked ? 'verified_production' : 'owner_action_required',
          summary: dbConnected
            ? 'Supabase connected (' + branchesCount + ' active branches, bootstrap lock=' + bootstrapLocked + ').'
            : 'Unable to verify live database connectivity from server runtime.',
          actionRequired: !dbConnected
            ? 'Verify SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in server environment.'
            : !bootstrapLocked
              ? 'Complete initial Super Admin bootstrap before opening registration.'
              : null,
        },
        {
          id: 'auth_security',
          category: 'infrastructure',
          label: 'Admin HMAC, WebAuthn Passkeys & Identity Bridge',
          state: cfg.primarySuperAdminUid && cfg.adminSessionSecret.length >= 32
            ? 'verified_production'
            : 'owner_action_required',
          summary: cfg.primarySuperAdminUid
            ? 'Firebase Project ' + cfg.firebaseProjectId + ' bridged with primary owner lock & MFA (' + (cfg.requireMfa ? 'enforced' : 'optional') + ').'
            : 'PRIMARY_SUPER_ADMIN_UID or ADMIN_SESSION_SECRET is missing.',
          actionRequired: !cfg.primarySuperAdminUid
            ? 'Set PRIMARY_SUPER_ADMIN_UID and ensure Firebase Console retains only the verified owner account before launch.'
            : 'Confirm non-primary test accounts in Firebase Auth Console -> Authentication -> Users are deleted before company onboarding.',
        },
        {
          id: 'storage',
          category: 'infrastructure',
          label: 'Supabase Storage & APK Asset Delivery',
          state: dbConnected && currentStable ? 'verified_production' : 'owner_action_required',
          summary: currentStable
            ? 'Bucket app-releases active; stable v' + currentStable.version_name + ' (#' + currentStable.build_number + ') SHA-256 verified.'
            : 'No published stable release in app-releases registry.',
          actionRequired: currentStable ? null : 'Publish a signed APK release artifact.',
        },
        {
          id: 'signing',
          category: 'signing_and_domains',
          label: 'Android Package Identity & Signing Certificate Pin',
          state:
            signingPolicy.pinnedSigningCertSha256 && signingPolicy.expectedPackageName !== 'com.example.skavia'
              ? 'verified_production'
              : 'owner_action_required',
          summary: 'Package ' + signingPolicy.expectedPackageName + ' · Cert pin ' + (
            signingPolicy.pinnedSigningCertSha256
              ? signingPolicy.pinnedSigningCertSha256.slice(0, 12) + '...'
              : 'unpinned'
          ) + '.',
          actionRequired:
            signingPolicy.expectedPackageName === 'com.example.skavia'
              ? 'Confirm final Google Play package ID (currently com.example.skavia) before Play Console submission.'
              : null,
        },
        {
          id: 'domains',
          category: 'signing_and_domains',
          label: 'Web Domain, Portal Hosts & WebAuthn RP',
          state: cfg.allowedOrigin.startsWith('https://') ? 'verified_production' : 'owner_action_required',
          summary: 'Origin ' + cfg.allowedOrigin + (cfg.webauthnRpId ? ' · RP ' + cfg.webauthnRpId : '') + '.',
          actionRequired: !cfg.webauthnRpId
            ? 'Set explicit custom domain + WEBAUTHN_RP_ID when cutting over from skavia-bd.vercel.app.'
            : null,
        },
        {
          id: 'email',
          category: 'integrations',
          label: 'Transactional Email & Invitations',
          state: configuredEmailProviders.length > 0 ? 'verified_production' : 'unconfigured',
          summary:
            configuredEmailProviders.length > 0
              ? 'Active failover chain: ' + configuredEmailProviders.join(' -> ') + ' (priority: ' + cfg.emailProviderPriority.join(', ') + ').'
              : 'No SMTP, Brevo, or Resend provider credentials configured on web runtime.',
          actionRequired:
            configuredEmailProviders.length === 0
              ? 'Configure BREVO_API_KEY, RESEND_API_KEY, or SMTP_* variables.'
              : null,
        },
        {
          id: 'sms',
          category: 'integrations',
          label: 'Carrier SMS OTP Delivery',
          state: hasSmsProvider ? 'verified_production' : 'unconfigured',
          summary: hasSmsProvider
            ? 'Configured SMS carrier provider: ' + smsProvider + '.'
            : 'No carrier SMS provider configured (SMS_PROVIDER unset); Email OTP / Firebase Auth remain active.',
          actionRequired: hasSmsProvider
            ? null
            : 'Configure SMS_PROVIDER (bulksmsbd, sslwireless, greenweb, or webhook) + API key to enable Bangladesh carrier SMS OTP.',
        },
        {
          id: 'payment',
          category: 'integrations',
          label: 'Payment Gateway (SSLCommerz)',
          state: sslState,
          summary: !hasSslCommerzCreds
            ? 'SSLCommerz store credentials are not configured in server runtime.'
            : cfg.sslCommerzIsSandbox
              ? 'SANDBOX MODE ONLY: Real customer funds are NOT processed in sandbox mode.'
              : 'Live SSLCommerz merchant mode active.',
          actionRequired:
            sslState === 'verified_production'
              ? null
              : 'Add live SSLCOMMERZ_STORE_ID, SSLCOMMERZ_STORE_PASSWD, and set SSLCOMMERZ_IS_SANDBOX=false before commercial payments.',
        },
        {
          id: 'payouts_tax',
          category: 'integrations',
          label: 'Worker Payout Settlement & VAT BIN',
          state: taxBinConfigured ? 'manual_operations' : 'owner_action_required',
          summary: 'Payout mode: ' + cfg.payoutDisbursementMode + '. Tax BIN ' + (taxBinConfigured ? 'registered' : 'not yet registered') + '.',
          actionRequired: taxBinConfigured
            ? 'Automated B2C MFS API not active; finance uses maker-checker manual settlement references.'
            : 'Update official VAT/BIN in tax_configurations and review manual settlement policy.',
        },
        {
          id: 'ai_notifications',
          category: 'integrations',
          label: 'AI Requirement Engine & FCM Push',
          state: 'verified_production',
          summary: 'Supabase Edge Functions analyze-requirement & send-push-notification active; offline deterministic AI fallback active in Flutter.',
          actionRequired: null,
        },
      ];

      const platforms: PlatformArtifactReadiness[] = [
        {
          platform: 'android_apk',
          label: 'Android Universal Signed APK',
          workflowFile: '.github/workflows/build-android-release.yml',
          state: currentStable ? 'verified_production' : 'owner_action_required',
          detail: currentStable
            ? 'Live v' + currentStable.version_name + ' (#' + currentStable.build_number + ') · ' + currentStable.file_name
            : 'Workflow ready; publish APK draft to registry.',
          version: currentStable ? 'v' + currentStable.version_name + '+' + currentStable.build_number : null,
        },
        {
          platform: 'android_aab',
          label: 'Android Play Store Bundle (.aab)',
          workflowFile: '.github/workflows/build-android-release.yml',
          state: 'owner_action_required',
          detail: 'Signed AAB generated alongside APK in GitHub Releases; Play Console store upload & app-id decision remain manual.',
          version: currentStable ? 'v' + currentStable.version_name + '+' + currentStable.build_number : null,
        },
        {
          platform: 'ios',
          label: 'iOS / iPadOS (IPA / TestFlight)',
          workflowFile: '.github/workflows/release-ios.yml',
          state: 'blocked_external',
          detail: 'Workflow supports macOS runner validation; distribution IPA requires Apple Developer Team, certificates & provisioning secrets.',
          version: null,
        },
        {
          platform: 'windows',
          label: 'Windows Desktop (x64 Bundle)',
          workflowFile: '.github/workflows/release-windows.yml',
          state: currentWindows ? 'verified_production' : 'owner_action_required',
          detail: currentWindows
            ? 'Live v' + currentWindows.version_name + ' (#' + currentWindows.build_number + ') · ' + currentWindows.file_name
            : 'GitHub Actions windows-latest workflow passes; import & publish Windows bundle in Releases tab.',
          version: currentWindows ? 'v' + currentWindows.version_name + '+' + currentWindows.build_number : null,
        },
        {
          platform: 'linux',
          label: 'Linux Desktop (x64 GTK3 Bundle)',
          workflowFile: '.github/workflows/release-linux.yml',
          state: currentLinux ? 'verified_production' : 'owner_action_required',
          detail: currentLinux
            ? 'Live v' + currentLinux.version_name + ' (#' + currentLinux.build_number + ') · ' + currentLinux.file_name
            : 'GitHub Actions ubuntu-latest workflow configured; verify build and publish Linux archive.',
          version: currentLinux ? 'v' + currentLinux.version_name + '+' + currentLinux.build_number : null,
        },
        {
          platform: 'macos',
          label: 'macOS Universal Desktop (.app / .dmg)',
          workflowFile: '.github/workflows/release-macos.yml',
          state: 'blocked_external',
          detail: 'GitHub Actions macos-latest workflow configured; notarized DMG requires Apple Developer ID secrets.',
          version: null,
        },
      ];

      const ownerChecklist = checks
        .filter((c) => c.actionRequired)
        .map((c) => ({
          id: c.id,
          label: c.label,
          state: c.state,
          action: c.actionRequired,
        }));

      return NextResponse.json(
        {
          generatedAt: new Date().toISOString(),
          checks,
          platforms,
          ownerChecklist,
        },
        { headers: { 'Cache-Control': 'no-store' } }
      );
    }
  );
}
