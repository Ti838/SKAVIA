part of 'skavia_ai_screen.dart';

/// What the assistant understood of the job.
mixin _SkaviaAiScreenStateAnalysis on _SkaviaAiScreenStateBase {
  Map<String, dynamic>? get _effectiveAnalysisData =>
      _liveAnalysisData ?? widget.analysisData;

  List<String> get _resolvedRequiredSkills {
    final fromAnalysis = _effectiveAnalysisData?['skills'];
    if (fromAnalysis is List && fromAnalysis.isNotEmpty) {
      return fromAnalysis.map((e) => e.toString()).toList();
    }
    return const [];
  }

  List<Map<String, String>> get _resolvedRecommendedTeam {
    final fromTeam = _effectiveAnalysisData?['recommended_team'];
    if (fromTeam is List && fromTeam.isNotEmpty) {
      final result = <Map<String, String>>[];
      for (var i = 0; i < fromTeam.length; i++) {
        final item = fromTeam[i];
        if (item is Map) {
          result.add({
            'role': item['role']?.toString() ?? 'Verified Specialist',
            'index': item['index']?.toString() ?? '${i + 1}',
          });
        } else {
          result.add({'role': item.toString(), 'index': '${i + 1}'});
        }
      }
      if (result.isNotEmpty) return result;
    }

    final skills = _effectiveAnalysisData?['skills'];
    if (skills is List && skills.isNotEmpty) {
      final result = <Map<String, String>>[];
      for (var i = 0; i < skills.length && i < 4; i++) {
        result.add({'role': '${skills[i]} Specialist', 'index': '${i + 1}'});
      }
      if (result.length < 3) {
        result.add({
          'role': 'Site Lead & QA Verifier',
          'index': '${result.length + 1}',
        });
      }
      return result;
    }

    return const [];
  }

  String get _resolvedSummary {
    final summary = _effectiveAnalysisData?['technical_summary']
        ?.toString()
        .trim();
    if (summary != null && summary.isNotEmpty) return summary;
    final prompt = widget.initialPrompt?.trim();
    if (prompt != null && prompt.isNotEmpty) return prompt;
    return '';
  }

  String get _resolvedProjectTitle {
    final title = _effectiveAnalysisData?['suggested_title']?.toString().trim();
    if (title != null && title.isNotEmpty) return title;
    final categoryName = _effectiveAnalysisData?['category_name']
        ?.toString()
        .trim();
    if (categoryName != null && categoryName.isNotEmpty) {
      return '$categoryName Project';
    }
    return '';
  }

  String? _latestUserPrompt() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i]['role'] == 'user') {
        final txt = _messages[i]['content']?.trim() ?? '';
        if (txt.isNotEmpty) return txt;
      }
    }
    final initial = widget.initialPrompt?.trim() ?? '';
    return initial.isNotEmpty ? initial : null;
  }

  Future<void> _switchToMatchMode() async {
    final prompt = _latestUserPrompt();
    if (prompt == null) {
      setState(() => _currentMode = AiScreenMode.analyzing);
      return;
    }
    if (_liveAnalysisData != null && _lastDiagnosedPrompt == prompt) {
      setState(() => _currentMode = AiScreenMode.results);
      return;
    }
    if (_isDiagnosingLive) return;

    setState(() {
      _currentMode = AiScreenMode.analyzing;
      _isDiagnosingLive = true;
    });

    try {
      final ai = SkaviaAiService();
      final diag = await ai.diagnoseRequirement(
        prompt,
        allowOfflineFallback: false,
      );
      if (!mounted) return;
      if (diag != null) {
        setState(() {
          _liveAnalysisData = diag;
          _lastDiagnosedPrompt = prompt;
          _liveProvider = diag['provider']?.toString() ?? ai.lastProvider;
          _isDiagnosingLive = false;
          _currentMode = AiScreenMode.results;
        });
      } else {
        setState(() {
          _isDiagnosingLive = false;
          _currentMode = AiScreenMode.chat;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDiagnosingLive = false;
        _currentMode = AiScreenMode.chat;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Live AI Match Error. ${userErrorText(e)}',
              'এআই মিল খুঁজতে সমস্যা হয়েছে। ${userErrorText(e)}',
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }
}
