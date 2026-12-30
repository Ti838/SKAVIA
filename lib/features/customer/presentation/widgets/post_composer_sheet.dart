import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../data/datasources/live_job_feed_datasource.dart';
import '../../data/models/requirement_model.dart';
import '../../domain/requirement_post_rules.dart';
import 'post_composer_fields.dart';
import 'post_type_selector.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Modal composer for posting jobs, service requests, or professional updates.
class PostComposerSheet extends StatefulWidget {
  final String initialPostType;
  final Function(JobRequirementItem newItem)? onPostCreated;

  const PostComposerSheet({
    super.key,
    this.initialPostType = 'Job',
    this.onPostCreated,
  });

  static void show(
    BuildContext context, {
    String initialPostType = 'Job',
    Function(JobRequirementItem)? onPostCreated,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => PostComposerSheet(
        initialPostType: initialPostType,
        onPostCreated: onPostCreated,
      ),
    );
  }

  @override
  State<PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends State<PostComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _budgetController = TextEditingController();
  final AuthController _authController = AuthController();

  late String _postType;
  late final bool _isWorkerMode;
  String _selectedCategory = 'cat_electrical';
  String _selectedLocation = 'Dhanmondi, Dhaka';
  String _urgency = 'Standard';
  bool _isSubmitting = false;
  File? _attachedImage;

  final Map<String, String> _categories = const {
    'cat_electrical': 'Electrical',
    'cat_ac_hvac': 'HVAC & AC',
    'cat_plumbing': 'Plumbing',
    'cat_civil_carpentry': 'Carpentry',
    'cat_it_creative': 'IT & Security',
    'cat_renovation': 'Interior & Paint',
  };

  @override
  void initState() {
    super.initState();
    // A worker posts professional updates; jobs and requests are client posts.
    _isWorkerMode = RequirementPostRules.isWorkerMode(currentAppUserId());
    _postType = _isWorkerMode ? 'Professional Update' : widget.initialPostType;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _budgetController.dispose();
    _authController.dispose();
    super.dispose();
  }

