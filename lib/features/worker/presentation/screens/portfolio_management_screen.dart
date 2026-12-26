import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/dialogs/confirmation_dialog.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/storage_network_image.dart';
import '../../data/datasources/worker_profile_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen enabling skilled workers to showcase past projects and verified work samples
/// backed by PostgreSQL `portfolio_items` and Supabase Storage `portfolios` (`FR-B06`).
class PortfolioManagementScreen extends StatefulWidget {
  const PortfolioManagementScreen({super.key});

  @override
  State<PortfolioManagementScreen> createState() =>
      _PortfolioManagementScreenState();
}

class _PortfolioManagementScreenState extends State<PortfolioManagementScreen> {
  final WorkerProfileRemoteDataSource _dataSource =
      WorkerProfileRemoteDataSource();
  bool _isLoading = true;
  String? _loadError;
  List<Map<String, dynamic>> _portfolioItems = [];

  @override
  void initState() {
    super.initState();
    _loadPortfolio();
  }

  String _safeCurrentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _loadPortfolio() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final uid = _safeCurrentUid();
      final items = await _dataSource.fetchPortfolioItems(uid);
      if (mounted) {
        setState(() {
          _portfolioItems = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteItem(String portfolioId) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: pickText('Remove Work Sample?', 'কাজের নমুনা মুছবেন?'),
      message: pickText(
        'This removes the project sample from your public portfolio.',
        'আপনার প্রকাশিত পোর্টফোলিও থেকে এই কাজের নমুনা মুছে যাবে।',
      ),
      confirmText: pickText('Remove', 'মুছুন'),
      isDestructive: true,
    );
    if (confirmed != true) return;
    try {
      await _dataSource.deletePortfolioItem(portfolioId);
      await _loadPortfolio();
      if (mounted) {
        UiFeedbackHelper.showSuccess(
          context,
          pickText('Work sample removed.', 'কাজের নমুনা মুছে ফেলা হয়েছে।'),
        );
      }
    } catch (e) {
      if (mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Failed removing sample. ${userErrorText(e)}',
            'নমুনা মোছা যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    }
  }

  void _addNewProject() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final skillController = TextEditingController();
    File? pickedPhoto;
    bool isPublishing = false;
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: tokens.sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: tokens.border)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tokens.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  pickText('Add Verified Work Sample', 'কাজের নমুনা যোগ করুন'),
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleController,
                  style: TextStyle(color: colorScheme.onSurface),
                  decoration: InputDecoration(
                    labelText: pickText('Project Title', 'প্রজেক্টের শিরোনাম'),
                    hintText: pickText(
                      'e.g. Modern Residential Rewiring',
                      'যেমন: আধুনিক বাসার নতুন ওয়্যারিং',
                    ),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  maxLines: 3,
                  style: TextStyle(color: colorScheme.onSurface),
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Work Description & Deliverables',
                      'কাজের বিবরণ ও ফলাফল',
                    ),
                    hintText: pickText(
                      'Describe the challenge, tools used, and outcome',
                      'সমস্যা, ব্যবহৃত যন্ত্রপাতি ও ফলাফল লিখুন',
                    ),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: skillController,
                  style: TextStyle(color: colorScheme.onSurface),
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Tags / Skills (comma separated)',
                      'ট্যাগ / দক্ষতা (কমা দিয়ে আলাদা করুন)',
                    ),
                    hintText: pickText(
                      'e.g. Electrical, Smart Home, Safety',
                      'যেমন: ইলেকট্রিক্যাল, স্মার্ট হোম, নিরাপত্তা',
                    ),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isPublishing
                      ? null
                      : () async {
                          final file = await MediaPickerService.pickImage();
                          if (file != null) {
                            setSheetState(() => pickedPhoto = file);
                          }
                        },
                  icon: Icon(
                    pickedPhoto != null
                        ? Icons.check_circle_rounded
                        : Icons.add_photo_alternate_outlined,
                  ),
                  label: Text(
                    pickedPhoto != null
                        ? pickText(
                            'Work Sample Photo Attached',
                            'কাজের ছবি যুক্ত হয়েছে',
                          )
                        : pickText(
                            'Attach Work Photo (Optional)',
                            'কাজের ছবি যোগ করুন (ঐচ্ছিক)',
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                AppButton(
                  text: isPublishing
                      ? pickText('Publishing...', 'প্রকাশ হচ্ছে...')
                      : pickText(
                          'Publish to Portfolio',
                          'পোর্টফোলিওতে প্রকাশ করুন',
                        ),
                  isLoading: isPublishing,
                  onPressed: isPublishing
                      ? null
                      : () async {
                          final cleanTitle = titleController.text.trim();
                          if (cleanTitle.isEmpty) {
                            UiFeedbackHelper.showError(
                              context,
                              pickText(
                                'Please enter a project title.',
                                'প্রজেক্টের শিরোনাম লিখুন।',
                              ),
                            );
                            return;
                          }
                          final uid = _safeCurrentUid();
                          final tags = skillController.text.trim().isNotEmpty
                              ? skillController.text
                                    .split(',')
                                    .map((s) => s.trim())
                                    .where((s) => s.isNotEmpty)
                                    .toList()
                              : <String>['Certified Workmanship'];
                          final desc = descController.text.trim().isNotEmpty
                              ? descController.text.trim()
                              : 'Completed to verified SKAVIA trade standards.';

                          setSheetState(() => isPublishing = true);
                          try {
                            await _dataSource.addPortfolioItem(
                              userId: uid,
                              title: cleanTitle,
                              description: desc,
                              tags: tags,
                              imageFile: pickedPhoto,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadPortfolio();
                            if (mounted) {
                              UiFeedbackHelper.showSuccess(
                                context,
                                pickText(
                                  'Portfolio work sample published!',
                                  'কাজের নমুনা প্রকাশ হয়েছে!',
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() => isPublishing = false);
                            if (mounted) {
                              UiFeedbackHelper.showError(
                                context,
                                pickText(
                                  'Could not publish portfolio item. ${userErrorText(e)}',
                                  'নমুনা প্রকাশ করা যায়নি। ${userErrorText(e)}',
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      titleController.dispose();
      descController.dispose();
      skillController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: context.pick(
          'Work Samples & Portfolio',
          'কাজের নমুনা ও পোর্টফোলিও',
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(
              Icons.add_circle_outline_rounded,
              size: 24,
              color: colorScheme.onSurface,
            ),
            onPressed: _addNewProject,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: tokens.brandAccent))
          : _loadError != null && _portfolioItems.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.pick(
                        'Could not load portfolio items.',
                        'পোর্টফোলিও লোড করা যায়নি।',
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _loadPortfolio,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(context.pick('Retry', 'আবার চেষ্টা করুন')),
                    ),
                  ],
                ),
              ),
            )
          : _portfolioItems.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.work_outline_rounded,
                      size: 56,
                      color: tokens.mutedText,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.pick(
                        'No Work Samples Yet',
                        'এখনও কোনো কাজের নমুনা নেই',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.pick(
                        'Add your completed projects and verified trade work samples to showcase your skills to clients.',
                        'গ্রাহকদের আপনার দক্ষতা দেখাতে শেষ করা কাজের নমুনা যোগ করুন।',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: tokens.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: _addNewProject,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        context.pick(
                          'Add First Work Sample',
                          'প্রথম কাজের নমুনা যোগ করুন',
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              itemCount: _portfolioItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final item = _portfolioItems[index];
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.cardBg,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.radiusLarge,
                    ),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.softBlueBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item['category'] as String,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tokens.brandAccent,
                              ),
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (item['verified'] == true) ...[
                                Icon(
                                  Icons.verified_rounded,
                                  size: 14,
                                  color: tokens.brandAccent,
                                ),
                                Text(
                                  context.pick('Verified', 'যাচাইকৃত'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.brandAccent,
                                  ),
                                ),
                              ],
                              Text(
                                item['year'] as String,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: tokens.secondaryText,
                                ),
                              ),
                              if (item['portfolio_id'] != null)
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: context.pick(
                                    'Remove sample',
                                    'নমুনা মুছুন',
                                  ),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: tokens.mutedText,
                                  ),
                                  onPressed: () => _deleteItem(
                                    item['portfolio_id'].toString(),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      if ((item['image_url']?.toString() ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: StorageNetworkImage(
                            source: item['image_url'].toString(),
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_) => const SizedBox.shrink(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        item['title'] as String,
                        style: TextStyle(
                          fontFamily: AppTypography.headingFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item['description'] as String,
                        style: TextStyle(
                          fontSize: 13,
                          color: tokens.secondaryText,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: (item['skills'] as List<dynamic>).map((
                          skill,
                        ) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.subtleCardBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: tokens.subtleBorder),
                            ),
                            child: Text(
                              skill.toString(),
                              style: TextStyle(
                                fontSize: 11,
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNewProject,
        backgroundColor: tokens.brandAccent,
        foregroundColor: tokens.onBrandAccent,
        icon: const Icon(Icons.add_rounded),
        label: Text(context.pick('Add Work Sample', 'নমুনা যোগ করুন')),
      ),
    );
  }
}
