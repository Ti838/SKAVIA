import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/app_language_service.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../controllers/auth_controller.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../widgets/auth_header_widget.dart';

/// Welcome screen: what SKAVIA does, then create an account or sign in.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final AuthController _authController = AuthController();

  @override
  void dispose() {
    _authController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    final success = await _authController.signInWithGoogle();
    if (!mounted) return;

    if (success) {
      final user = _authController.user;
      if (user != null) {
        await ProfileController.shared.loadProfile(
          user.uid,
          fallbackEmail: user.email,
          fallbackName: user.displayName,
          fallbackPhone: user.phoneNumber,
          fallbackAvatarUrl: user.photoURL,
        );

        final profile = await DashboardRepository().getUserProfileRecord(
          user.uid,
        );
        final activeMode =
            profile?['active_mode']?.toString() ??
            LocalCacheService.instance
                .get('${AppConstants.userModeStorageKey}_${user.uid}')
                ?.toString() ??
            LocalCacheService.instance
                .get(AppConstants.userModeStorageKey)
                ?.toString();

        if (activeMode != null && activeMode.isNotEmpty && mounted) {
          await LocalCacheService.instance.putPersisted(
            '${AppConstants.userModeStorageKey}_${user.uid}',
            activeMode,
          );
          await LocalCacheService.instance.putPersisted(
            AppConstants.userModeStorageKey,
            activeMode,
          );
          if (!mounted) return;
          Navigator.of(context).pushReplacementNamed(
            AppRoutes.appShell,
            arguments: {'initialMode': activeMode},
          );
          return;
        }
      }

      if (mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.roleSelection);
      }
    } else if (_authController.errorMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_authController.errorMessage!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _openLegalPolicies() {
    LegalPoliciesSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final isBn = context.isBengali;

    final backgroundColor = theme.scaffoldBackgroundColor;
    final primaryTextColor = colorScheme.onSurface;
    final secondaryTextColor = colorScheme.onSurfaceVariant;
    final borderColor = colorScheme.outlineVariant;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: AuthSplitLayout(
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isSmallScreen = constraints.maxHeight < 680;
              // On tablets and computers the points and buttons stay together.
              final isRoomy =
                  AuthSplitLayout.isWide(context) ||
                  (constraints.maxWidth >= 600 && constraints.maxHeight >= 700);

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                      maxWidth: 560,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (AuthSplitLayout.isWide(context))
                            const SizedBox.shrink()
                          else
                            BrandSurface(
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(32),
                              ),
                              ribbonWidth: 420,
                              ribbonTop: -30,
                              ribbonRight: -150,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  24,
                                  MediaQuery.paddingOf(context).top + 24,
                                  24,
                                  32,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        const Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: BrandLockup(),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Semantics(
                                          button: true,
                                          label: isBn
                                              ? 'Switch language to English'
                                              : 'ভাষা বাংলায় পরিবর্তন করুন',
                                          child: Material(
                                            color: Colors.white.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              onTap: () => AppLanguageService
                                                  .toggleLanguage(),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.language_rounded,
                                                      size: 14,
                                                      color: Colors.white,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      isBn ? 'EN' : 'বাং',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: isSmallScreen ? 40 : 96),
                                    Text(
                                      isBn ? 'ঘর ও ব্যবসার কাজে দক্ষ মানুষ।' : 'Skilled help for your home and business.',
                                      style: theme.textTheme.displayLarge
                                          ?.copyWith(
                                            fontSize: isSmallScreen ? 30 : 38,
                                            height: 1.12,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const SizedBox(height: 26),
                                  _WelcomePoint(
                                    icon: Icons.edit_note_rounded,
                                    text: isBn
                                        ? 'আপনার কী কাজ দরকার তা জানান'
                                        : 'Tell us what you need done',
                                  ),
                                  _WelcomePoint(
                                    icon: Icons.handshake_outlined,
                                    text: isBn
                                        ? 'কাজ শুরুর আগেই দাম ঠিক করুন'
                                        : 'Agree the price before work starts',
                                  ),
                                  _WelcomePoint(
                                    icon: Icons.task_alt_rounded,
                                    text: isBn
                                        ? 'কাজ দেখে নিয়ে তারপর নিশ্চিত করুন'
                                        : 'Check the work before you confirm it',
                                  ),

                                  if (!isRoomy) const Spacer(),
                                  const SizedBox(height: 24),
                                  AppButton(
                                    text: isBn
                                        ? 'অ্যাকাউন্ট খুলুন'
                                        : 'Create account',
                                    onPressed: () =>
                                        Navigator.of(context)
                                            .pushNamed(AppRoutes.register),
                                  ),
                                  const SizedBox(height: 12),
                                  AppButton(
                                    text: isBn ? 'সাইন ইন' : 'Sign in',
                                    variant: AppButtonVariant.outline,
                                    onPressed: () =>
                                        Navigator.of(context)
                                            .pushNamed(AppRoutes.login),
                                  ),
                                  const SizedBox(height: 14),

                                  // Divider OR
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Divider(color: borderColor),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          context.pick('or', 'অথবা'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: secondaryTextColor,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(color: borderColor),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),

                                  // Alternative: Continue with Google
                                  ListenableBuilder(
                                    listenable: _authController,
                                    builder: (context, _) {
                                      final isLoading =
                                          _authController.isLoading;

                                      return SizedBox(
                                        width: double.infinity,
                                        height: 50,
                                        child: OutlinedButton(
                                          onPressed: isLoading
                                              ? null
                                              : _handleGoogleSignIn,
                                          style: OutlinedButton.styleFrom(
                                            backgroundColor: isDark
                                                ? colorScheme
                                                      .surfaceContainerHighest
                                                : Colors.white,
                                            foregroundColor: primaryTextColor,
                                            side: BorderSide(
                                              color: borderColor,
                                              width: 1.2,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: isLoading
                                              ? const SizedBox(
                                                  height: 20,
                                                  width: 20,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                          Color
                                                        >(
                                                          AppColors.primaryBlue,
                                                        ),
                                                  ),
                                                )
                                              : Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Image.asset(
                                                      AppAssets.googleLogo,
                                                      height: 20,
                                                      width: 20,
                                                      errorBuilder: (_, _, _) =>
                                                          const Icon(
                                                            Icons
                                                                .g_mobiledata_rounded,
                                                            color: Color(
                                                              0xFFEA4335,
                                                            ),
                                                            size: 24,
                                                          ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Flexible(
                                                      child: Text(
                                                        context.pick(
                                                          'Continue with Google',
                                                          'Google দিয়ে চালিয়ে যান',
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          letterSpacing: 0.1,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      );
                                    },
                                  ),

                                  SizedBox(height: isSmallScreen ? 14 : 20),

                                  // 5. Terms of Service & Privacy Policy Footer
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          context.isBengali
                                              ? 'চালিয়ে যাওয়ার মাধ্যমে আপনি আমাদের '
                                              : 'By continuing, you agree to our ',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: secondaryTextColor,
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: _openLegalPolicies,
                                          child: Text(
                                            context.isBengali
                                                ? 'সেবার শর্তাবলী'
                                                : 'Terms of Service',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: colorScheme.primary,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          context.isBengali ? ' এবং ' : ' and ',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: secondaryTextColor,
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: _openLegalPolicies,
                                          child: Text(
                                            context.isBengali
                                                ? 'গোপনীয়তা নীতি'
                                                : 'Privacy Policy',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: colorScheme.primary,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          context.isBengali
                                              ? ' মেনে নিচ্ছেন।'
                                              : '.',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: secondaryTextColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    height:
                                        MediaQuery.paddingOf(context).bottom +
                                        12,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WelcomePoint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _WelcomePoint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(icon, size: 24, color: theme.colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}
