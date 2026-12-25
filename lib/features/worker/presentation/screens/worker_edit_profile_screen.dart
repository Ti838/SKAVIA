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
        const SnackBar(
          content: Text('Please sign in to upload trade certificates.'),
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
                  'Upload Private Trade Certificate',
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Stored privately in SKAVIA encrypted certificates vault for Admin verification.',
                  style: TextStyle(fontSize: 12, color: tokens.secondaryText),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: certTitleController,
                  decoration: const InputDecoration(
                    labelText: 'Certificate / License Title',
                    hintText: 'e.g. BTEB Electrical Installation Level-2',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: issuerController,
                  decoration: const InputDecoration(
                    labelText: 'Issuing Organization',
                    hintText: 'e.g. Bangladesh Technical Education Board',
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
                        ? 'Document Photo Attached'
                        : 'Select Certificate Photo',
                  ),
                ),
                const SizedBox(height: 18),
                AppButton(
                  text: isUploading
                      ? 'Uploading...'
                      : 'Submit Certificate for Verification',
                  isLoading: isUploading,
                  onPressed: isUploading
                      ? null
                      : () async {
                          if (certTitleController.text.trim().isEmpty ||
                              issuerController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter certificate title and issuing organization.',
                                ),
                              ),
                            );
                            return;
                          }
                          if (pickedFile == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Please attach a clear photo of your certificate.',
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
                                const SnackBar(
                                  content: Text(
                                    'Certificate uploaded securely and queued for verification.',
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
                                  content: Text('Upload failed. ${userErrorText(e)}'),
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
        const SnackBar(
          content: Text('Worker profile updated successfully!'),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile. ${userErrorText(e)}'),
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
                      'Worker Profile',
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
                          label: 'Trade Specialization / Title',
                          hint: 'e.g. Master Electrician, Senior Plumber',
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                              ? 'Please enter your title'
                              : null,
                        ),
                        const SizedBox(height: 16),

                        if (_categories.isNotEmpty) ...[
                          Text(
                            'Primary Trade Category',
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
                            hint: const Text('Select primary category'),
                            items: _categories.map((cat) {
                              return DropdownMenuItem<String>(
                                value: cat['category_id']?.toString(),
                                child: Text(
                                  cat['name']?.toString() ?? 'Category',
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
                          label: 'Years of Experience',
                          hint: 'e.g. 5',
                          keyboardType: TextInputType.number,
                          validator: (val) {
                            final years = int.tryParse((val ?? '').trim());
                            if (years == null || years < 0 || years > 60) {
                              return 'Enter valid years (0-60)';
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
                          label: 'Professional Summary & Experience',
                          hint:
                              'Describe your certifications, experience, and past commercial/home repairs...',
                          maxLines: 3,
                        ),
                        const SizedBox(height: 24),

                        WorkerDocumentUploadSection(
                          nidUploaded: _nidUploaded,
                          nidStatusLabel: _nidStatus == 'verified'
                              ? 'Verified'
                              : (_nidStatus == 'pending'
                                    ? 'Under Review'
                                    : 'Tap to Verify'),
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
                                              'Certificate',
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
                                    isVerifiedCert ? 'Verified' : 'Pending',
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
                              ? 'Saving...'
                              : 'Save Profile Changes',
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
