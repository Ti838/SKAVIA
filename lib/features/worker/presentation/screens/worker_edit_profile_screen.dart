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

class WorkerEditProfileScreen extends StatefulWidget {
  const WorkerEditProfileScreen({super.key});

  @override
  State<WorkerEditProfileScreen> createState() =>
      _WorkerEditProfileScreenState();
}

class _WorkerEditProfileScreenState extends State<WorkerEditProfileScreen> {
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

  @override
  void initState() {
    super.initState();
    _loadCachedDraft();
    _fetchWorkerProfile();
  }

  void _loadCachedDraft() {
    final uid = _authController.user?.uid ?? '';
    final draft = _dataSource.loadCachedDraft(userId: uid);
    if (draft == null) return;
    if (draft['title'] is String) {
      _titleController.text = draft['title'] as String;
    }
    if (draft['rate'] != null) {
      _rateController.text = draft['rate'].toString();
    }
    if (draft['bio'] is String) _bioController.text = draft['bio'] as String;
    if (draft['experienceYears'] != null) {
      _experienceController.text = draft['experienceYears'].toString();
    }
    if (draft['categoryId'] is String) {
      _selectedCategoryId = draft['categoryId'] as String;
    }
    if (draft['branchId'] is String) {
      _selectedBranchId = draft['branchId'] as String;
    }
    if (draft['selectedSkillIds'] is List) {
      _selectedSkillIds = (draft['selectedSkillIds'] as List)
          .map((e) => e.toString())
          .toSet();
    }
    if (draft['workingArea'] is String &&
        _workingZones.contains(draft['workingArea'])) {
      _workingArea = draft['workingArea'] as String;
    }
    if (draft['isAvailable'] is bool) {
      _isAvailable = draft['isAvailable'] as bool;
    }
    if (draft['nidUploaded'] is bool) {
      _nidUploaded = draft['nidUploaded'] as bool;
    }
    if (draft['certUploaded'] is bool) {
      _certUploaded = draft['certUploaded'] as bool;
    }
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

  Future<void> _fetchWorkerProfile() async {
    final metadataFuture = _dataSource.fetchCatalogSkillsAndCategories();
    final user = _authController.user;
    final profileFuture = user != null
        ? _dataSource.fetchWorkerProfile(user.uid)
        : Future<Map<String, dynamic>?>.value(null);
    final certsFuture = user != null
        ? _dataSource.fetchCertificates(user.uid)
        : Future<List<Map<String, dynamic>>>.value(const []);

    final metadata = await metadataFuture;
    final response = await profileFuture;
    final certs = await certsFuture;

    if (!mounted) return;
    setState(() {
      _categories = metadata.categories;
      _allSkills = metadata.skills;
      _certificates = certs;
      _certUploaded = certs.isNotEmpty || _certUploaded;
      _isMetadataLoading = false;

      if (response != null) {
        if (response['title'] != null) {
          _titleController.text = response['title'].toString();
        }
        if (response['expected_rate'] != null) {
          _rateController.text = response['expected_rate'].toString();
        }
        final expVal = response['years_experience'] ?? response['experience_years'];
        if (expVal != null) {
          _experienceController.text = expVal.toString();
        }
        if (response['bio'] != null) {
          _bioController.text = response['bio'].toString();
        }
        if (response['category_id'] != null) {
          _selectedCategoryId = response['category_id'].toString();
        }
        if (response['branch_id'] != null) {
          _selectedBranchId = response['branch_id'].toString();
        }
        final area = response['working_area']?.toString();
        if (area != null && _workingZones.contains(area)) {
          _workingArea = area;
        }
        _verificationStatus =
            response['verification_status']?.toString() ?? _verificationStatus;
        _nidStatus = response['nid_status']?.toString() ?? _nidStatus;
        _nidUploaded =
            _nidStatus == 'verified' ||
            _nidStatus == 'pending' ||
            _nidUploaded;
        _isAvailable = response['is_available'] ?? true;

        final ws = response['worker_skills'];
        if (ws is List) {
          _selectedSkillIds = ws
              .whereType<Map>()
              .map((row) => row['skill_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();
        }
      }
    });
  }

  List<Map<String, dynamic>> get _filteredSkills {
    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      return _allSkills;
    }
    final matched = _allSkills
        .where((s) => s['category_id']?.toString() == _selectedCategoryId)
        .toList();
    return matched.isNotEmpty ? matched : _allSkills;
  }

  Future<void> _openCertificateUploadSheet() async {
    final user = _authController.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pickText('Please sign in to upload trade certificates.', 'কাজের সার্টিফিকেট আপলোড করতে সাইন ইন করুন।')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final certTitleController = TextEditingController();
    final issuerController = TextEditingController();
    dynamic pickedFile;
    bool isUploading = false;
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    await showModalBottomSheet<void>(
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
                Text(
                  pickText('Upload Private Trade Certificate', 'কাজের সার্টিফিকেট আপলোড করুন'),
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  pickText('Stored privately in SKAVIA encrypted certificates vault for Admin verification.', 'অ্যাডমিন যাচাইয়ের জন্য SKAVIA-তে গোপনে সংরক্ষিত থাকবে।'),
                  style: TextStyle(fontSize: 12, color: tokens.secondaryText),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: certTitleController,
                  decoration: InputDecoration(
                    labelText: pickText('Certificate / License Title', 'সার্টিফিকেট / লাইসেন্সের নাম'),
                    hintText: pickText('e.g. BTEB Electrical Installation Level-2', 'যেমন: BTEB Electrical Installation Level-2'),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: issuerController,
                  decoration: InputDecoration(
                    labelText: pickText('Issuing Organization', 'প্রদানকারী প্রতিষ্ঠান'),
                    hintText: pickText('e.g. Bangladesh Technical Education Board', 'যেমন: বাংলাদেশ কারিগরি শিক্ষা বোর্ড'),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isUploading
                      ? null
                      : () async {
                          final file = await MediaPickerService.pickImage();
                          if (file != null) {
                            setSheetState(() => pickedFile = file);
                          }
                        },
                  icon: Icon(
                    pickedFile != null
                        ? Icons.check_circle_rounded
                        : Icons.upload_file_rounded,
                  ),
                  label: Text(
                    pickedFile != null
                        ? pickText('Document Photo Attached', 'সার্টিফিকেটের ছবি যুক্ত হয়েছে')
                        : pickText('Select Certificate Photo', 'সার্টিফিকেটের ছবি বেছে নিন'),
                  ),
                ),
                const SizedBox(height: 18),
                AppButton(
                  text: isUploading
                      ? pickText('Uploading...', 'আপলোড হচ্ছে...')
                      : pickText('Submit Certificate for Verification', 'যাচাইয়ের জন্য সার্টিফিকেট জমা দিন'),
                  isLoading: isUploading,
                  onPressed: isUploading
                      ? null
                      : () async {
                          if (certTitleController.text.trim().isEmpty ||
                              issuerController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  pickText('Enter certificate title and issuing organization.', 'সার্টিফিকেটের নাম ও প্রদানকারী প্রতিষ্ঠান লিখুন।'),
                                ),
                              ),
                            );
                            return;
                          }
                          if (pickedFile == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  pickText('Please attach a clear photo of your certificate.', 'সার্টিফিকেটের পরিষ্কার ছবি যোগ করুন।'),
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          setSheetState(() => isUploading = true);
                          try {
                            await _dataSource.uploadAndAddCertificate(
                              userId: user.uid,
                              title: certTitleController.text.trim(),
                              issuingOrganization: issuerController.text.trim(),
                              documentFile: pickedFile,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _fetchWorkerProfile();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    pickText('Certificate uploaded securely and queued for verification.', 'সার্টিফিকেট আপলোড হয়েছে এবং যাচাইয়ের অপেক্ষায় আছে।'),
                                  ),
                                  backgroundColor: AppColors.statusActive,
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() => isUploading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(pickText('Upload failed. ${userErrorText(e)}', 'আপলোড করা যায়নি। ${userErrorText(e)}')),
                                  backgroundColor: AppColors.error,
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
      certTitleController.dispose();
      issuerController.dispose();
    });
  }

  Future<void> _handleSaveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = _authController.user;
      final rate = double.tryParse(_rateController.text.trim()) ?? 0.0;
      final expYears =
          int.tryParse(_experienceController.text.trim()) ?? 1;

      await _dataSource.saveWorkerProfile(
        userId: user?.uid,
        title: _titleController.text.trim(),
        expectedRate: rate,
        experienceYears: expYears,
        workingArea: _workingArea,
        bio: _bioController.text.trim(),
        isAvailable: _isAvailable,
        categoryId: _selectedCategoryId,
        branchId: _selectedBranchId,
        selectedSkillIds: _selectedSkillIds,
        nidUploaded: _nidUploaded,
        certUploaded: _certUploaded,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pickText('Worker profile updated successfully!', 'কর্মী প্রোফাইল আপডেট হয়েছে!')),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(pickText('Error saving profile. ${userErrorText(e)}', 'প্রোফাইল সংরক্ষণ করা যায়নি। ${userErrorText(e)}')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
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
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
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
                          label: context.pick('Trade Specialization / Title', 'কাজের ধরন / পদবি'),
                          hint: context.pick('e.g. Master Electrician, Senior Plumber', 'যেমন: মাস্টার ইলেকট্রিশিয়ান, সিনিয়র প্লাম্বার'),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                              ? context.pick('Please enter your title', 'আপনার পদবি লিখুন')
                              : null,
                        ),
                        const SizedBox(height: 16),

                        if (_categories.isNotEmpty) ...[
                          Text(
                            context.pick('Primary Trade Category', 'কাজের প্রধান বিভাগ'),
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
                            hint: Text(context.pick('Select primary category', 'প্রধান বিভাগ বেছে নিন')),
                            items: _categories.map((cat) {
                              return DropdownMenuItem<String>(
                                value: cat['category_id']?.toString(),
                                child: Text(
                                  cat['name']?.toString() ?? context.pick('Category', 'সার্ভিসের ধরন'),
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
                          label: context.pick('Years of Experience', 'অভিজ্ঞতা (বছর)'),
                          hint: 'e.g. 5',
                          keyboardType: TextInputType.number,
                          validator: (val) {
                            final years = int.tryParse((val ?? '').trim());
                            if (years == null || years < 0 || years > 60) {
                              return context.pick('Enter valid years (0-60)', '০ থেকে ৬০-এর মধ্যে সঠিক বছর লিখুন');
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
                          label: context.pick('Professional Summary & Experience', 'নিজের কাজ ও অভিজ্ঞতার সারাংশ'),
                          hint:
                              context.pick('Describe your certifications, experience, and past commercial/home repairs...', 'আপনার সার্টিফিকেট, অভিজ্ঞতা ও আগের কাজের কথা লিখুন...'),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 24),

                        WorkerDocumentUploadSection(
                          nidUploaded: _nidUploaded,
                          nidStatusLabel: _nidStatus == 'verified'
                              ? context.pick('Verified', 'যাচাইকৃত')
                              : (_nidStatus == 'pending'
                                    ? context.pick('Under Review', 'যাচাই চলছে')
                                    : context.pick('Tap to Verify', 'যাচাই করতে চাপুন')),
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
                                              context.pick('Certificate', 'সার্টিফিকেট'),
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
                                    isVerifiedCert ? context.pick('Verified', 'যাচাইকৃত') : context.pick('Pending', 'অপেক্ষমাণ'),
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
                              : context.pick('Save Profile Changes', 'প্রোফাইল সংরক্ষণ করুন'),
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
