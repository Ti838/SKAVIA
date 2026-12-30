import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../../data/datasources/organization_remote_datasource.dart';
import 'organization_members_panel.dart';

/// Organization Profile, Members, Invitations & Authorized Reports modal sheet (SRS FR-B05).
/// Kept strictly separate from Business Client single-entity workflows.
class OrganizationProfileSheet extends StatefulWidget {
  final String? initialCompanyName;
  final OrganizationRemoteDataSource? dataSource;
  final String? userIdOverride;

  /// False for people who only come to answer an invitation or see the
  /// organization they belong to: no new-organization form is offered.
  final bool canCreate;

  const OrganizationProfileSheet({
    super.key,
    this.initialCompanyName,
    this.dataSource,
    this.userIdOverride,
    this.canCreate = true,
  });

  static Future<void> show(BuildContext context, {String? initialCompanyName}) {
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
  int _selectedTab = 0; // 0: Profile, 1: Members & Invites, 2: Finance/Reports
  OrganizationProfileRecord? _org;
  List<OrganizationInvitationRecord> _outgoingInvites = const [];
  List<OrganizationInvitationRecord> _incomingInvites = const [];
  OrganizationFinancialSummary _finance = const OrganizationFinancialSummary();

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
    final results = await Future.wait([
      _ds.fetchMyOrganization(uid),
      _ds.fetchMyPendingInvitations(),
    ]);
    final record = results[0] as OrganizationProfileRecord?;
    final incoming = results[1] as List<OrganizationInvitationRecord>;

    List<OrganizationInvitationRecord> outgoing = const [];
    OrganizationFinancialSummary finance = const OrganizationFinancialSummary();
    if (record != null) {
      final callerIsAdminOrOwner =
          record.ownerUserId == uid ||
          record.members.any(
            (m) =>
                m.userId == uid &&
                m.status == 'Active' &&
                (m.orgRole == 'Owner' || m.orgRole == 'Admin'),
          );
      if (callerIsAdminOrOwner) {
        final adminRes = await Future.wait([
          _ds.fetchOrgInvitations(record.organizationId),
          _ds.fetchFinancialSummary(record.organizationId),
        ]);
        outgoing = adminRes[0] as List<OrganizationInvitationRecord>;
        finance = adminRes[1] as OrganizationFinancialSummary;
      }
    }

    if (!mounted) return;
    setState(() {
      // An invited person lands on the invitation, not on an empty form.
      if (_isLoading && record == null && incoming.isNotEmpty) {
        _selectedTab = 1;
      }
      // After leaving, do not offer the old organization's details as a new one.
      if (record == null && _org != null) {
        for (final c in [
          _nameCtrl,
          _legalCtrl,
          _licenseCtrl,
          _taxBinCtrl,
          _addressCtrl,
        ]) {
          c.clear();
        }
        _selectedTab = 0;
      }
      _org = record;
      _incomingInvites = incoming;
      _outgoingInvites = outgoing;
      _finance = finance;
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
    if (uid == null || uid.isEmpty || _nameCtrl.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.pick(
              'Enter a valid organization name (at least 2 characters).',
              'কমপক্ষে ২ অক্ষরের সঠিক প্রতিষ্ঠানের নাম লিখুন।',
            ),
          ),
        ),
      );
      return;
    }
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

