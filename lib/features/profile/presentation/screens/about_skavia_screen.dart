import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../app_update/data/models/app_release_model.dart';
import '../../../app_update/providers/app_update_provider.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';
import '../../../../core/localization/bilingual_text.dart';

class AboutSkaviaScreen extends StatefulWidget {
  final AppUpdateProvider? updateProvider;

  const AboutSkaviaScreen({super.key, this.updateProvider});

  @override
  State<AboutSkaviaScreen> createState() => _AboutSkaviaScreenState();
}

class _AboutSkaviaScreenState extends State<AboutSkaviaScreen> {
  String _versionLabel = '${AppConfig.appVersion}+${AppConfig.appBuildNumber}';

  AppUpdateProvider get _updateProvider =>
      widget.updateProvider ?? AppUpdateProvider.instance;

  static const List<(String, String)> _branches = [
    ('HOME', 'SKAVIA Home'),
    ('TECH', 'SKAVIA Technical'),
    ('AGRI', 'SKAVIA Agriculture'),
    ('LOGI', 'SKAVIA Logistics'),
    ('DIGI', 'SKAVIA Digital'),
    ('BIZ', 'SKAVIA Business'),
    ('CONS', 'SKAVIA Construction'),
    ('EVNT', 'SKAVIA Events'),
  ];

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted && info.version.isNotEmpty) {
        setState(() => _versionLabel = '${info.version}+${info.buildNumber}');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;

    return Scaffold(
      appBar: AppAppBar(title: context.pick('About SKAVIA', 'SKAVIA সম্পর্কে')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.paddingLarge),
          children: [
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Image.asset(
                    AppAssets.emblem,
                    height: 64,
                    width: 64,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.softBlueBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.engineering_rounded,
                        size: 36,
                        color: tokens.brandAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'SKAVIA',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: tokens.brandAccent,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Every Skill. Every Opportunity.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySky.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      context.pick(
                        'Version $_versionLabel',
                        'সংস্করণ $_versionLabel',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.brandAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedBuilder(
                    animation: _updateProvider,
                    builder: (context, _) {
                      final eval = _updateProvider.evaluation;
                      final isChecking =
                          _updateProvider.phase == AppUpdatePhase.checking;
                      final hasUpdate = eval?.updateAvailable ?? false;
                      final statusText = isChecking
                          ? context.pick(
                              'Checking SKAVIA release channel...',
                              'SKAVIA-র নতুন সংস্করণ দেখা হচ্ছে...',
                            )
                          : eval == null
                          ? context.pick(
                              'Tap below to verify latest official release',
                              'সর্বশেষ সংস্করণ দেখতে নিচে চাপুন',
                            )
                          : eval.updateAvailable
                          ? context.pick(
                              'Update Available: v${eval.latestRelease?.versionName} (Build #${eval.latestRelease?.buildNumber})',
                              'আপডেট আছে: v${eval.latestRelease?.versionName} (বিল্ড #${eval.latestRelease?.buildNumber})',
                            )
                          : eval.status == AppUpdateAvailability.upToDate
                          ? context.pick(
                              'You are on the latest verified build',
                              'আপনি সর্বশেষ যাচাইকৃত সংস্করণে আছেন',
                            )
                          : eval.status == AppUpdateAvailability.unconfigured
                          ? context.pick(
                              'Manual distribution mode',
                              'ওয়েবসাইট থেকে আপডেট নিতে হবে',
                            )
                          : context.pick(
                              'Check update status & release notes',
                              'আপডেট ও নতুন কী আছে দেখুন',
                            );

                      return Column(
                        children: [
                          Text(
                            statusText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: hasUpdate
                                  ? AppColors.primaryRoyal
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: isChecking
                                    ? null
                                    : () => _updateProvider.checkForUpdates(
                                        trigger: 'about_screen',
                                        force: true,
                                      ),
                                icon: isChecking
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync_rounded, size: 16),
                                label: Text(
                                  isChecking
                                      ? context.pick(
                                          'Checking...',
                                          'দেখা হচ্ছে...',
                                        )
                                      : context.pick(
                                          'Check for Updates',
                                          'আপডেট আছে কি না দেখুন',
                                        ),
                                ),
                              ),
                              if (hasUpdate)
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      Navigator.of(context)
                                          .pushNamed(AppRoutes.appUpdate),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(
                                    Icons.system_update_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    context.pick(
                                      'Update Now',
                                      'এখনই আপডেট করুন',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            Text(
              context.pick('What we do', 'আমরা যা করি'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.pick(
                'SKAVIA helps homes and businesses in Bangladesh find skilled people. You agree the price first, we hold the payment, and the specialist is paid after you check the work.',
                'বাংলাদেশের ঘর ও ব্যবসার জন্য দক্ষ মানুষ খুঁজে দেয় SKAVIA। আগে দাম ঠিক হয়, টাকা আমাদের কাছে জমা থাকে, আর আপনি কাজ দেখে নেওয়ার পর কর্মী টাকা পান।',
              ),
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),

            Text(
              context.pick('8 Specialization Branches', '৮টি বিশেষায়িত শাখা'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _branches
                  .map(
                    (b) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tokens.subtleBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            b.$1,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: tokens.brandAccent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              b.$2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),

            // Parent Organization Endorsement: BITA STUDIO
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          AppAssets.bitaStudioLogo,
                          height: 40,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: tokens.softBlueBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.business_rounded,
                              size: 24,
                              color: AppColors.primaryRoyal,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.pick(
                                'A Product of BITA STUDIO',
                                'BITA STUDIO-র একটি পণ্য',
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Building Ideas. Engineering the Future.',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://bita-studio.vercel.app/',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: Text(
                        context.pick('Visit BITA STUDIO', 'BITA STUDIO দেখুন'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            OutlinedButton(
              onPressed: () => LegalPoliciesSheet.show(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.gavel_rounded, size: 18),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      context.pick(
                        'Terms, Privacy & 15% Fee Schedule',
                        'শর্তাবলি, গোপনীয়তা ও ১৫% ফি',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
