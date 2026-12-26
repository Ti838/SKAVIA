import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/app_language_service.dart';
import '../../core/services/app_lock_service.dart';

/// Covers every route with an OS-authenticated lock screen when app lock is on.
class AppLockGate extends StatefulWidget {
  final Widget child;

  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final AppLockService _service = AppLockService.instance;
  bool _ready = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _service.initialize();
    if (!mounted) return;
    setState(() => _ready = true);
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_service.isAuthenticating) {
      if (state == AppLifecycleState.resumed) _backgroundedAt = null;
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _backgroundedAt = DateTime.now();
      if (_service.timeoutMinutes == 0) _service.lock();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      final backgroundedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (!_service.isEnabled || backgroundedAt == null) return;

      final idleDuration = DateTime.now().difference(backgroundedAt);
      if (idleDuration >= Duration(minutes: _service.timeoutMinutes)) {
        _service.lock();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return _AppLockSurface(
        title: 'SKAVIA',
        message: AppLanguageService.isBengali
            ? 'আপনার সুরক্ষিত সেশন প্রস্তুত হচ্ছে…'
            : 'Preparing your secure session…',
        showProgress: true,
      );
    }

    if (!_service.isLocked) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: widget.child),
        Positioned.fill(
          child: _AppLockSurface(
            title: AppLanguageService.isBengali
                ? 'SKAVIA লক করা আছে'
                : 'SKAVIA is locked',
            message: AppLanguageService.isBengali
                ? 'চালিয়ে যেতে বায়োমেট্রিক অথবা ডিভাইসের স্ক্রিন লক দিয়ে যাচাই করুন।'
                : 'Authenticate with your biometrics or device screen lock to continue.',
            actionLabel: AppLanguageService.isBengali
                ? 'SKAVIA আনলক করুন'
                : 'Unlock SKAVIA',
            onAction: _unlock,
          ),
        ),
      ],
    );
  }

  Future<void> _unlock() async {
    final authenticated = await _service.unlock();
    if (!mounted || authenticated) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          AppLanguageService.isBengali
              ? 'যাচাইকরণ বাতিল হয়েছে বা পাওয়া যাচ্ছে না। আবার চেষ্টা করুন।'
              : 'Authentication was cancelled or unavailable. Try again.',
        ),
      ),
    );
  }
}

class _AppLockSurface extends StatelessWidget {
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showProgress;

  const _AppLockSurface({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.showProgress = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colors.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/skavia_logo.png',
                      width: 148,
                      height: 80,
                      fit: BoxFit.contain,
                      semanticLabel: 'SKAVIA',
                    ),
                    const SizedBox(height: 28),
                    Icon(
                      showProgress
                          ? Icons.shield_outlined
                          : Icons.lock_outline_rounded,
                      size: 42,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    if (showProgress) ...[
                      const SizedBox(height: 22),
                      const CircularProgressIndicator(),
                    ],
                    if (actionLabel != null) ...[
                      const SizedBox(height: 26),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: onAction,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: Text(actionLabel!),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
