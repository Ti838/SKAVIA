import 'package:flutter/material.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../data/models/app_release_model.dart';
import '../../providers/app_update_provider.dart';
import '../../../../core/localization/bilingual_text.dart';

class AppUpdateSummaryCard extends StatelessWidget {
  final AppUpdateEvaluation? evaluation;
  final AppUpdatePhase phase;
  final bool isBlocking;

  const AppUpdateSummaryCard({
    super.key,
    required this.evaluation,
    required this.phase,
    required this.isBlocking,
  });

  @override
  Widget build(BuildContext context) {
    final isBn = context.isBengali;
    final eval = evaluation;
    final release = eval?.latestRelease;
    final status = eval?.status;

    final bool isErrorState =
        status == AppUpdateAvailability.networkUnavailable ||
        status == AppUpdateAvailability.invalidMetadata;
    final bool isUpToDate =
        status == AppUpdateAvailability.upToDate ||
        status == AppUpdateAvailability.noPublishedRelease;

    final List<Color> gradientColors = isBlocking
        ? const [Color(0xFF991B1B), Color(0xFFDC2626), Color(0xFFEA580C)]
        : isUpToDate
        ? const [Color(0xFF065F46), Color(0xFF0D9488), Color(0xFF0EA5E9)]
        : isErrorState
        ? const [Color(0xFF334155), Color(0xFF475569), Color(0xFF64748B)]
        : const [Color(0xFF0134AB), Color(0xFF0150C8), Color(0xFF0176DA)];

    final String statusChip = _statusChipFor(eval, phase, isBlocking, isBn);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            left: -20,
            bottom: -36,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isBlocking
                                ? Icons.shield_outlined
                                : isUpToDate
                                ? Icons.verified_rounded
                                : Icons.auto_awesome_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusChip,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(
                        AppAssets.emblem,
                        width: 22,
                        height: 22,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          isBlocking
                              ? Icons.security_update_warning_rounded
                              : Icons.system_update_rounded,
                          color: gradientColors[1],
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _headlineFor(eval, phase),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.3,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        eval != null
                            ? pickText(
                                'Installed: v${eval.installedVersion} (#${eval.installedBuild})',
                                'ইনস্টল করা আছে: v${eval.installedVersion} (#${eval.installedBuild})',
                              )
                            : (isBn
                                  ? 'সংস্করণ যাচাই হচ্ছে...'
                                  : 'Checking installed SKAVIA version...'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                    if (release != null && (eval?.updateAvailable ?? false))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: gradientColors[1],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'v${release.versionName} (#${release.buildNumber})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: gradientColors[1],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (isBlocking && eval != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            eval.status ==
                                    AppUpdateAvailability
                                        .unsupportedInstalledBuild
                                ? (isBn
                                      ? 'Build #${eval.installedBuild} আর সমর্থিত নয়। আপডেট করলে আপনার অ্যাকাউন্ট, বুকিং ও সকল তথ্য সুরক্ষিত থাকবে।'
                                      : 'Build #${eval.installedBuild} is no longer supported. Updating preserves your account, bookings, and data seamlessly.')
                                : eval.installedBuildSuspended &&
                                      eval.installedSuspensionReason != null
                                ? eval.installedSuspensionReason!
                                : (isBn
                                      ? 'অ্যাপটি নিরাপদ ও সঠিকভাবে ব্যবহার করতে এই গুরুত্বপূর্ণ আপডেটটি ইনস্টল করা আবশ্যক।'
                                      : 'This critical release is required before continuing. Your signed-in account stays preserved.'),
                            style: TextStyle(
                              fontSize: 12.2,
                              color: Colors.white.withValues(alpha: 0.95),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _statusChipFor(
    AppUpdateEvaluation? eval,
    AppUpdatePhase phase,
    bool isBlocking,
    bool isBn,
  ) {
    if (phase == AppUpdatePhase.checking) {
      return isBn ? 'চেক করা হচ্ছে' : 'CHECKING RELEASE';
    }
    if (phase == AppUpdatePhase.downloading) {
      return isBn ? 'ডাউনলোড হচ্ছে' : 'DOWNLOADING';
    }
    if (phase == AppUpdatePhase.verifying) {
      return isBn ? 'নিরাপত্তা যাচাই' : 'VERIFYING SHA-256';
    }
    if (isBlocking) {
      return isBn ? 'বাধ্যতামূলক আপডেট' : 'CRITICAL UPDATE';
    }
    if (eval?.status == AppUpdateAvailability.optionalUpdate) {
      return isBn ? 'নতুন সংস্করণ প্রস্তুত' : 'UPDATE AVAILABLE';
    }
    if (eval?.status == AppUpdateAvailability.upToDate) {
      return isBn ? 'সর্বশেষ সংস্করণ' : 'UP TO DATE';
    }
    return isBn ? 'SKAVIA আপডেট' : 'SKAVIA update';
  }

  static String _headlineFor(AppUpdateEvaluation? eval, AppUpdatePhase phase) {
    if (phase == AppUpdatePhase.checking) {
      return pickText('Checking for Updates...', 'আপডেট দেখা হচ্ছে...');
    }
    if (eval == null) {
      return pickText('SKAVIA App Updates', 'SKAVIA অ্যাপ আপডেট');
    }
    return switch (eval.status) {
      AppUpdateAvailability.upToDate => pickText(
        'SKAVIA Is Up to Date',
        'SKAVIA সর্বশেষ সংস্করণে আছে',
      ),
      AppUpdateAvailability.noPublishedRelease => pickText(
        'No Pending Update',
        'কোনো আপডেট বাকি নেই',
      ),
      AppUpdateAvailability.optionalUpdate => pickText(
        'New Update Available',
        'নতুন আপডেট এসেছে',
      ),
      AppUpdateAvailability.mandatoryUpdate => pickText(
        'Mandatory Update Required',
        'আপডেট করা আবশ্যক',
      ),
      AppUpdateAvailability.unsupportedInstalledBuild => pickText(
        'App Version Unsupported',
        'অ্যাপের এই সংস্করণ আর চলবে না',
      ),
      AppUpdateAvailability.suspendedInstalledBuild => pickText(
        'Current Release Suspended',
        'এই সংস্করণটি স্থগিত করা হয়েছে',
      ),
      AppUpdateAvailability.networkUnavailable => pickText(
        'Update Check Offline',
        'অফলাইনে আপডেট দেখা যাচ্ছে না',
      ),
      AppUpdateAvailability.unconfigured => pickText(
        'Manual Website Check',
        'ওয়েবসাইটে গিয়ে দেখুন',
      ),
      AppUpdateAvailability.invalidMetadata => pickText(
        'Invalid Update Metadata',
        'আপডেটের তথ্য সঠিক নয়',
      ),
    };
  }
}
