import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/skavia_brand_image.dart';
import '../../../authentication/presentation/controllers/auth_controller.dart';
import '../../data/datasources/worker_profile_remote_datasource.dart';
import '../widgets/worker_availability_section.dart';
import '../widgets/worker_rate_zone_selector.dart';
import '../widgets/worker_skills_selector.dart';
import '../widgets/worker_verification_section.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/services/app_language_service.dart';

part 'worker_edit_profile_screen_data.dart';
part 'worker_edit_profile_screen_certificates.dart';

class WorkerEditProfileScreen extends StatefulWidget {
  const WorkerEditProfileScreen({super.key});

  @override
  State<WorkerEditProfileScreen> createState() =>
      _WorkerEditProfileScreenState();
}

/// What the parts of this screen share.
abstract class _WorkerEditProfileScreenStateBase
    extends State<WorkerEditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final WorkerProfileRemoteDataSource _dataSource =
      WorkerProfileRemoteDataSource();

  final _titleController = TextEditingController();

  final _rateController = TextEditingController();

  final _experienceController = TextEditingController(text: '2');

  final _bioController = TextEditingController();

  final AuthController _authController = AuthController();

  String _workingArea = 'All Dhaka City';

  String _verificationStatus = 'Unverified';

  String _nidStatus = 'unverified';

  String? _selectedCategoryId;

  String? _selectedBranchId;

  List<Map<String, dynamic>> _categories = [];

  List<Map<String, dynamic>> _allSkills = [];

  Set<String> _selectedSkillIds = {};

  List<Map<String, dynamic>> _certificates = [];

  bool _isMetadataLoading = true;

  bool _isAvailable = true;

  bool _isLoading = false;

  bool _nidUploaded = false;

  bool _certUploaded = false;

  final List<String> _workingZones = [
    'All Dhaka City',
    'Gulshan, Banani & Baridhara',
    'Dhanmondi & Lalmatia',
    'Uttara & Airport Zone',
    'Mirpur & Pallabi',
    'Motijheel & Old Dhaka',
  ];
}

