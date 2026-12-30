import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/services/skavia_ai_service.dart';
import '../../../../core/utils/category_resolver.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../data/datasources/catalog_remote_datasource.dart';
import '../../data/models/category_model.dart';
import '../../domain/entities/requirement_entity.dart';
import '../../domain/requirement_post_rules.dart';
import '../controllers/post_requirement_controller.dart';
import '../widgets/post_requirement_ai_button.dart';
import '../widgets/post_requirement_category_picker.dart';
import '../widgets/post_requirement_deadline_selector.dart';
import '../widgets/post_requirement_header.dart';
import '../widgets/post_requirement_location_budget_picker.dart';
import '../widgets/post_requirement_stepper.dart';
import '../widgets/post_requirement_success_dialog.dart';
import '../widgets/requirement_type_selector.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

part 'post_requirement_screen_actions.dart';

class PostRequirementScreen extends StatefulWidget {
  final String? preselectedCategory;
  final String? initialTitle;
  final String? initialDescription;
  final RequirementEntity? existingRequirement;

  const PostRequirementScreen({
    super.key,
    this.preselectedCategory,
    this.initialTitle,
    this.initialDescription,
    this.existingRequirement,
  });

  @override
  State<PostRequirementScreen> createState() => _PostRequirementScreenState();
}

/// What the parts of this screen share.
abstract class _PostRequirementScreenStateBase
    extends State<PostRequirementScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();

  final _descriptionController = TextEditingController();

  final _budgetController = TextEditingController();

  final _locationController = TextEditingController();

  final AuthController _authController = AuthController();

  final PostRequirementController _reqController = PostRequirementController();

  String _requirementType = 'Individual';

  // 'Individual' vs 'Team Project'
  String _selectedCategory = '';

  String _selectedUrgency = 'Medium';

  DateTime? _selectedDeadline;

  List<CategoryModel> _categories = const [];

  bool _loadingCategories = true;

  final List<String> _existingAttachmentUrls = [];

  final List<File> _pendingAttachmentFiles = [];

  static const List<String> _urgencyLevels = [
    'Low',
    'Medium',
    'High',
    'Emergency',
  ];

  bool _isSubmitting = false;

  bool _isDiagnosing = false;

  Map<String, dynamic>? _lastAiAnalysis;

  List<String> _candidateSkills = const [];

  /// The photo marker of an edited post, kept out of the text field and put
  /// back when saving.
  String _descriptionMediaMarker = '';

  bool get _isEditMode => widget.existingRequirement != null;
}

