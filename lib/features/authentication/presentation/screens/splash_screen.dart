import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/services/session_lifecycle_service.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/brand_surface.dart';
import '../../../app_update/providers/app_update_provider.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Minimalist, high-performance SKAVIA startup splash screen.
/// Follows modern Material 3 and Big-Tech (Instagram/Facebook) startup architecture:
/// - Near-zero latency cold launch: synchronous local cache verification (<200ms)
/// - Atomic route replacement directly into role-based dashboard without flash
/// - Zero splash on hot app resumption
/// - Smooth brand reveal for unauthenticated users
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    );

    _scaleAnimation = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
    _resolveStartupSession();
  }

  /// Concurrent session restoration and navigation
  Future<void> _resolveStartupSession() async {
    // 1. Non-blocking app update check
    unawaited(
      AppUpdateProvider.instance
          .checkForUpdates(trigger: 'startup')
          .then<void>((_) {}, onError: (_, _) {}),
    );

    final startTime = DateTime.now();

    String? targetRoute;
    Map<String, dynamic>? routeArgs;
    bool isReturningUser = false;

    try {
      // 2. Wait for Firebase's persisted-auth snapshot before treating a cold
      // launch as signed out. `currentUser` can briefly be null while the SDK
      // restores the device session from disk.
      final firebaseAuth = FirebaseAuth.instance;
      await firebaseAuth.authStateChanges().first.timeout(
        const Duration(seconds: 8),
        onTimeout: () => firebaseAuth.currentUser,
      );
      if (firebaseAuth.currentUser == null) {
        try {
          await firebaseAuth
              .authStateChanges()
              .firstWhere((u) => u != null)
              .timeout(const Duration(milliseconds: 1200));
        } catch (_) {}
      }
      if (SessionLifecycleService.instance.state ==
          SessionLifecycleState.sessionRevoked) {
        await firebaseAuth.signOut();
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        }
        return;
      }
      if (firebaseAuth.currentUser == null) {
        try {
          await AuthRemoteDataSource()
              .restoreDesktopSessionIfAvailable()
              .timeout(const Duration(seconds: 6));
        } catch (_) {}
      }
      final firebaseUser = firebaseAuth.currentUser;
      if (firebaseUser != null) {
        final uid = firebaseUser.uid;
        String? activeMode;

        if (uid.isNotEmpty) {
          // Priority 1: User-scoped in-memory cache (0ms latency!)
          activeMode = LocalCacheService.instance
              .get('${AppConstants.userModeStorageKey}_$uid')
              ?.toString();

          // Priority 2: Direct user-scoped SharedPreferences read
          if (activeMode == null || activeMode.isEmpty) {
            try {
              final prefs = await SharedPreferences.getInstance();
              activeMode = prefs.getString(
                '${AppConstants.userModeStorageKey}_$uid',
              );
            } catch (_) {}
          }

          // Priority 3: Fetch from Supabase database with timeout
          if (activeMode == null || activeMode.isEmpty) {
            try {
              final profile = await DashboardRepository()
                  .getUserProfileRecord(uid)
                  .timeout(const Duration(milliseconds: 1800));
              final acctStatus =
                  (profile?['account_status'] ?? profile?['status'])
                      ?.toString()
                      .toLowerCase();
              if (acctStatus == 'suspended' || acctStatus == 'banned') {
                await FirebaseAuth.instance.signOut();
                if (mounted) {
                  Navigator.of(context).pushReplacementNamed(AppRoutes.login);
                }
                return;
              }
              activeMode = profile?['active_mode']?.toString();
            } catch (_) {}
          }
        }

        if (activeMode == null || activeMode.isEmpty) {
          activeMode = LocalCacheService.instance
              .get(AppConstants.userModeStorageKey)
              ?.toString();
          if (activeMode == null || activeMode.isEmpty) {
            try {
              final prefs = await SharedPreferences.getInstance();
              activeMode = prefs.getString(AppConstants.userModeStorageKey);
            } catch (_) {}
          }
        }

        // Route new authenticated users without an explicit activeMode to Role Selection.
        if (activeMode == null || activeMode.isEmpty) {
          isReturningUser = false;
          targetRoute = AppRoutes.roleSelection;
        } else {
          final resolvedMode = activeMode == 'client'
              ? 'customer'
              : (activeMode == 'enterprise' ? 'business' : activeMode);
          if (uid.isNotEmpty) {
            await LocalCacheService.instance.putPersisted(
              '${AppConstants.userModeStorageKey}_$uid',
              resolvedMode,
            );
          }
          await LocalCacheService.instance.putPersisted(
            AppConstants.userModeStorageKey,
            resolvedMode,
          );

          isReturningUser = true;
          targetRoute = AppRoutes.appShell;
          routeArgs = {'initialMode': resolvedMode};
        }
      } else {
        targetRoute = AppRoutes.onboarding;
      }
    } catch (e) {
      debugPrint('[Splash] Could not read the saved role: $e');
      // A failure here must never look like a sign-out.
      final signedIn = currentAppUserId() != null;
      isReturningUser = signedIn;
      targetRoute = signedIn ? AppRoutes.appShell : AppRoutes.onboarding;
    }

    // 3. Instagram/Facebook launch timing:
    // Returning authenticated users get instant entry (min 200ms for smooth native-to-flutter crossfade).
    // First-time / unauthenticated users get a refined brand intro (min 600ms).
    final minDelayMs = isReturningUser ? 200 : 600;
    final elapsed = DateTime.now().difference(startTime).inMilliseconds;
    if (elapsed < minDelayMs) {
      await Future.delayed(Duration(milliseconds: minDelayMs - elapsed));
    }

    if (!mounted) return;

    // 4. Atomic, irreversible route replacement so splash cannot be popped or re-entered
    Navigator.of(context)
        .pushReplacementNamed(targetRoute, arguments: routeArgs);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.primaryRoyal,
      ),
      child: Scaffold(
        backgroundColor: AppColors.primaryRoyal,
        // Same colour and logo position as the system's launch screen, so the
        // change from one to the other cannot be seen.
        body: Stack(
          fit: StackFit.expand,
          children: [
            FadeTransition(
              opacity: _fadeAnimation,
              child: const BrandSurface(
                ribbonWidth: 460,
                ribbonTop: -60,
                ribbonRight: -170,
                child: SizedBox.expand(),
              ),
            ),
            Center(
              child: Container(
                width: 120,
                height: 120,
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Image.asset(
                  AppAssets.emblem,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.engineering_rounded,
                    size: 56,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ),
            ),
            // Below the middle, and never closer than the logo's edge, so the
            // name stays clear of the logo when the phone is turned.
            Positioned(
              left: 0,
              right: 0,
              top:
                  MediaQuery.sizeOf(context).height / 2 +
                  math.max(72, MediaQuery.sizeOf(context).height * 0.17),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppStrings.appName,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.pick(
                            'Skilled help for home and business',
                            'ঘর ও ব্যবসার কাজে দক্ষ মানুষ',
                          ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(color: Colors.white),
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
