import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../legal/data/legal_consent_service.dart';

/// Shows the exact published policy versions provided by the legal registry.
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
                    isBn ? 'প্রকাশিত নীতিমালা' : 'Published Legal Policies',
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
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _policies,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isBn
                              ? 'আইনগত পর্যালোচনা সম্পন্ন ও প্রকাশিত নীতিমালা এখনো উপলভ্য নয়।'
                              : 'No legally reviewed and published Terms and Privacy Policy are available yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: snapshot.data!.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final policy = snapshot.data![index];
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
