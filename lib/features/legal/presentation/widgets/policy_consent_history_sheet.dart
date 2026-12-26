import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/legal_consent_service.dart';
import '../../../../core/localization/bilingual_text.dart';

class PolicyConsentHistorySheet extends StatefulWidget {
  const PolicyConsentHistorySheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const PolicyConsentHistorySheet(),
  );

  @override
  State<PolicyConsentHistorySheet> createState() =>
      _PolicyConsentHistorySheetState();
}

class _PolicyConsentHistorySheetState extends State<PolicyConsentHistorySheet> {
  late Future<List<Map<String, dynamic>>> _history;

  @override
  void initState() {
    super.initState();
    _history = LegalConsentService().getConsentHistory();
  }

  Future<void> _copyHistory(List<Map<String, dynamic>> records) async {
    final lines = <String>[
      'Policy,Version,Language,Event,Source,App version,Content SHA-256,Recorded at',
      ...records.map(
        (row) =>
            [
                  row['policy_title'],
                  row['policy_version'],
                  row['language_code'],
                  row['event_type'],
                  row['consent_source'],
                  row['app_version'],
                  row['content_sha256'],
                  row['created_at'],
                ]
                .map(
                  (value) =>
                      '"${(value ?? '').toString().replaceAll('"', '""')}"',
                )
                .join(','),
      ),
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pickText(
            'Consent history copied as CSV.',
            'সম্মতির ইতিহাস CSV হিসেবে কপি হয়েছে।',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.pick(
                        'Policy consent history',
                        'নীতিমালায় সম্মতির ইতিহাস',
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _history,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              snapshot.error.toString().replaceFirst(
                                'Bad state: ',
                                '',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                _history = LegalConsentService()
                                    .getConsentHistory();
                              }),
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(
                                context.pick('Retry', 'আবার চেষ্টা করুন'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final records = snapshot.data ?? const [];
                  if (records.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          context.pick(
                            'No policy consent events have been recorded.',
                            'নীতিমালায় সম্মতির কোনো রেকর্ড নেই।',
                          ),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _copyHistory(records),
                          icon: const Icon(Icons.copy_all_rounded),
                          label: Text(context.pick('Copy CSV', 'CSV কপি করুন')),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: records.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final row = records[index];
                            return Card(
                              color: colors.surfaceContainerHighest,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${row['policy_title']} · v${row['policy_version']}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${row['event_type']} · ${row['consent_source']} · ${row['language_code']}',
                                    ),
                                    Text(
                                      context.pick(
                                        'Recorded: ${row['created_at']}',
                                        'রেকর্ডের সময়: ${row['created_at']}',
                                      ),
                                    ),
                                    if (row['app_version'] != null)
                                      Text(
                                        context.pick(
                                          'App: ${row['app_version']}',
                                          'অ্যাপ: ${row['app_version']}',
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    SelectableText(
                                      'SHA-256: ${row['content_sha256']}',
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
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
