import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../data/datasources/saved_workers_datasource.dart';

class SavedWorkersScreen extends StatefulWidget {
  final SavedWorkersDataSource dataSource;

  const SavedWorkersScreen({
    super.key,
    this.dataSource = const SavedWorkersDataSource(),
  });

  @override
  State<SavedWorkersScreen> createState() => _SavedWorkersScreenState();
}

class _SavedWorkersScreenState extends State<SavedWorkersScreen> {
  List<SavedWorker>? _workers;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final workers = await widget.dataSource.fetchAll();
      if (!mounted) return;
      setState(() {
        _workers = workers;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
    }
  }

  Future<void> _remove(SavedWorker worker) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.dataSource.setSaved(worker.workerProfileId, false);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userErrorText(e))));
      return;
    }
    if (!mounted) return;
    setState(
      () => _workers = _workers
          ?.where((w) => w.workerProfileId != worker.workerProfileId)
          .toList(),
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          pickText('Removed from saved.', 'সেভ করা তালিকা থেকে সরানো হয়েছে।'),
        ),
        action: SnackBarAction(
          label: pickText('Undo', 'ফিরিয়ে আনুন'),
          onPressed: () async {
            try {
              await widget.dataSource.setSaved(worker.workerProfileId, true);
            } catch (_) {}
            await _load();
          },
        ),
      ),
    );
  }

  Future<void> _open(SavedWorker worker) async {
    await Navigator.pushNamed(
      context,
      AppRoutes.workerProfile,
      arguments: {
        'workerProfileId': worker.workerProfileId,
        'name': worker.name,
        'title': worker.title,
        'rating': worker.rating,
        'reviewsCount': worker.reviews,
        'experience': worker.years > 0
            ? pickText('${worker.years} years', '${worker.years} বছর')
            : '',
        'location': worker.area,
        // The profile screen reads the number back, so digits stay as they are.
        'hourlyRate': worker.hourlyRate > 0
            ? '৳ ${worker.hourlyRate.toStringAsFixed(0)}/${pickText('hr', 'ঘণ্টা')}'
            : pickText('Rate on Request', 'দাম জেনে নিন'),
        'avatarUrl': worker.avatarUrl,
        'isVerified': worker.isVerified,
      },
    );
    if (mounted) await _load();
  }

  Widget _tile(BuildContext context, SavedWorker worker) {
    final tokens = context.skavia;
    final details = [
      if (worker.title.isNotEmpty) worker.title,
      if (worker.area.isNotEmpty) context.localized(worker.area),
    ].join(' · ');
    final rating = worker.reviews > 0
        ? Formatters.localizeDigits(
            '★ ${worker.rating.toStringAsFixed(1)} (${worker.reviews})',
          )
        : context.pick('No reviews yet', 'এখনও রিভিউ নেই');
    return Material(
      color: tokens.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        side: BorderSide(color: tokens.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(worker),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              UserAvatar(
                imageUrl: worker.avatarUrl,
                name: worker.name,
                radius: 22,
                isVerified: worker.isVerified,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.localized(worker.name),
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Text(details, style: context.textTheme.bodySmall),
                    Text(
                      rating,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: tokens.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _remove(worker),
                tooltip: context.pick('Remove from saved', 'তালিকা থেকে সরান'),
                icon: Icon(Icons.bookmark_rounded, color: tokens.brandAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workers = _workers;
    final Widget body;
    if (workers == null) {
      body = _error == null
          ? const Center(child: CircularProgressIndicator())
          : ErrorView(
              title: context.pick(
                'Could not load the list',
                'তালিকা আনা যায়নি',
              ),
              message: _error!,
              onRetry: () {
                setState(() => _error = null);
                _load();
              },
            );
    } else if (workers.isEmpty) {
      body = EmptyDataView(
        icon: Icons.bookmark_border_rounded,
        title: context.pick(
          'No saved specialists',
          'কোনো বিশেষজ্ঞ সেভ করা নেই',
        ),
        message: context.pick(
          'Tap the bookmark on a specialist to find them here later.',
          'বিশেষজ্ঞের প্রোফাইলে বুকমার্ক চাপলে পরে এখানে পাবেন।',
        ),
        actionText: context.pick('Browse services', 'সার্ভিস দেখুন'),
        onAction: () => Navigator.pushNamed(context, AppRoutes.categoryCatalog),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: workers.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppDimensions.space12),
        itemBuilder: (context, index) => _tile(context, workers[index]),
      );
    }
    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Saved specialists', 'সেভ করা বিশেষজ্ঞ'),
      ),
      body: SafeArea(child: body),
    );
  }
}
