import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/app_release_model.dart';
import '../../../../core/localization/bilingual_text.dart';

class AppUpdateSupportGuidanceCard extends StatelessWidget {
  final AppUpdateSupportInfo? supportInfo;

  const AppUpdateSupportGuidanceCard({super.key, this.supportInfo});

  Future<void> _launchSupportCall(String helpline) async {
    final uri = Uri(scheme: 'tel', path: helpline);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchSupportEmail(String email) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {'subject': 'SKAVIA App Update Assistance'},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openWebsiteDownload(String? url) async {
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;
    final helpline = supportInfo?.helpline.trim() ?? '';
    final email = (supportInfo?.supportEmail.trim().isNotEmpty == true)
        ? supportInfo!.supportEmail.trim()
        : AppConstants.supportEmail;
    final websiteUrl = supportInfo?.websiteDownloadUrl;

    final steps = [
      (
        '01',
        isBn ? 'ডাউনলোড' : 'Download',
        isBn
            ? 'অফিসিয়াল স্বাক্ষরিত APK ফাইল নিরাপদ অ্যাপ স্টোরেজে সংরক্ষিত ও যাচাই হবে।'
            : 'Saves the signed official APK safely and verifies cryptographic checksum.',
      ),
      (
        '02',
        isBn ? 'একবার অনুমতি দিন (প্রয়োজনে)' : 'One-Time Install Permission',
        isBn
            ? 'Android চাইলে শুধুমাত্র একবার SKAVIA-র জন্য "Allow from this source" চালু করুন।'
            : 'If prompted once by Android, enable "Allow from this source" for SKAVIA.',
      ),
      (
        '03',
        isBn ? 'তথ্য অক্ষুণ্ণ রেখে আপগ্রেড' : 'Seamless In-Place Upgrade',
        isBn
            ? 'Update বাটনে ট্যাপ করুন—আপনার অ্যাকাউন্ট, বুকিং ও লগইন সেশন অটুট থাকবে।'
            : 'Tap Update in Android installer — your account and session remain signed in.',
      ),
    ];

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: tokens.brandAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.install_mobile_rounded,
                  size: 18,
                  color: tokens.brandAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isBn
                      ? 'দ্রুত ইনস্টল নির্দেশিকা ও সহায়তা'
                      : 'Install Guidance & Upgrade Support',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...steps.map(
            (step) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tokens.brandAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      step.$1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: tokens.brandAccent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.$3,
                          style: TextStyle(
                            fontSize: 11.8,
                            color: colorScheme.onSurfaceVariant,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(color: tokens.subtleBorder, height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (helpline.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _launchSupportCall(helpline),
                  icon: const Icon(Icons.phone_in_talk_outlined, size: 16),
                  label: Text(
                    context.pick('Helpline $helpline', 'হেল্পলাইন $helpline'),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => _launchSupportEmail(email),
                icon: const Icon(Icons.email_outlined, size: 16),
                label: Text(
                  context.pick('Support Email', 'সাপোর্টে ইমেইল করুন'),
                ),
              ),
              if (websiteUrl != null && websiteUrl.startsWith('http'))
                OutlinedButton.icon(
                  onPressed: () => _openWebsiteDownload(websiteUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(
                    context.pick(
                      'Open Website Download',
                      'ওয়েবসাইট থেকে ডাউনলোড করুন',
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
