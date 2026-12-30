import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../widgets/role_option_card.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen allowing new and existing users to select their intent and active role.
/// Zero initial pre-selection enforces deliberate user choice and persists both
/// active workspace mode (`customer` | `business` | `worker`) and SRS
/// `customer_profiles.customer_type` (`Individual` | `Business Client` | `Organization`).
/// The name to send with role onboarding; null leaves the stored one alone.
String? onboardingFullName({String? storedName, String? providerName}) {
  final stored = storedName?.trim() ?? '';
  if (stored.isNotEmpty && stored != 'SKAVIA User') return null;
  final provider = providerName?.trim() ?? '';
  return provider.isEmpty ? null : provider;
}

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String? _selectedRole;
  String _corporateSubtype = 'Business Client';
  bool _isSaving = false;

  final List<Map<String, dynamic>> _roles = [
    {
      'id': 'customer',
      'titleEn': 'I Need Home Services & Technicians',
      'titleBn': 'ব্যক্তিগত গ্রাহক (সার্ভিস বুকিং)',
      'subtitleEn': 'Book an electrician, plumber, AC technician and more. Pay after you check the work.',
      'subtitleBn': 'বাসা-বাড়ির ইলেকট্রিশিয়ান, এসি, প্লাম্বার বুকিং এবং কাজ শেষের কোড দিয়ে নিরাপদ পেমেন্ট।',
      'icon': Icons.person_search_rounded,
      'color': AppColors.primaryRoyal,
      'badgeEn': 'Individual Customer',
      'badgeBn': 'ব্যক্তিগত গ্রাহক',
    },
    {
      'id': 'business',
      'titleEn': 'I Represent a Business / Organization',
      'titleBn': 'ব্যবসা বা প্রতিষ্ঠান (টার্নকি প্রজেক্ট)',
      'subtitleEn':
          'Plan maintenance, fit-outs and larger projects with a team.',
      'subtitleBn': 'টিম নিয়ে রক্ষণাবেক্ষণ, অফিস সাজানো ও বড় প্রজেক্টের পরিকল্পনা করুন।',
      'icon': Icons.business_center_rounded,
      'color': AppColors.successGreen,
      'badgeEn': 'Business / Organization',
      'badgeBn': 'ব্যবসা / প্রতিষ্ঠান',
    },
    {
      'id': 'worker',
      'titleEn': 'I am a Skilled Specialist / Technician',
      'titleBn': 'দক্ষ কারিগর / টেকনিশিয়ান (কাজ ও আয়)',
      'subtitleEn':
          'Get jobs near you, build your rating and withdraw what you earn.',
      'subtitleBn': 'আশেপাশের কাজের রিকোয়েস্ট গ্রহণ, কাজ শেষের কোডে পেমেন্ট এবং বিকাশ/ব্যাংকে টাকা উত্তোলন।',
      'icon': Icons.handyman_rounded,
      'color': AppColors.accentCoral,
      'badgeEn': 'Specialist & Worker',
      'badgeBn': 'কারিগর',
    },
  ];

  String? _resolveCurrentUserId() {
    try {
      final fbUid = FirebaseAuth.instance.currentUser?.uid;
      if (fbUid != null && fbUid.isNotEmpty) return fbUid;
    } catch (_) {}
    return null;
  }

  Future<void> _confirmSelection() async {
    final selectedRole = _selectedRole;
    if (selectedRole == null || _isSaving) return;

    setState(() => _isSaving = true);

    final userId = _resolveCurrentUserId();
    final dbActiveMode = selectedRole == 'worker'
        ? 'worker'
        : (selectedRole == 'business'
              ? (_corporateSubtype == 'Organization'
                    ? 'organization'
                    : 'business')
              : 'customer');

    try {
      final client = tryGetSupabaseClient();
      if (client == null || userId == null) {
        throw StateError(
          'Authentication session expired. Please sign in again.',
        );
      }

      final fbUser = FirebaseAuth.instance.currentUser;

      // Ensure Firebase custom claim `role: "authenticated"` is present before RPC.
      await AuthRemoteDataSource().ensureSessionClaimsReady();

      // A name already on the account is kept; the sign-in provider's name is
      // only used to fill an empty one.
      final stored = await client
          .from('users')
          .select('full_name')
          .eq('user_id', userId)
          .maybeSingle();

      final rpcParams = {
        'p_role_mode': dbActiveMode,
        'p_full_name': onboardingFullName(
          storedName: stored?['full_name']?.toString(),
          providerName: fbUser?.displayName,
        ),
        'p_phone': fbUser?.phoneNumber,
      };
      dynamic rpcRes;
      try {
        rpcRes = await client.rpc(
          'complete_user_onboarding_for_app',
          params: rpcParams,
        );
      } catch (firstErr) {
        debugPrint(
          '[RoleSelection] First RPC attempt failed, refreshing token: $firstErr',
        );
        await fbUser?.getIdToken(true);
        await AuthRemoteDataSource().ensureSessionClaimsReady();
        rpcRes = await client.rpc(
          'complete_user_onboarding_for_app',
          params: rpcParams,
        );
      }
      if (rpcRes is! Map || rpcRes['success'] != true) {
        final serverErr =
            (rpcRes is Map ? rpcRes['error']?.toString() : null) ?? '';
        throw StateError(
          serverErr.isNotEmpty
              ? serverErr
              : 'The server did not complete role onboarding.',
        );
      }

      // Persist local cache strictly after database persistence succeeds
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.userModeStorageKey, dbActiveMode);
      await LocalCacheService.instance.putPersisted(
        AppConstants.userModeStorageKey,
        dbActiveMode,
      );
      await prefs.setString(
        '${AppConstants.userModeStorageKey}_$userId',
        dbActiveMode,
      );
      await LocalCacheService.instance.putPersisted(
        '${AppConstants.userModeStorageKey}_$userId',
        dbActiveMode,
      );

      await ProfileController.shared.loadProfile(userId);
    } catch (e) {
      debugPrint('[RoleSelection] save error: $e');
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Could not save role profile. ${userErrorText(e)}',
                'অ্যাকাউন্টের ধরন সংরক্ষণ করা যায়নি। ${userErrorText(e)}',
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    if (!mounted) return;

    final targetMode = dbActiveMode;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.appShell,
      (route) => false,
      arguments: {'initialMode': targetMode},
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isBn = AppLanguageService.isBengali;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => setState(() {
              AppLanguageService.toggleLanguage();
            }),
            icon: const Icon(Icons.language_rounded, size: 18),
            label: Text(
              isBn ? 'EN' : 'বাং',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn
                          ? 'আপনার মোড নির্বাচন করুন'
                          : 'Choose How You Use SKAVIA',
                      style: TextStyle(
                        fontFamily: AppTypography.headingFont,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isBn
                          ? 'একই অ্যাকাউন্টে আপনি যেকোনো সময় প্রোফাইল থেকে মোড বদলাতে পারবেন।'
                          : 'One account covers all three. You can switch any time from your profile.',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ..._roles.map((role) {
                      final roleId = role['id'] as String;
                      final isSelected = _selectedRole == roleId;
                      return RoleOptionCard(
                        role: role,
                        isSelected: isSelected,
                        corporateSubtype: _corporateSubtype,
                        onTap: () => setState(() => _selectedRole = roleId),
                        onSubtypeChanged: (sub) =>
                            setState(() => _corporateSubtype = sub),
                      );
                    }),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: isDark
                    ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.6)
                    : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              child: AppButton(
                text: isBn ? 'চালিয়ে যান' : 'Continue',
                onPressed: _selectedRole != null && !_isSaving
                    ? _confirmSelection
                    : null,
                isLoading: _isSaving,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
