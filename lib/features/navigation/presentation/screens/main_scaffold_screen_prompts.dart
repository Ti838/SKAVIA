part of 'main_scaffold_screen.dart';

/// App update and notification permission questions.
mixin _MainScaffoldScreenStatePrompts on _MainScaffoldScreenStateBase {
  void _scheduleNotificationPermissionCheck() {
    _permissionTimer?.cancel();
    _permissionTimer = Timer(const Duration(milliseconds: 1600), () async {
      if (!mounted) return;
      try {
        final status = await NotificationService.instance
            .checkPermissionStatus();
        if (!status.isGranted && mounted) {
          await NotificationPermissionSheet.show(context);
        }
      } catch (_) {}
    });
  }

  void _onUpdateStateChanged() {
    _evaluateAndPresentAppUpdate();
  }

  void _evaluateAndPresentAppUpdate() {
    if (!mounted || _updatePromptScheduled) return;
    final provider = AppUpdateProvider.instance;
    final eval = provider.evaluation;
    if (eval == null) return;

    if (eval.requiresImmediateBlockingUpdate && !_mandatoryScreenPushed) {
      _mandatoryScreenPushed = true;
      _updatePromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updatePromptScheduled = false;
        if (!mounted) return;
        Navigator.of(context)
            .pushNamed(AppRoutes.appUpdate, arguments: {'blocking': true});
      });
      return;
    }

    if (provider.shouldShowAutomaticDialog && !_mandatoryScreenPushed) {
      _updatePromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        _updatePromptScheduled = false;
        if (!mounted) return;
        await AppUpdateDialog.show(
          context,
          evaluation: eval,
          provider: provider,
        );
      });
    }
  }
}
