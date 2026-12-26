import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../legal/data/legal_consent_service.dart';

/// Shows the exact published policy versions provided by the legal registry,
/// with direct web links and offline summary fallback so clicking Terms or
/// Privacy always provides actionable content on mobile and desktop.
class LegalPoliciesSheet extends StatefulWidget {
  const LegalPoliciesSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const LegalPoliciesSheet(),
    );
  }

  @override
  State<LegalPoliciesSheet> createState() => _LegalPoliciesSheetState();
}

class _LegalPoliciesSheetState extends State<LegalPoliciesSheet> {
  late final Future<List<Map<String, dynamic>>> _policies =
      LegalConsentService().getCurrentRequiredPolicies(
        languageCode: context.isBengali ? 'bn' : 'en',
      );

  Future<void> _openWebPolicy(String path) async {
    final uri = Uri.parse('${AppConfig.releaseApiBaseUrl}$path');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isBn = context.isBengali;
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * .85,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isBn ? 'প্রকাশিত নীতিমালা' : 'Terms & Privacy Policy',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openWebPolicy('/terms'),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(isBn ? 'ওয়েবে শর্তাবলী' : 'Full Terms on Web'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openWebPolicy('/privacy'),
                    icon: const Icon(Icons.privacy_tip_outlined, size: 16),
                    label: Text(
                      isBn ? 'ওয়েবে গোপনীয়তা নীতি' : 'Full Privacy on Web',
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _policies,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data;
                  if (snapshot.hasError || data == null || data.isEmpty) {
                    return ListView(
                      children: [
                        Card(
                          color: colors.surfaceContainerHighest,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isBn
                                      ? 'SKAVIA সেবার শর্তাবলী ও গোপনীয়তা নীতি (v1.0.0)'
                                      : 'SKAVIA Terms of Service & Privacy Policy (v1.0.0)',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                SelectableText(
                                  isBn
                                      ? '• SKAVIA বাংলাদেশের কাস্টমার, ওয়ার্কার, বিজনেস ক্লায়েন্ট ও অর্গানাইজেশনদের জন্য যাচাইকৃত সার্ভিস প্ল্যাটফর্ম।\n'
                                            '• সকল পেমেন্ট বাংলাদেশি টাকায় (BDT) SSLCommerz এসক্রো সুরক্ষা ও ৪-ডিজিট জব OTP ভেরিফিকেশনের মাধ্যমে সম্পন্ন হয়।\n'
                                            '• আপনার ব্যক্তিগত ও NID তথ্য PostgreSQL Row-Level Security (RLS) দ্বারা সুরক্ষিত।\n'
                                            '• সম্পূর্ণ ডকুমেন্ট পড়তে উপরের ওয়েব বাটনে ক্লিক করুন।'
                                      : '• SKAVIA connects Individual Customers, Verified Specialists, Business Clients, and Organizations across Bangladesh.\n'
                                            '• All service payments operate in Bangladeshi Taka (BDT) with SSLCommerz escrow protection and a 4-digit completion code.\n'
                                            '• Identity, NID KYC, chat, and receipt data are protected by strict server-side authorization and PostgreSQL Row-Level Security (RLS).\n'
                                            '• Use the web buttons above to inspect the full published legal documents.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    itemCount: data.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final policy = data[index];
                      return Card(
                        color: colors.surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${policy['title']} · v${policy['version']}',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              if ((policy['summary'] as String? ?? '')
                                  .isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(policy['summary'] as String),
                              ],
                              const SizedBox(height: 12),
                              SelectableText(policy['body_markdown'] as String),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