  void _showMediaSourceDialog() {
    final isBn = AppLanguageService.isBengali;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_rounded,
                  color: AppColors.primarySky,
                ),
                title: Text(
                  isBn ? 'ক্যামেরা দিয়ে ছবি তুলুন' : 'Take Photo with Camera',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickMedia(fromCamera: true);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppColors.primarySky,
                ),
                title: Text(
                  isBn ? 'গ্যালারি থেকে ছবি বেছে নিন' : 'Choose from Gallery',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickMedia(fromCamera: false);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickMedia({required bool fromCamera}) async {
    final file = await MediaPickerService.pickImage(fromCamera: fromCamera);
    if (file != null && mounted) {
      final compressed = await MediaPickerService.compressToJpeg(file);
      setState(() => _attachedImage = compressed);
    }
  }

  Future<void> _submitPost() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    final user = _authController.user;
    if (user == null) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'Please sign in to publish a post.',
          'পোস্ট করতে সাইন ইন করুন।',
        ),
      );
      return;
    }

    final client = tryGetSupabaseClient();
    if (client == null) {
      UiFeedbackHelper.showError(
        context,
        pickText(
          'An active backend connection is required to publish posts.',
          'পোস্ট করতে ইন্টারনেট সংযোগ লাগবে।',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final rawTitle = _titleController.text.trim();
    final desc = _descController.text.trim();
    final budgetText = _budgetController.text.trim();
    final budget = budgetText.isEmpty
        ? 0.0
        : (double.tryParse(budgetText) ?? 0.0);
    final catName = _categories[_selectedCategory] ?? 'General';
    final normalizedUrgency = CategoryResolver.normalizeUrgency(_urgency);
    final normalizedType = CategoryResolver.normalizeRequirementType(
      _postType == 'Service Request' ? 'Complex' : 'Simple',
    );
    final persistedTitle = _postType == 'Professional Update'
        ? '${LiveJobFeedDataSource.updatePrefix}$rawTitle'
        : rawTitle;

    try {
      String? uploadedMediaUrl;
      if (_attachedImage != null) {
        try {
          final storageRes = await RemoteStorageDataSource().uploadFileDetailed(
            file: _attachedImage!,
            path: 'posts/${DateTime.now().millisecondsSinceEpoch}.jpg',
            bucket: StorageBuckets.projectFiles,
          );
          if (storageRes.isSuccess) {
            uploadedMediaUrl = storageRes.url;
          }
        } catch (e) {
          debugPrint('[PostComposer] Image upload warning: $e');
        }
      }

      final finalDesc = uploadedMediaUrl != null
          ? '[img]$uploadedMediaUrl[/img]\n$desc'
          : desc;

      final resolvedCategoryUuid = await CategoryResolver.resolveCategoryUuid(
        client,
        _selectedCategory,
      );

      final inserted = await client
          .from(DatabaseTables.requirements)
          .insert({
            'submitted_by': user.uid,
            'category_id': ?resolvedCategoryUuid,
            'title': persistedTitle,
            'description': finalDesc,
            'requirement_type': normalizedType,
            'budget': budget,
            'location': _selectedLocation,
            'urgency': normalizedUrgency,
            'status': 'Open',
          })
          .select('requirement_id')
          .single();

      final reqId = inserted['requirement_id']?.toString() ?? '';

      final newItem = JobRequirementItem(
        id: reqId,
        title: rawTitle,
        category: catName,
        categoryId: resolvedCategoryUuid ?? _selectedCategory,
        description: desc,
        location: _selectedLocation,
        budgetMin: budget,
        budgetMax: budget,
        urgency: normalizedUrgency,
        timeAgo: 'Just now',
        clientName:
            user.displayName ?? user.email?.split('@').first ?? 'SKAVIA Member',
        postType: _postType,
        authorRole: 'Member',
        status: 'Open',
        likesCount: 0,
        commentsCount: 0,
        submittedBy: user.uid,
        mediaUrl: uploadedMediaUrl,
      );

      if (mounted) {
        widget.onPostCreated?.call(newItem);
        Navigator.pop(context);
        UiFeedbackHelper.showSuccess(
          context,
          AppLanguageService.isBengali
              ? 'পোস্ট সফলভাবে প্রকাশিত হয়েছে!'
              : 'Post published successfully.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        UiFeedbackHelper.showError(
          context,
          AppLanguageService.isBengali
              ? 'পোস্ট প্রকাশ করা যায়নি। আবার চেষ্টা করুন।'
              : 'Could not publish your post. Please try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBn = AppLanguageService.isBengali;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.84,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusMd,
                      ),
                    ),
                    child: Icon(
                      Icons.edit_note_rounded,
                      color: colorScheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isBn ? 'নতুন পোস্ট তৈরি করুন' : 'Create Post',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isBn ? 'বন্ধ করুন' : 'Close',
                    icon: Icon(
                      Icons.close_rounded,
                      color: tokens.secondaryText,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Divider(height: 12, color: tokens.border),
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottomInset),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isWorkerMode)
                        Text(
                          context.pick(
                            'Posting as a worker: this is a professional update. Switch to Client to post a job.',
                            'কর্মী হিসেবে পোস্ট করছেন: এটি একটি পেশাগত আপডেট। কাজ পোস্ট করতে ক্লায়েন্ট মোডে যান।',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.secondaryText,
                          ),
                        )
                      else
                        PostTypeSelector(
                          selectedType: _postType,
                          onTypeChanged: (type) =>
                              setState(() => _postType = type),
                        ),
                      const SizedBox(height: 18),
                      PostComposerFields(
                        titleController: _titleController,
                        descController: _descController,
                        budgetController: _budgetController,
                        selectedCategory: _selectedCategory,
                        onCategoryChanged: (cat) =>
                            setState(() => _selectedCategory = cat),
                        selectedLocation: _selectedLocation,
                        onLocationChanged: (loc) =>
                            setState(() => _selectedLocation = loc),
                        urgency: _urgency,
                        onUrgencyChanged: (urg) =>
                            setState(() => _urgency = urg),
                        categories: _categories,
                        attachedImage: _attachedImage,
                        onPickImage: _showMediaSourceDialog,
                        onRemoveImage: () =>
                            setState(() => _attachedImage = null),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        text: isBn ? 'পোস্ট প্রকাশ করুন' : 'Publish Post',
                        isLoading: _isSubmitting,
                        onPressed: _isSubmitting ? null : _submitPost,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
