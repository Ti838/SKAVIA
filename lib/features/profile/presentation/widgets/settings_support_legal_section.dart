import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../app_update/data/models/app_release_model.dart';
import '../../../app_update/providers/app_update_provider.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';
import '../../../legal/presentation/widgets/policy_consent_history_sheet.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Support, Complaints, Legal Policies, and App Releases section for SettingsScreen.
class SettingsSupportLegalSection extends StatelessWidget {
  final VoidCallback onCallHelpline;

  const SettingsSupportLegalSection({super.key, required this.onCallHelpline});

  Widget _navTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    return ListTile(
      leading: Icon(icon, color: tokens.brandAccent),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 11.5, color: colorScheme.onSurfaceVariant),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isBn ? 'সহায়তা ও আইনি তথ্য' : 'Support, Complaints & Legal',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _navTile(
                context,
                icon: Icons.help_outline_rounded,
                title: isBn
                    ? 'সহায়তা ও প্রশ্নোত্তর (FAQ)'
                    : 'Help Center & FAQ',
                subtitle: context.pick(
                  'Escrow rules, OTP guide & quick answers',
                  'এসক্রোর নিয়ম, কোডের নির্দেশনা ও সহজ উত্তর',
                ),
                onTap: () => Navigator.pushNamed(context, AppRoutes.supportFaq),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.report_problem_outlined,
                title: isBn ? 'অভিযোগ জমা দিন' : 'File a Formal Complaint',
                subtitle: context.pick(
                  'Report quality, delay, billing or conduct issues',
                  'মান, দেরি, বিল বা আচরণ নিয়ে অভিযোগ করুন',
                ),
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.submitComplaint),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.support_agent_outlined,
                title: isBn ? 'সহায়তা যোগাযোগ' : 'Support Contact Desk',
                subtitle: context.pick(
                  '${AppConstants.supportEmail} · Dispute & account support',
                  '${AppConstants.supportEmail} · বিরোধ ও অ্যাকাউন্ট সহায়তা',
                ),
                onTap: onCallHelpline,
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.policy_outlined,
                title: isBn
                    ? 'আইনি নীতিমালা ও ১৫% স্বচ্ছ ফি'
                    : 'Legal Policies & 15% Fee Schedule',
                subtitle: context.pick(
                  'Terms, privacy & escrow protection rules',
                  'শর্তাবলি, গোপনীয়তা ও এসক্রো সুরক্ষার নিয়ম',
                ),
                onTap: () => LegalPoliciesSheet.show(context),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.history_edu_outlined,
                title: isBn
                    ? 'নীতিমালা সম্মতির ইতিহাস'
                    : 'Policy Consent History',
                subtitle: context.pick(
                  'View and copy your recorded policy versions and hashes',
                  'আপনি সম্মতি দিয়েছেন এমন নীতিমালার সংস্করণ দেখুন ও কপি করুন',
                ),
                onTap: () => PolicyConsentHistorySheet.show(context),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              AnimatedBuilder(
                animation: AppUpdateProvider.instance,
                builder: (context, _) {
                  final eval = AppUpdateProvider.instance.evaluation;
                  final subtitle = eval == null
                      ? context.pick(
                          'Check for official SKAVIA Android releases',
                          'SKAVIA-র নতুন অ্যান্ড্রয়েড সংস্করণ দেখুন',
                        )
                      : eval.updateAvailable
                      ? context.pick(
                          'Update ready: v${eval.latestRelease?.versionName} (${eval.latestRelease?.formattedSize ?? 'APK'})',
                          'আপডেট প্রস্তুত: v${eval.latestRelease?.versionName} (${eval.latestRelease?.formattedSize ?? 'APK'})',
                        )
                      : eval.status == AppUpdateAvailability.upToDate
                      ? context.pick(
                          'Up to date · v${eval.installedVersion}+${eval.installedBuild}',
                          'সর্বশেষ সংস্করণ · v${eval.installedVersion}+${eval.installedBuild}',
                        )
                      : context.pick(
                          'Version check & release verification',
                          'সংস্করণ ও আপডেট যাচাই',
                        );
                  return _navTile(
                    context,
                    icon: Icons.system_update_rounded,
                    title: isBn ? 'অ্যাপ আপডেট' : 'App Updates & Releases',
                    subtitle: subtitle,
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.appUpdate),
                  );
                },
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.monitor_heart_outlined,
                title: isBn
                    ? 'ডিভাইস ও সিস্টেম ডায়াগনস্টিকস'
                    : 'Device & Diagnostics',
                subtitle: isBn
                    ? 'হার্ডওয়্যার, প্রসেসর, নেটওয়ার্ক ও পারমিশন টেস্ট'
                    : 'Hardware, OS, network latency & permission audit',
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.deviceDiagnostics),
              ),
              Divider(color: tokens.subtleBorder, height: 1),
              _navTile(
                context,
                icon: Icons.info_outline_rounded,
                title: isBn ? 'SKAVIA সম্পর্কে' : 'About SKAVIA',
                subtitle: context.pick(
                  'App version, 8 specialization branches & mission',
                  'অ্যাপের সংস্করণ, ৮টি বিশেষায়িত শাখা ও লক্ষ্য',
                ),
                onTap: () =>
                    Navigator.pushNamed(context, AppRoutes.aboutSkavia),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
