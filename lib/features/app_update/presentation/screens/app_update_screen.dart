import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/app_release_model.dart';
import '../../providers/app_update_provider.dart';
import '../widgets/app_update_status_cards.dart';
import '../../../../core/localization/bilingual_text.dart';

class AppUpdateScreen extends StatefulWidget {
  final AppUpdateProvider? provider;
  final bool blockingMode;

  const AppUpdateScreen({super.key, this.provider, this.blockingMode = false});

  @override
  State<AppUpdateScreen> createState() => _AppUpdateScreenState();
}

class _AppUpdateScreenState extends State<AppUpdateScreen>
    with WidgetsBindingObserver {
  AppUpdateProvider get _provider =>
      widget.provider ?? AppUpdateProvider.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_provider.evaluation == null && !_provider.isBusy) {
        _provider.checkForUpdates(trigger: 'update_screen_open', force: true);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _provider.resumePendingInstallIfPermitted();
    }
  }

  String _formatChecksumPreview(String sha256) {
    if (sha256.length <= 24) return sha256;
    return '${sha256.substring(0, 14)}…${sha256.substring(sha256.length - 10)}';
  }

  Future<void> _copySha256(String sha256) async {
    await Clipboard.setData(ClipboardData(text: sha256));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.isBengali
              ? 'SHA-256 চেকসাম কপি করা হয়েছে'
              : 'SHA-256 checksum copied to clipboard',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;

    return AnimatedBuilder(
      animation: _provider,
      builder: (context, _) {
        final eval = _provider.evaluation;
        final release = eval?.latestRelease;
        final isBlocking =
            widget.blockingMode ||
            (eval?.requiresImmediateBlockingUpdate ?? false);

        return PopScope(
          canPop: !isBlocking,
          child: Scaffold(
            backgroundColor: tokens.canvasBg,
            appBar: AppAppBar(
              title: isBlocking
                  ? (isBn ? 'বাধ্যতামূলক আপডেট' : 'Required Update')
                  : (isBn ? 'অ্যাপ আপডেট' : 'App Updates'),
              leading: isBlocking ? const SizedBox.shrink() : null,
              actions: [
                if (!isBlocking && !_provider.isBusy)
                  IconButton(
                    tooltip: isBn ? 'পুনরায় পরীক্ষা করুন' : 'Check Again',
                    onPressed: () => _provider.checkForUpdates(
                      trigger: 'manual_refresh',
                      force: true,
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ],
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.paddingLarge,
                  16,
                  AppDimensions.paddingLarge,
                  28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  AppUpdateSummaryCard(
                    evaluation: eval,
                    phase: _provider.phase,
                    isBlocking: isBlocking,
                  ),
                  const SizedBox(height: 16),

                  if (release != null) ...[
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Text(
                                isBn
                                    ? 'নতুন সংস্করণ: v${release.versionName}'
                                    : 'Available Release: v${release.versionName}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.brandAccent.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  context.pick('Build #${release.buildNumber} · ${release.formattedSize}', 'বিল্ড #${release.buildNumber} · ${release.formattedSize}'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: tokens.brandAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (release.releaseNotes.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: tokens.subtleBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.new_releases_outlined,
                                        size: 16,
                                        color: tokens.brandAccent,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isBn ? 'আপডেটে যা নতুন' : 'What\'s New',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    release.releaseNotes,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.success.withValues(
                                      alpha: 0.25,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.verified_outlined,
                                      size: 14,
                                      color: AppColors.success,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isBn
                                          ? 'স্বাক্ষরিত অফিসিয়াল APK'
                                          : 'Signed Release APK',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Android ${release.minSdkVersion ?? 24}+',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () => _copySha256(release.sha256Checksum),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: tokens.subtleBorder),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'SHA-256: ${_formatChecksumPreview(release.sha256Checksum)}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontFamily: 'monospace',
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.copy_rounded,
                                    size: 15,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _buildActionSection(context, eval!, release),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (_provider.phase == AppUpdatePhase.error &&
                      _provider.errorMessage != null) ...[
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.errorRed,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.localized(_provider.errorMessage!),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colorScheme.onSurface,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (eval != null &&
                      (eval.status ==
                              AppUpdateAvailability.networkUnavailable ||
                          eval.status == AppUpdateAvailability.unconfigured ||
                          eval.status ==
                              AppUpdateAvailability.invalidMetadata ||
                          eval.status == AppUpdateAvailability.upToDate ||
                          eval.status ==
                              AppUpdateAvailability.noPublishedRelease)) ...[
                    AppUpdateStatusInfoCard(
                      evaluation: eval,
                      isBusy: _provider.isBusy,
                      onRetry: () => _provider.checkForUpdates(
                        trigger: 'manual_retry',
                        force: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  AppUpdateSupportGuidanceCard(supportInfo: eval?.supportInfo),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionSection(
    BuildContext context,
    AppUpdateEvaluation eval,
    AppReleaseInfo release,
  ) {
    final phase = _provider.phase;
    final tokens = context.skavia;
    final colorScheme = Theme.of(context).colorScheme;
    final isBn = context.isBengali;

    if (phase == AppUpdatePhase.downloading) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: tokens.brandAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: tokens.brandAccent.withValues(alpha: 0.25),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isBn
                        ? 'অফিসিয়াল APK ডাউনলোড হচ্ছে...'
                        : 'Downloading Official APK...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.brandAccent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${(_provider.progress * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _provider.progress > 0 ? _provider.progress : null,
                minHeight: 9,
                backgroundColor: colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${Formatters.formatFileSize(_provider.downloadedBytes)} / ${Formatters.formatFileSize(_provider.totalBytes)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _provider.cancelDownload,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(context.pick('Cancel Download', 'ডাউনলোড বাতিল করুন')),
              ),
            ),
          ],
        ),
      );
    }

    if (phase == AppUpdatePhase.verifying) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.success.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                context.pick('Verifying cryptographic SHA-256 checksum...', 'ফাইলটি নিরাপদ কি না যাচাই হচ্ছে (SHA-256)...'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    if (phase == AppUpdatePhase.awaitingInstallPermission) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              context.pick('APK downloaded & SHA-256 verified! Grant Android permission to "Install unknown apps" for SKAVIA, then return here to finish upgrading.', 'APK ডাউনলোড ও যাচাই হয়েছে। SKAVIA-কে "Install unknown apps" অনুমতি দিন, তারপর এখানে ফিরে এসে আপডেট শেষ করুন।'),
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _provider.openInstallPermissionSettings,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: const RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedControl,
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
            label: Text(context.pick('Allow Install Permission in Settings', 'সেটিংসে ইনস্টলের অনুমতি দিন')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _provider.resumePendingInstallIfPermitted,
            icon: const Icon(Icons.install_mobile_rounded),
            label: Text(context.pick('I Enabled Permission · Continue Install', 'অনুমতি দিয়েছি · ইনস্টল চালিয়ে যান')),
          ),
        ],
      );
    }

    if (phase == AppUpdatePhase.installerOpened) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              context.pick('Android Package Installer opened. Tap "Update" in the Android prompt to apply this release.', 'অ্যান্ড্রয়েডের ইনস্টলার খোলা হয়েছে। আপডেট বসাতে সেখানে "Update" চাপুন।'),
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _provider.startDownloadAndInstall,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.pick('Re-open Installer', 'ইনস্টলার আবার খুলুন')),
          ),
        ],
      );
    }

    if (!eval.updateAvailable) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: ElevatedButton.icon(
            onPressed: _provider.startDownloadAndInstall,
            style: ElevatedButton.styleFrom(
              backgroundColor: eval.requiresImmediateBlockingUpdate
                  ? AppColors.errorRed
                  : AppColors.primaryRoyal,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 18),
              shape: const RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedControl,
              ),
            ),
            icon: const Icon(Icons.download_for_offline_rounded),
            label: Text(
              context.pick('Download & Verify Update (${release.formattedSize})', 'আপডেট ডাউনলোড ও যাচাই করুন (${release.formattedSize})'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isBn
              ? 'সুরক্ষিত আপগ্রেড • আপনার অ্যাকাউন্ট ও লগইন সেশন অটুট থাকবে'
              : 'Safe in-place upgrade • Your account and signed-in session stay preserved',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
