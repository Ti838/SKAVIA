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
import '../widgets/app_update_summary_card.dart';
import '../widgets/app_update_status_info_card.dart';
import '../widgets/app_update_support_card.dart';
import '../../../../core/localization/bilingual_text.dart';

part 'app_update_screen_actions.dart';

class AppUpdateScreen extends StatefulWidget {
  final AppUpdateProvider? provider;
  final bool blockingMode;

  const AppUpdateScreen({super.key, this.provider, this.blockingMode = false});

  @override
  State<AppUpdateScreen> createState() => _AppUpdateScreenState();
}

/// What the parts of this screen share.
abstract class _AppUpdateScreenStateBase extends State<AppUpdateScreen> {
  AppUpdateProvider get _provider =>
      widget.provider ?? AppUpdateProvider.instance;
}

class _AppUpdateScreenState extends _AppUpdateScreenStateBase
    with WidgetsBindingObserver, _AppUpdateScreenStateActions {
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
                                    context.pick(
                                      'Build #${release.buildNumber} · ${release.formattedSize}',
                                      'বিল্ড #${release.buildNumber} · ${release.formattedSize}',
                                    ),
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
                                  border: Border.all(
                                    color: tokens.subtleBorder,
                                  ),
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
                                          isBn
                                              ? 'আপডেটে যা নতুন'
                                              : 'What\'s New',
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
                                  border: Border.all(
                                    color: tokens.subtleBorder,
                                  ),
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

                    AppUpdateSupportGuidanceCard(
                      supportInfo: eval?.supportInfo,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
