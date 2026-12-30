import 'package:flutter/material.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/utils/validators.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../../navigation/presentation/widgets/legal_policies_sheet.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_header_widget.dart';
import '../widgets/email_login_form.dart';
import '../widgets/email_otp_login_form.dart';
import '../widgets/forgot_password_modal_sheet.dart';
import '../widgets/login_method_toggle.dart';
import '../widgets/phone_login_form.dart';
import '../widgets/social_auth_buttons_row.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Enterprise Sign In Screen for SKAVIA supporting Email/Password, Phone OTP,
/// Google Sign-In, and persisted Remember Me preferences.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _rememberedEmailKey = 'remembered_email';
  static const String _rememberMeEnabledKey = 'remember_me_enabled';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpEmailController = TextEditingController();

  final AuthController _authController = AuthController();
  final SecureStorageService _secureStorage = SecureStorageService();
  int _selectedMethodIndex = 0; // 0 = Email, 1 = Phone OTP
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    _restoreRememberedCredentials();
  }

  Future<void> _restoreRememberedCredentials() async {
    final rememberFlag = await _secureStorage.read(key: _rememberMeEnabledKey);
    final savedEmail = await _secureStorage.read(key: _rememberedEmailKey);
    if (!mounted) return;
    setState(() {
      if (rememberFlag != null) {
        _rememberMe = rememberFlag != 'false';
      }
      if (_rememberMe && savedEmail != null && savedEmail.isNotEmpty) {
        _emailController.text = savedEmail;
      }
    });
  }

  Future<void> _persistRememberMe(String email) async {
    await _secureStorage.write(
      key: _rememberMeEnabledKey,
      value: _rememberMe ? 'true' : 'false',
    );
    if (_rememberMe && email.isNotEmpty) {
      await _secureStorage.write(key: _rememberedEmailKey, value: email);
    } else {
      await _secureStorage.delete(key: _rememberedEmailKey);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpEmailController.dispose();
    _authController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final trimmedEmail = _emailController.text.trim();
    final success = await _authController.loginWithEmail(
      email: trimmedEmail,
      password: _passwordController.text,
    );
    if (!mounted) return;
    if (success) {
      await _persistRememberMe(trimmedEmail);
      await _navigateToAppropriateScreen();
    } else if (_authController.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_authController.errorMessage!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handlePhoneOtpSend() async {
    if (!_formKey.currentState!.validate()) return;
    final rawPhone = _phoneController.text.trim();
    final phoneError = Validators.bdPhone(rawPhone);
    if (phoneError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(phoneError), backgroundColor: AppColors.error),
      );
      return;
    }

    final formattedPhone = Validators.normalizeBdPhone(rawPhone);
    final otpEmail = _otpEmailController.text.trim();
    final success = await _authController.sendPhoneOtp(
      formattedPhone,
      email: otpEmail.isNotEmpty ? otpEmail : null,
    );
    if (!mounted) return;
    if (success) {
      if (_authController.user != null) {
        // Automatically verified via Google Play services!
        await _navigateToAppropriateScreen();
        return;
      }
      Navigator.of(context).pushNamed(
        AppRoutes.otpVerification,
        arguments: {
          'phoneNumber': formattedPhone,
          'email': AuthRemoteDataSource.latestTargetEmail,
          'deliveryChannel': AuthRemoteDataSource.latestDeliveryChannel,
          'verificationId': _authController.verificationId,
          'isLogin': true,
        },
      );
    } else if (_authController.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_authController.errorMessage!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handleEmailOtpSend() async {
    if (!_formKey.currentState!.validate()) return;
    final trimmedEmail = _emailController.text.trim();
    final emailError = Validators.email(trimmedEmail);
    if (emailError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(emailError), backgroundColor: AppColors.error),
      );
      return;
    }

    final success = await _authController.sendEmailOtp(trimmedEmail);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pushNamed(
        AppRoutes.otpVerification,
        arguments: {
          'email': trimmedEmail,
          'deliveryChannel': 'email',
          'verificationId': _authController.verificationId,
          'isLogin': true,
        },
      );
    } else if (_authController.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_authController.errorMessage!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final success = await _authController.signInWithGoogle();
    if (!mounted) return;
    if (success) {
      await _navigateToAppropriateScreen();
    } else if (_authController.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_authController.errorMessage!),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _navigateToAppropriateScreen() async {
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
      final accountStatus = profile?['status']?.toString().toLowerCase() ?? '';
      if (accountStatus == 'suspended' ||
          accountStatus == 'banned' ||
          accountStatus == 'deactivated') {
        await _authController.logout();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                pickText(
                  'Your account is suspended. Please use the contact form at ${AppConstants.supportContactUrl}.',
                  'আপনার অ্যাকাউন্ট স্থগিত আছে। ${AppConstants.supportContactUrl} ঠিকানার ফর্মে যোগাযোগ করুন।',
                ),
              ),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }
      final activeMode =
          profile?['active_mode']?.toString() ??
          LocalCacheService.instance
              .get('${AppConstants.userModeStorageKey}_${user.uid}')
              ?.toString();

      if (mounted) {
        if (activeMode == null || activeMode.isEmpty) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.roleSelection);
        } else {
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
        }
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.roleSelection);
    }
  }

  void _showForgotPasswordModal() {
    ForgotPasswordModalSheet.show(
      context,
      initialEmail: _emailController.text.trim(),
      authController: _authController,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final skavia = context.skavia;
    final l10n = context.l10n;

    final isSmallScreen = MediaQuery.of(context).size.height < 700;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: AuthSplitLayout(
        child: SafeArea(
          child: Align(
            alignment: AuthSplitLayout.isWide(context)
                ? Alignment.center
                : Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  24,
                  isSmallScreen ? 16 : 28,
                  24,
                  MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Header Logo & Greeting
                      AuthHeaderWidget(
                        title: l10n.authWelcomeBack,
                        subtitle: l10n.authSignInSubtitle,
                      ),
                      const SizedBox(height: 24),

                      // Login Mode Toggle (Email / Phone)
                      LoginMethodToggle(
                        selectedIndex: _selectedMethodIndex,
                        onMethodSelected: (idx) => setState(() {
                          _selectedMethodIndex = idx;
                          _authController.clearError();
                        }),
                      ),
                      const SizedBox(height: 18),

                      // Error Banner if exists
                      ListenableBuilder(
                        listenable: _authController,
                        builder: (context, _) {
                          if (_authController.errorMessage != null) {
                            return Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: colorScheme.error.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colorScheme.error.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    color: colorScheme.error,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _authController.errorMessage!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),

                      // Smooth animated form height container (prevents jarring jumps)
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeInOutCubic,
                        alignment: Alignment.topCenter,
                        child: _selectedMethodIndex == 0
                            ? EmailLoginForm(
                                emailController: _emailController,
                                passwordController: _passwordController,
                                rememberMe: _rememberMe,
                                onRememberMeChanged: (v) async {
                                  setState(() => _rememberMe = v);
                                  await _persistRememberMe(
                                    _emailController.text.trim(),
                                  );
                                },
                                onForgotPassword: _showForgotPasswordModal,
                                authController: _authController,
                                onLogin: _handleLogin,
                              )
                            : _selectedMethodIndex == 1
                            ? EmailOtpLoginForm(
                                emailController: _emailController,
                                authController: _authController,
                                onSendOtp: _handleEmailOtpSend,
                              )
                            : PhoneLoginForm(
                                phoneController: _phoneController,
                                emailController: _otpEmailController,
                                authController: _authController,
                                onSendOtp: _handlePhoneOtpSend,
                              ),
                      ),

                      const SizedBox(height: 24),

                      // Sign In (Google)
                      SocialAuthButtonsRow(onGoogleSignIn: _handleGoogleSignIn),

                      const SizedBox(height: 32),

                      // Don't have an account? Sign Up footer (Wrap prevents 320dp + 2.0x overflow)
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          Text(
                            l10n.authNoAccount,
                            style: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context)
                                  .pushReplacementNamed(AppRoutes.register);
                            },
                            child: Text(
                              l10n.authSignUp,
                              style: TextStyle(
                                fontSize: 13,
                                color: skavia.brandAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.isBengali
                                ? 'চালিয়ে যাওয়ার মাধ্যমে আপনি আমাদের '
                                : 'By continuing, you agree to our ',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => LegalPoliciesSheet.show(context),
                            child: Text(
                              context.isBengali
                                  ? 'শর্তাবলী ও গোপনীয়তা নীতি'
                                  : 'Terms & Privacy Policy',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: skavia.brandAccent,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          if (context.isBengali)
                            Text(
                              ' মেনে নিচ্ছেন।',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
