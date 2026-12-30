import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../shared/dialogs/confirmation_dialog.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../data/datasources/customer_remote_datasource.dart';
import '../../domain/entities/requirement_entity.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Bottom sheet allowing a Customer to inspect, edit, find matches for,
/// or cancel their posted service requirements (`FR-D06`–`FR-D08`).
class MyRequirementsSheet extends StatefulWidget {
  final String clientId;

  const MyRequirementsSheet({super.key, required this.clientId});

  static Future<void> show(BuildContext context, {required String clientId}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MyRequirementsSheet(clientId: clientId),
    );
  }

  @override
  State<MyRequirementsSheet> createState() => _MyRequirementsSheetState();
}

class _MyRequirementsSheetState extends State<MyRequirementsSheet> {
  final _dataSource = CustomerRemoteDataSource();
  bool _loading = true;
  bool _loadFailed = false;
  List<RequirementEntity> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await _dataSource.getCustomerRequirements(widget.clientId);
      if (!mounted) return;
      setState(() {
        _items = rows;
        _loadFailed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  Future<void> _cancelRequirement(RequirementEntity req) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: pickText('Cancel this post?', 'পোস্টটি বাতিল করবেন?'),
      message: pickText(
        '"${req.title}" will close and specialists can no longer send proposals.',
        '"${req.title}" বন্ধ হয়ে যাবে এবং বিশেষজ্ঞরা আর প্রস্তাব পাঠাতে পারবেন না।',
      ),
      confirmText: pickText('Cancel Post', 'পোস্ট বাতিল করুন'),
      cancelText: pickText('Keep Post', 'পোস্ট রাখুন'),
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dataSource.cancelRequirement(
        requirementId: req.requirementId,
        clientId: widget.clientId,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Could not cancel this requirement. Refresh and try again.',
              'অনুরোধটি বাতিল করা যায়নি। রিফ্রেশ করে আবার চেষ্টা করুন।',
            ),
          ),
        ),
      );
      await _load();
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pickText('Requirement cancelled.', 'অনুরোধ বাতিল হয়েছে।'),
        ),
      ),
    );
    await _load();
  }

  Future<void> _openIncomingBids(RequirementEntity req) async {
    late final List<Map<String, dynamic>> bids;
    try {
      bids = await _dataSource.fetchRequirementBids(req.requirementId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Could not load proposals. Please try again.',
                'প্রস্তাব লোড করা যায়নি। আবার চেষ্টা করুন।',
              ),
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final tokens = context.skavia;
        final colorScheme = context.colorScheme;
        bool hiring = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.72,
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: BoxDecoration(
              color: tokens.sheetBg,
              borderRadius: AppDimensions.roundedSheetTop,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pickText(
                    'Incoming Proposals • ${req.title}',
                    'পাওয়া প্রস্তাব • ${req.title}',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                if (bids.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        pickText(
                          'No specialist proposals submitted yet. Check Matches to invite technicians.',
                          'এখনও কোনো বিশেষজ্ঞ প্রস্তাব দেননি। টেকনিশিয়ানদের আমন্ত্রণ জানাতে মিল দেখুন।',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: tokens.secondaryText),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: bids.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, i) {
                        final bid = bids[i];
                        final wp =
                            bid['worker_profiles'] as Map<String, dynamic>?;
                        final usr = wp?['users'] as Map<String, dynamic>?;
                        final name =
                            usr?['full_name']?.toString() ??
                            pickText(
                              'Verified Specialist',
                              'যাচাইকৃত বিশেষজ্ঞ',
                            );
                        final title =
                            wp?['title']?.toString() ??
                            pickText('Specialist', 'বিশেষজ্ঞ');
                        final price =
                            (bid['proposed_price'] as num?)?.toDouble() ?? 0.0;
                        final eta = bid['estimated_arrival']?.toString() ?? '';
                        final note = bid['message']?.toString() ?? '';
                        final status = bid['status']?.toString() ?? 'Submitted';
                        final bidId = bid['bid_id']?.toString() ?? '';

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: tokens.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: tokens.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$name · $title',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '৳${Formatters.localizeDigits(price.toStringAsFixed(0))}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: tokens.brandAccent,
                                    ),
                                  ),
                                ],
                              ),
                              if (eta.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  pickText('ETA: $eta', 'পৌঁছানোর সময়: $eta'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: tokens.secondaryText,
                                  ),
                                ),
                              ],
                              if (note.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  note,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              if (status == 'Submitted')
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: hiring || bidId.isEmpty
                                        ? null
                                        : () async {
                                            final navigator = Navigator.of(ctx);
                                            setSheetState(() => hiring = true);
                                            final res = await _dataSource
                                                .acceptRequirementBid(bidId);
                                            if (!ctx.mounted) return;
                                            if (res['success'] == true) {
                                              navigator.pop();
                                              if (mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          pickText(
                                                            'Specialist hired! Booking dispatch created.',
                                                            'বিশেষজ্ঞ নিয়োগ হয়েছে! বুকিং তৈরি হয়েছে।',
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                await _load();
                                              }
                                            } else {
                                              setSheetState(
                                                () => hiring = false,
                                              );
                                              if (mounted) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      res['error']
                                                              ?.toString() ??
                                                          pickText(
                                                            'Could not accept proposal.',
                                                            'প্রস্তাব গ্রহণ করা যায়নি।',
                                                          ),
                                                    ),
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                    child: Text(
                                      hiring
                                          ? pickText(
                                              'Assigning...',
                                              'নিয়োগ হচ্ছে...',
                                            )
                                          : pickText(
                                              'Accept & Hire',
                                              'গ্রহণ করে নিয়োগ দিন',
                                            ),
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  pickText(
                                    'Status: $status',
                                    'অবস্থা: ${localizedText((status).toString())}',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.brandAccent,
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editRequirement(RequirementEntity req) async {
    final updated = await Navigator.pushNamed(
      context,
      AppRoutes.postRequirement,
      arguments: {'existingRequirement': req},
    );
    if (updated == true && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: tokens.sheetBg,
        borderRadius: AppDimensions.roundedSheetTop,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.pick(
                        'My Posted Requirements',
                        'আমার পোস্ট করা অনুরোধ',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: tokens.subtleBorder),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadFailed
                  ? SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.pick(
                                'Could not load your requirements. Check your connection and try again.',
                                'আপনার অনুরোধ লোড করা যায়নি। সংযোগ দেখে আবার চেষ্টা করুন।',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(
                                context.pick('Retry', 'আবার চেষ্টা করুন'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _items.isEmpty
                  ? SingleChildScrollView(
                      physics: AlwaysScrollableScrollPhysics(),
                      child: EmptyDataView(
                        title: context.pick(
                          'No Requirements Posted',
                          'কোনো অনুরোধ পোস্ট করা হয়নি',
                        ),
                        message: context.pick(
                          'Post a service requirement to track status, upload photos, or launch specialist matching.',
                          'অবস্থা দেখতে, ছবি দিতে বা বিশেষজ্ঞ খুঁজতে একটি সার্ভিস অনুরোধ পোস্ট করুন।',
                        ),
                        icon: Icons.assignment_outlined,
                        scrollable: false,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final req = _items[index];
                        final isOpen = req.status.toLowerCase() == 'open';
                        final budgetLabel = req.budget > 0
                            ? '৳${Formatters.localizeDigits(req.budget.toStringAsFixed(0))}'
                            : context.pick(
                                'Budget not set',
                                'বাজেট দেওয়া হয়নি',
                              );
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: tokens.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: tokens.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      req.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colorScheme.onSurface,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SkaviaBadge(
                                    label: context.localized(req.status),
                                    tone: isOpen
                                        ? SkaviaBadgeTone.success
                                        : SkaviaBadgeTone.neutral,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${context.localized(CategoryResolver.displayName(req.categoryId))} · ${req.location} · $budgetLabel',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.secondaryText,
                                ),
                              ),
                              if (req.attachmentUrls.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  context.pick(
                                    '${req.attachmentUrls.length} attachment(s)',
                                    '${Formatters.toBengaliDigits(req.attachmentUrls.length)}টি ফাইল যুক্ত',
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: tokens.brandAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (isOpen) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(context);
                                        Navigator.pushNamed(
                                          context,
                                          AppRoutes.candidateMatches,
                                          arguments: {
                                            'requirementId': req.requirementId,
                                            'requirementTitle': req.title,
                                            'requirementZone': req.location,
                                            'budget': req.budget,
                                            'isComplexProject':
                                                req.isComplexProject,
                                            'categoryId': req.categoryId,
                                          },
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        context.pick('Matches', 'মিল'),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _openIncomingBids(req),
                                      icon: const Icon(
                                        Icons.gavel_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        context.pick('Bids', 'প্রস্তাব'),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _editRequirement(req),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        context.pick('Edit', 'সম্পাদনা'),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => _cancelRequirement(req),
                                      child: Text(
                                        context.pick(
                                          'Cancel Post',
                                          'পোস্ট বাতিল করুন',
                                        ),
                                        style: TextStyle(
                                          color: colorScheme.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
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
