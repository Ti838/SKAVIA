import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../data/datasources/organization_remote_datasource.dart';

/// Organization Profile & Members modal sheet (SRS FR-B05).
/// Kept strictly separate from Business Client single-entity workflows.
class OrganizationProfileSheet extends StatefulWidget {
  final String? initialCompanyName;
  final OrganizationRemoteDataSource? dataSource;
  final String? userIdOverride;

  const OrganizationProfileSheet({
    super.key,
    this.initialCompanyName,
    this.dataSource,
    this.userIdOverride,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialCompanyName,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          OrganizationProfileSheet(initialCompanyName: initialCompanyName),
    );
  }

  @override
  State<OrganizationProfileSheet> createState() =>
      _OrganizationProfileSheetState();
}

class _OrganizationProfileSheetState extends State<OrganizationProfileSheet> {
  late final OrganizationRemoteDataSource _ds;
  final _nameCtrl = TextEditingController();
  final _legalCtrl = TextEditingController();
  final _licenseCtrl = TextEditingController();
  final _taxBinCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  OrganizationProfileRecord? _org;

  String? get _uid => widget.userIdOverride ?? currentAppUserId();

  @override
  void initState() {
    super.initState();
    _ds = widget.dataSource ?? OrganizationRemoteDataSource();
    _nameCtrl.text = widget.initialCompanyName ?? '';
    _loadOrganization();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _legalCtrl.dispose();
    _licenseCtrl.dispose();
    _taxBinCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOrganization() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final record = await _ds.fetchMyOrganization(uid);
    if (!mounted) return;
    setState(() {
      _org = record;
      if (record != null) {
        _nameCtrl.text = record.name;
        _legalCtrl.text = record.legalName ?? '';
        _licenseCtrl.text = record.tradeLicense ?? '';
        _taxBinCtrl.text = record.taxBin ?? '';
        _addressCtrl.text = record.headquartersAddress ?? '';
      }
      _isLoading = false;
    });
  }

  Future<void> _saveProfile() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty || _nameCtrl.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    final ok = await _ds.saveOrganizationProfile(
      userId: uid,
      existingOrganizationId: _org?.organizationId,
      name: _nameCtrl.text,
      legalName: _legalCtrl.text,
      tradeLicense: _licenseCtrl.text,
      taxBin: _taxBinCtrl.text,
      headquartersAddress: _addressCtrl.text,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (ok) {
      await _loadOrganization();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.pick(
              'Organization profile saved.',
              'প্রতিষ্ঠানের তথ্য সংরক্ষণ করা হয়েছে।',
            ),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.pick(
              'Could not save organization profile. Please check your connection.',
              'প্রতিষ্ঠানের তথ্য সংরক্ষণ করা যায়নি।',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.skavia;
    final uid = _uid;
    final isOwner = _org == null || _org!.ownerUserId == uid;
    final verif = _org?.verificationStatus ?? 'Pending';
    final verifTone = verif == 'Verified'
        ? SkaviaBadgeTone.verified
        : (verif == 'Rejected' || verif == 'Suspended'
              ? SkaviaBadgeTone.error
              : SkaviaBadgeTone.warning);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.pick('Organization Profile', 'প্রতিষ্ঠানের প্রোফাইল'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                SkaviaBadge(label: verif, tone: verifTone),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              context.pick(
                'Manage institutional profile details and review active members.',
                'প্রতিষ্ঠানের নিবন্ধিত তথ্য ও সক্রিয় সদস্যদের তালিকা দেখুন।',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              AppTextField(
                controller: _nameCtrl,
                enabled: isOwner,
                label: context.pick('Organization Name', 'প্রতিষ্ঠানের নাম'),
                prefixIcon: const Icon(Icons.apartment_rounded),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _legalCtrl,
                enabled: isOwner,
                label: context.pick('Legal Name (Optional)', 'আইনি নাম (ঐচ্ছিক)'),
                prefixIcon: const Icon(Icons.gavel_rounded),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _licenseCtrl,
                enabled: isOwner,
                label: context.pick('Trade License / Reg. No.', 'ট্রেড লাইসেন্স / নিবন্ধন'),
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _taxBinCtrl,
                enabled: isOwner,
                label: context.pick('Tax BIN (Optional)', 'ট্যাক্স BIN (ঐচ্ছিক)'),
                prefixIcon: const Icon(Icons.receipt_long_outlined),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _addressCtrl,
                enabled: isOwner,
                label: context.pick('Headquarters Address', 'প্রধান কার্যালয়ের ঠিকানা'),
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
              if (isOwner) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    text: _isSaving
                        ? context.pick('Saving...', 'সংরক্ষণ হচ্ছে...')
                        : context.pick('Save Organization', 'প্রতিষ্ঠান সংরক্ষণ করুন'),
                    onPressed: _isSaving ? null : _saveProfile,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                context.pick('Organization Members', 'প্রতিষ্ঠানের সদস্যবৃন্দ'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (_org == null || _org!.members.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens.cardBg,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Text(
                    context.pick(
                      'Save the organization profile to register your Owner seat.',
                      'আপনার ওনার (Owner) সিট নিবন্ধন করতে প্রতিষ্ঠানের তথ্য সংরক্ষণ করুন।',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.secondaryText,
                    ),
                  ),
                )
              else
                ..._org!.members.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.cardBg,
                        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline_rounded, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.fullName,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (m.email != null && m.email!.isNotEmpty)
                                  Text(
                                    m.email!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: tokens.secondaryText,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SkaviaBadge(
                            label: '${m.orgRole} · ${m.status}',
                            tone: m.orgRole == 'Owner'
                                ? SkaviaBadgeTone.primary
                                : SkaviaBadgeTone.neutral,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
