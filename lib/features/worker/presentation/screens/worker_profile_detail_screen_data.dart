part of 'worker_profile_detail_screen.dart';

/// Loads the public details and the saved mark.
mixin _WorkerProfileDetailScreenStateData
    on _WorkerProfileDetailScreenStateBase {
  Future<void> _loadSaved() async {
    try {
      final saved = await _saved.isSaved(widget.workerProfileId ?? '');
      if (mounted) setState(() => _isSaved = saved);
    } catch (_) {}
  }

  Future<void> _toggleSaved() async {
    final next = !_isSaved;
    setState(() => _isSaved = next);
    try {
      await _saved.setSaved(widget.workerProfileId!, next);
      if (!mounted) return;
      UiFeedbackHelper.showSuccess(
        context,
        next
            ? pickText('Saved.', 'সেভ হয়েছে।')
            : pickText(
                'Removed from saved.',
                'সেভ করা তালিকা থেকে সরানো হয়েছে।',
              ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaved = !next);
      UiFeedbackHelper.showError(context, userErrorText(e));
    }
  }

  Future<void> _loadPublicDetails() async {
    final wpId = widget.workerProfileId;
    if (wpId == null || wpId.isEmpty || wpId.startsWith('wp_')) return;

    setState(() => _loadingDetails = true);
    try {
      final details = await _profileRemote.fetchPublicProfileDetails(wpId);
      if (!mounted || details.isEmpty) return;

      final liveSkills = List<String>.from(details['skills'] as List? ?? []);
      setState(() {
        final fetchedUserId = details['workerUserId']?.toString().trim() ?? '';
        if (fetchedUserId.isNotEmpty) {
          _workerUserId = fetchedUserId;
          if (_watchedUid != fetchedUserId) {
            if (_watchedUid != null) {
              PresenceService.instance.unwatchUserPresence(_watchedUid!);
            }
            _watchedUid = fetchedUserId;
            _presenceStream = PresenceService.instance.watchUserPresence(
              fetchedUserId,
            );
          }
        }
        if (liveSkills.isNotEmpty) {
          _displaySkills = liveSkills;
        }
        _portfolio = List<Map<String, dynamic>>.from(
          details['portfolio'] as List? ?? const [],
        );
        _certificates = List<Map<String, dynamic>>.from(
          details['certificates'] as List? ?? const [],
        );
        _availabilitySlots = List<Map<String, dynamic>>.from(
          details['slots'] as List? ?? const [],
        );
      });
    } finally {
      if (mounted) {
        setState(() => _loadingDetails = false);
      }
    }
  }

  double _parseHourlyRate() {
    final numeric = widget.hourlyRate.replaceAll(RegExp(r'[^0-9.]'), '');
    final parsed = double.tryParse(numeric);
    return (parsed != null && parsed > 0) ? parsed : 0.0;
  }

  String _safeCurrentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }
}