class _PostRequirementScreenState extends _PostRequirementScreenStateBase
    with _PostRequirementScreenStateActions {
  @override
  void initState() {
    super.initState();
    _titleController.text = widget.initialTitle ?? '';
    _descriptionController.text = widget.initialDescription ?? '';
    final existing = widget.existingRequirement;
    if (existing != null) {
      _titleController.text = existing.title;
      final parts = RequirementPostRules.splitDescription(existing.description);
      _descriptionMediaMarker = parts.marker;
      _descriptionController.text = parts.text;
      _budgetController.text = existing.budget.toStringAsFixed(0);
      _selectedCategory = existing.categoryId;
      _locationController.text = existing.location;
      _selectedDeadline = existing.requiredDate;
      _selectedUrgency =
          _PostRequirementScreenStateBase._urgencyLevels.contains(
            existing.urgency,
          )
          ? existing.urgency
          : 'Medium';
      _requirementType = existing.isComplexProject
          ? 'Team Project'
          : 'Individual';
      _existingAttachmentUrls.addAll(existing.attachmentUrls);
    } else if (widget.preselectedCategory != null) {
      _selectedCategory = widget.preselectedCategory!;
    }
    _loadCategories();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _budgetController.dispose();
    _locationController.dispose();
    _authController.dispose();
    _reqController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final safeSelectedCategory =
        _categories.any((category) => category.categoryId == _selectedCategory)
        ? _selectedCategory
        : null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar matching Screen 6 (Request a Service)
            PostRequirementHeader(onBack: () => Navigator.pop(context)),

            // Horizontal Stepper Indicator matching Screen 6
            const PostRequirementStepper(activeStep: 1),

            Divider(height: 1, color: tokens.border),

            // Form Container
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section Header matching Screen 6
                      Text(
                        context.pick('Service Details', 'সার্ভিসের বিস্তারিত'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Requirement Type Switcher (SRS Section 3.1.D)
                      RequirementTypeSelector(
                        selectedType: _requirementType,
                        onTypeChanged: (type) =>
                            setState(() => _requirementType = type),
                      ),

                      const SizedBox(height: 24),

                      // Trade Category Picker
                      PostRequirementCategoryPicker(
                        categories: _categories,
                        isLoading: _loadingCategories,
                        selectedCategory: safeSelectedCategory,
                        onCategoryChanged: (val) {
                          setState(() => _selectedCategory = val);
                        },
                      ),

                      const SizedBox(height: 20),

                      // Service Title matching Screen 6
                      AppTextField(
                        controller: _titleController,
                        label: context.pick(
                          'Service Title',
                          'সার্ভিসের শিরোনাম',
                        ),
                        hint: context.pick(
                          'e.g. Mobile App Development',
                          'যেমন: মোবাইল অ্যাপ তৈরি',
                        ),
                        validator: (val) => (val == null || val.trim().isEmpty)
                            ? context.pick(
                                'Please enter a title',
                                'একটি শিরোনাম লিখুন',
                              )
                            : null,
                      ),

                      const SizedBox(height: 16),

                      // Description matching Screen 6
                      AppTextField(
                        controller: _descriptionController,
                        label: context.pick('Description', 'বিবরণ'),
                        hint: context.pick(
                          'Describe your requirements in detail...',
                          'আপনার প্রয়োজন বিস্তারিত লিখুন...',
                        ),
                        maxLines: 4,
                        validator: (val) => (val == null || val.trim().isEmpty)
                            ? context.pick(
                                'Please provide details',
                                'বিস্তারিত লিখুন',
                              )
                            : null,
                      ),

                      const SizedBox(height: 8),

                      // SKAVIA AI Auto-Diagnose Button
                      PostRequirementAiButton(
                        isDiagnosing: _isDiagnosing,
                        onDiagnose: _runAiDiagnosis,
                      ),

                      const SizedBox(height: 16),

                      // Deadline Selector
                      PostRequirementDeadlineSelector(
                        selectedDeadline: _selectedDeadline,
                        onDeadlineSelected: (picked) {
                          setState(() => _selectedDeadline = picked);
                        },
                      ),

                      const SizedBox(height: 16),

                      // Budget & Location Selector Section
                      PostRequirementLocationBudgetPicker(
                        budgetController: _budgetController,
                        locationController: _locationController,
                      ),

                      const SizedBox(height: 16),

                      // Urgency Level Chips
                      Text(
                        context.pick('Urgency', 'কতটা জরুরি'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: tokens.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _PostRequirementScreenStateBase._urgencyLevels
                            .map((level) {
                              final selected = _selectedUrgency == level;
                              return ChoiceChip(
                                label: Text(context.localized(level)),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _selectedUrgency = level),
                              );
                            })
                            .toList(),
                      ),
                      const SizedBox(height: 16),

                      // Site Photos / Reference Attachments
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              context.pick(
                                'Site Photos / Attachments',
                                'কাজের জায়গার ছবি / ফাইল',
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: tokens.secondaryText,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _pickAttachment,
                              icon: const Icon(
                                Icons.attach_file_rounded,
                                size: 18,
                              ),
                              label: Text(
                                context.pick('Add Photo', 'ছবি যোগ করুন'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_existingAttachmentUrls.isNotEmpty ||
                          _pendingAttachmentFiles.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ..._existingAttachmentUrls.asMap().entries.map((
                              entry,
                            ) {
                              return Chip(
                                label: Text(
                                  context.pick(
                                    'Saved Photo ${entry.key + 1}',
                                    'সংরক্ষিত ছবি ${entry.key + 1}',
                                  ),
                                ),
                                onDeleted: () => setState(
                                  () => _existingAttachmentUrls.removeAt(
                                    entry.key,
                                  ),
                                ),
                              );
                            }),
                            ..._pendingAttachmentFiles.asMap().entries.map((
                              entry,
                            ) {
                              final name = entry.value.uri.pathSegments.last;
                              return Chip(
                                label: Text(
                                  name.length > 18
                                      ? '${name.substring(0, 15)}...'
                                      : name,
                                ),
                                onDeleted: () => setState(
                                  () => _pendingAttachmentFiles.removeAt(
                                    entry.key,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Submit Button matching Screen 6 (Next / Save Changes)
                      AppButton(
                        text: _isSubmitting
                            ? context.pick(
                                'Saving Requirement...',
                                'সংরক্ষণ হচ্ছে...',
                              )
                            : (_isEditMode
                                  ? context.pick(
                                      'Save Changes',
                                      'পরিবর্তন সংরক্ষণ করুন',
                                    )
                                  : context.pick('Next', 'পরবর্তী')),
                        isLoading: _isSubmitting,
                        onPressed: _handleSubmitRequirement,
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