  int _completedFieldsCount() {
    int count = 0;
    if (_nameCtrl.text.trim().isNotEmpty) count++;
    if (_legalCtrl.text.trim().isNotEmpty) count++;
    if (_licenseCtrl.text.trim().isNotEmpty) count++;
    if (_taxBinCtrl.text.trim().isNotEmpty) count++;
    if (_addressCtrl.text.trim().isNotEmpty) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.skavia;
    final uid = _uid;
    final isOwner = _org == null || _org!.ownerUserId == uid;
    final isAdminOrOwner =
        isOwner ||
        (_org?.members.any(
              (m) =>
                  m.userId == uid &&
                  m.status == 'Active' &&
                  (m.orgRole == 'Owner' || m.orgRole == 'Admin'),
            ) ??
            false);
    final verif = _org?.verificationStatus ?? 'Pending';
    final verifTone = verif == 'Verified'
        ? SkaviaBadgeTone.verified
        : (verif == 'Rejected' || verif == 'Suspended'
              ? SkaviaBadgeTone.error
              : SkaviaBadgeTone.warning);
    final completeness = _completedFieldsCount();
    final guestOnly = !widget.canCreate && _org == null;

    if (guestOnly) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _incomingInvites.isEmpty
              ? Center(
                  child: Text(
                    context.pick(
                      'You have no organization or pending invitation.',
                      'আপনার কোনো প্রতিষ্ঠান বা অপেক্ষমাণ আমন্ত্রণ নেই।',
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              : OrganizationMembersPanel(
                  org: null,
                  currentUserId: uid,
                  isOwner: false,
                  isAdminOrOwner: false,
                  outgoingInvitations: const [],
                  incomingInvitations: _incomingInvites,
                  dataSource: _ds,
                  onRefresh: _loadOrganization,
                ),
        ),
      );
    }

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
                    context.pick(
                      'Organization Workspace',
                      'প্রতিষ্ঠানের ওয়ার্কস্পেস',
                    ),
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
                'Profile completeness: $completeness/5 fields',
                'প্রোফাইল সম্পূর্ণতা: $completeness/৫টি তথ্য',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.secondaryText,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(context.pick('Profile', 'প্রোফাইল')),
                  selected: _selectedTab == 0,
                  onSelected: (_) => setState(() => _selectedTab = 0),
                ),
                ChoiceChip(
                  label: Text(
                    context.pick(
                      'Members (${_org?.members.length ?? 0})',
                      'সদস্য (${_org?.members.length ?? 0})',
                    ),
                  ),
                  selected: _selectedTab == 1,
                  onSelected: (_) => setState(() => _selectedTab = 1),
                ),
                if (_finance.authorized)
                  ChoiceChip(
                    label: Text(context.pick('Reports', 'রিপোর্ট')),
                    selected: _selectedTab == 2,
                    onSelected: (_) => setState(() => _selectedTab = 2),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_selectedTab == 0) ...[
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
                label: context.pick(
                  'Legal Name (Optional)',
                  'আইনি নাম (ঐচ্ছিক)',
                ),
                prefixIcon: const Icon(Icons.gavel_rounded),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _licenseCtrl,
                enabled: isOwner,
                label: context.pick(
                  'Trade License / Reg. No.',
                  'ট্রেড লাইসেন্স / নিবন্ধন',
                ),
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _taxBinCtrl,
                enabled: isOwner,
                label: context.pick(
                  'Tax BIN (Optional)',
                  'ট্যাক্স BIN (ঐচ্ছিক)',
                ),
                prefixIcon: const Icon(Icons.receipt_long_outlined),
              ),
              const SizedBox(height: 10),
              AppTextField(
                controller: _addressCtrl,
                enabled: isOwner,
                label: context.pick(
                  'Headquarters Address',
                  'প্রধান কার্যালয়ের ঠিকানা',
                ),
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
              if (isOwner) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    text: _isSaving
                        ? context.pick('Saving...', 'সংরক্ষণ হচ্ছে...')
                        : context.pick(
                            'Save Organization',
                            'প্রতিষ্ঠান সংরক্ষণ করুন',
                          ),
                    onPressed: _isSaving ? null : _saveProfile,
                  ),
                ),
              ],
            ] else if (_selectedTab == 1) ...[
              OrganizationMembersPanel(
                org: _org,
                currentUserId: uid,
                isOwner: isOwner,
                isAdminOrOwner: isAdminOrOwner,
                outgoingInvitations: _outgoingInvites,
                incomingInvitations: _incomingInvites,
                dataSource: _ds,
                onRefresh: _loadOrganization,
              ),
            ] else if (_selectedTab == 2 && _finance.authorized) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.cardBg,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  border: Border.all(color: tokens.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.pick(
                        'Organization Financial Summary',
                        'প্রতিষ্ঠানের আর্থিক সারসংক্ষেপ',
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _metricRow(
                      context,
                      context.pick('Projects', 'প্রজেক্ট'),
                      '${_finance.projectCount}',
                    ),
                    _metricRow(
                      context,
                      context.pick('Total Budget', 'মোট বাজেট'),
                      '৳ ${_finance.totalBudget.toStringAsFixed(0)}',
                    ),
                    _metricRow(
                      context,
                      context.pick('Paid / Escrow', 'পরিশোধিত / এসক্রো'),
                      '৳ ${_finance.paidTotal.toStringAsFixed(0)}',
                    ),
                    _metricRow(
                      context,
                      context.pick('Worker Pool (85%)', 'কারিগর পুল (৮৫%)'),
                      '৳ ${_finance.workerPoolTotal.toStringAsFixed(0)}',
                    ),
                    _metricRow(
                      context,
                      context.pick(
                        'SKAVIA Fee (15% · 0% surcharge)',
                        'SKAVIA ফি (১৫% · ০% সারচার্জ)',
                      ),
                      '৳ ${_finance.skaviaFeeTotal.toStringAsFixed(0)}',
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metricRow(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    final tokens = context.skavia;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: tokens.secondaryText,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
