import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../data/datasources/customer_remote_datasource.dart';
import '../../domain/entities/requirement_entity.dart';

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
    try {
      await _dataSource.cancelRequirement(
        requirementId: req.requirementId,
        clientId: widget.clientId,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not cancel this requirement. Refresh and try again.',
          ),
        ),
      );
      await _load();
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Requirement cancelled.')));
    await _load();
  }

  Future<void> _openIncomingBids(RequirementEntity req) async {
    late final List<Map<String, dynamic>> bids;
    try {
      bids = await _dataSource.fetchRequirementBids(req.requirementId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load proposals. Please try again.'),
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
                  'Incoming Proposals • ${req.title}',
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
                        'No specialist proposals submitted yet. Check Matches to invite technicians.',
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
                            'Verified Specialist';
                        final title = wp?['title']?.toString() ?? 'Specialist';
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
                                    '৳${price.toStringAsFixed(0)}',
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
                                  'ETA: $eta',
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
                                                      const SnackBar(
                                                        content: Text(
                                                          'Specialist hired! Booking dispatch created.',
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
                                                          'Could not accept proposal.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                    child: Text(
                                      hiring ? 'Assigning...' : 'Accept & Hire',
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  'Status: $status',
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
                      'My Posted Requirements',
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
                            const Text(
                              'Could not load your requirements. Check your connection and try again.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _items.isEmpty
                  ? const SingleChildScrollView(
                      physics: AlwaysScrollableScrollPhysics(),
                      child: EmptyDataView(
                        title: 'No Requirements Posted',
                        message: 'Post a service requirement to track status, upload photos, or launch specialist matching.',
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
                            ? '৳${req.budget.toStringAsFixed(0)}'
                            : 'Budget not set';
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
                                    label: req.status,
                                    tone: isOpen
                                        ? SkaviaBadgeTone.success
                                        : SkaviaBadgeTone.neutral,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${CategoryResolver.displayName(req.categoryId)} · ${req.location} · $budgetLabel',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.secondaryText,
                                ),
                              ),
                              if (req.attachmentUrls.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${req.attachmentUrls.length} attachment(s)',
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
                                      label: const Text('Matches'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _openIncomingBids(req),
                                      icon: const Icon(
                                        Icons.gavel_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Bids'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _editRequirement(req),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton(
                                      onPressed: () => _cancelRequirement(req),
                                      child: Text(
                                        'Cancel Post',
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