class _WorkerEditProfileScreenState extends _WorkerEditProfileScreenStateBase
    with
        _WorkerEditProfileScreenStateData,
        _WorkerEditProfileScreenStateCertificates {
  @override
  void initState() {
    super.initState();
    _loadCachedDraft();
    _fetchWorkerProfile();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _rateController.dispose();
    _experienceController.dispose();
    _bioController.dispose();
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      context.pick('Worker Profile', 'কর্মী প্রোফাইল'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: tokens.cardBg,
                      shape: BoxShape.circle,
                    ),
                    child: SkaviaBrandImage(
                      assetPath: AppAssets.emblem,
                      height: 22,
                      width: 22,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.engineering_rounded,
                        size: 18,
                        color: tokens.brandAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Curved 32dp Sheet Form Container
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: tokens.sheetBg,
                  borderRadius: AppDimensions.roundedSheetTop,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        WorkerVerificationBanner(
                          verificationStatus: _verificationStatus,
                        ),
                        const SizedBox(height: 20),

                        // Availability Toggle Switch
                        WorkerAvailabilitySection(
                          isAvailable: _isAvailable,
                          onAvailabilityChanged: (val) =>
                              setState(() => _isAvailable = val),
                        ),
                        const SizedBox(height: 20),

                        AppTextField(
                          controller: _titleController,
                          label: context.pick(
                            'Trade Specialization / Title',
                            'কাজের ধরন / পদবি',
                          ),
                          hint: context.pick(
                            'e.g. Master Electrician, Senior Plumber',
                            'যেমন: মাস্টার ইলেকট্রিশিয়ান, সিনিয়র প্লাম্বার',
                          ),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                              ? context.pick(
                                  'Please enter your title',
                                  'আপনার পদবি লিখুন',
                                )
                              : null,
                        ),
                        const SizedBox(height: 16),

                        if (_categories.isNotEmpty) ...[
                          Text(
                            context.pick(
                              'Primary Trade Category',
                              'কাজের প্রধান বিভাগ',
                            ),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.secondaryText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue:
                                _categories.any(
                                  (c) =>
                                      c['category_id']?.toString() ==
                                      _selectedCategoryId,
                                )
                                ? _selectedCategoryId
                                : null,
                            isExpanded: true,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: tokens.inputBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: tokens.border),
                              ),
                            ),
                            hint: Text(
                              context.pick(
                                'Select primary category',
                                'প্রধান বিভাগ বেছে নিন',
                              ),
                            ),
                            items: _categories.map((cat) {
                              return DropdownMenuItem<String>(
                                value: cat['category_id']?.toString(),
                                child: Text(
                                  AppLanguageService.getCategoryName(
                                    cat['slug']?.toString() ?? '',
                                    cat['name']?.toString() ??
                                        context.pick(
                                          'Category',
                                          'সার্ভিসের ধরন',
                                        ),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              final matched = _categories.where(
                                (c) => c['category_id']?.toString() == val,
                              );
                              setState(() {
                                _selectedCategoryId = val;
                                _selectedBranchId = matched.isNotEmpty
                                    ? matched.first['branch_id']?.toString()
                                    : _selectedBranchId;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Expected Rate & Working Zone
                        WorkerRateZoneSelector(
                          rateController: _rateController,
                          workingArea: _workingArea,
                          workingZones: _workingZones,
                          onZoneChanged: (val) =>
                              setState(() => _workingArea = val),
                        ),
                        const SizedBox(height: 16),

                        AppTextField(
                          controller: _experienceController,
                          label: context.pick(
                            'Years of Experience',
                            'অভিজ্ঞতা (বছর)',
                          ),
                          hint: 'e.g. 5',
                          keyboardType: TextInputType.number,
                          validator: (val) {
                            final years = int.tryParse((val ?? '').trim());
                            if (years == null || years < 0 || years > 60) {
                              return context.pick(
                                'Enter valid years (0-60)',
                                '০ থেকে ৬০-এর মধ্যে সঠিক বছর লিখুন',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        WorkerSkillsSelector(
                          availableSkills: _filteredSkills,
                          selectedSkillIds: _selectedSkillIds,
                          isLoading: _isMetadataLoading,
                          onToggleSkill: (skillId) {
                            setState(() {
                              if (_selectedSkillIds.contains(skillId)) {
                                _selectedSkillIds.remove(skillId);
                              } else {
                                _selectedSkillIds.add(skillId);
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 16),

                        AppTextField(
                          controller: _bioController,
                          label: context.pick(
                            'Professional Summary & Experience',
                            'নিজের কাজ ও অভিজ্ঞতার সারাংশ',
                          ),
                          hint: context.pick(
                            'Describe your certifications, experience, and past commercial/home repairs...',
                            'আপনার সার্টিফিকেট, অভিজ্ঞতা ও আগের কাজের কথা লিখুন...',
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 24),

                        WorkerDocumentUploadSection(
                          nidUploaded: _nidUploaded,
                          nidStatusLabel: _nidStatus == 'verified'
                              ? context.pick('Verified', 'যাচাইকৃত')
                              : (_nidStatus == 'pending'
                                    ? context.pick('Under Review', 'যাচাই চলছে')
                                    : context.pick(
                                        'Tap to Verify',
                                        'যাচাই করতে চাপুন',
                                      )),
                          onToggleNid: () async {
                            await Navigator.pushNamed(
                              context,
                              AppRoutes.nidVerification,
                            );
                            if (mounted) {
                              await _fetchWorkerProfile();
                            }
                          },
                          certUploaded: _certUploaded,
                          certificateCount: _certificates.length,
                          onToggleCert: _openCertificateUploadSheet,
                        ),
                        if (_certificates.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ..._certificates.map((cert) {
                            final isVerifiedCert = cert['is_verified'] == true;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tokens.subtleCardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: tokens.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isVerifiedCert
                                        ? Icons.verified_rounded
                                        : Icons.workspace_premium_outlined,
                                    size: 18,
                                    color: isVerifiedCert
                                        ? AppColors.statusActive
                                        : tokens.brandAccent,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cert['title']?.toString() ??
                                              context.pick(
                                                'Certificate',
                                                'সার্টিফিকেট',
                                              ),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          cert['issuing_organization']
                                                  ?.toString() ??
                                              '',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: tokens.secondaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    isVerifiedCert
                                        ? context.pick('Verified', 'যাচাইকৃত')
                                        : context.pick('Pending', 'অপেক্ষমাণ'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isVerifiedCert
                                          ? AppColors.statusActive
                                          : tokens.warning,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                        const SizedBox(height: 32),

                        AppButton(
                          text: _isLoading
                              ? context.pick('Saving...', 'সংরক্ষণ হচ্ছে...')
                              : context.pick(
                                  'Save Profile Changes',
                                  'প্রোফাইল সংরক্ষণ করুন',
                                ),
                          isLoading: _isLoading,
                          onPressed: _handleSaveProfile,
                        ),
                      ],
                    ),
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
