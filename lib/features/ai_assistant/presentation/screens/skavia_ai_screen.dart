import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/skavia_ai_service.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../data/ai_conversation_store.dart';
import '../widgets/ai_analyzing_view.dart';
import '../widgets/ai_chat_view.dart';
import '../widgets/ai_results_view.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

part 'skavia_ai_screen_analysis.dart';
part 'skavia_ai_screen_history.dart';
part 'skavia_ai_screen_chat.dart';
part 'skavia_ai_screen_sections.dart';

enum AiScreenMode {
  analyzing, // Screen 7: "Analyzing your requirements..."
  results, // Screen 8: "Recommended Team (3-5 members)"
  chat, // Copilot Chat UI (with Groq/Llama-3.3-70B API)
}

/// Unified SKAVIA AI Screen
/// Seamlessly supports:
/// 1. Requirement Diagnostic Mode (Screens 7 & 8)
/// 2. Interactive AI Assistant / Copilot Chat Mode (with Groq 70B & OpenRouter)
class SkaviaAiScreen extends StatefulWidget {
  final AiScreenMode initialMode;
  final String? initialPrompt;
  final Map<String, dynamic>? analysisData;
  final String appContext;
  final String? workflowHint;

  const SkaviaAiScreen({
    super.key,
    this.initialMode = AiScreenMode.chat,
    this.initialPrompt,
    this.analysisData,
    this.appContext = 'customer',
    this.workflowHint,
  });

  @override
  State<SkaviaAiScreen> createState() => _SkaviaAiScreenState();
}

/// What the parts of this screen share.
abstract class _SkaviaAiScreenStateBase extends State<SkaviaAiScreen> {
  late AiScreenMode _currentMode;

  final TextEditingController _textController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  Map<String, dynamic>? _liveAnalysisData;

  String? _lastDiagnosedPrompt;

  String? _liveProvider;

  bool _isDiagnosingLive = false;

  final List<Map<String, String>> _messages = [
    {
      'role': 'assistant',
      'content': pickText(
        'Hello! Tell me what needs doing and where. I can help you describe the job and find the right person or team.',
        'হ্যালো! আমি SKAVIA AI, আপনার প্রজেক্ট সহকারী। কী দক্ষতা, সার্ভিস বা টিম লাগবে বলুন, আমি ঢাকায় যাচাইকৃত পেশাদার খুঁজে দেব।',
      ),
    },
  ];

  bool _isGenerating = false;

  int _generationToken = 0;

  final List<String> _analysisChecklist = [
    pickText('Reviewing requirement scope...', 'কাজের পরিধি দেখা হচ্ছে...'),
    pickText(
      'Identifying required trade skills...',
      'প্রয়োজনীয় দক্ষতা খোঁজা হচ্ছে...',
    ),
    pickText('Checking service categories...', 'সার্ভিসের ধরন মেলানো হচ্ছে...'),
    pickText('Preparing recommendations...', 'পরামর্শ তৈরি হচ্ছে...'),
  ];

  List<AiConversation> _conversations = [];

  String? _activeConversationId;
}

class _SkaviaAiScreenState extends _SkaviaAiScreenStateBase
    with
        _SkaviaAiScreenStateAnalysis,
        _SkaviaAiScreenStateHistory,
        _SkaviaAiScreenStateChat,
        _SkaviaAiScreenStateSections {
  @override
  void initState() {
    super.initState();
    _currentMode = widget.initialMode;
    _liveAnalysisData = widget.analysisData;
    _liveProvider = widget.analysisData?['provider']?.toString();
    _restoreHistory();
    if (widget.initialMode == AiScreenMode.chat &&
        widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sendMessage(widget.initialPrompt!);
      });
    }
  }

  @override
  void didUpdateWidget(covariant SkaviaAiScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMode != widget.initialMode) {
      _currentMode = widget.initialMode;
    }
    if (oldWidget.analysisData != widget.analysisData &&
        widget.analysisData != null) {
      _liveAnalysisData = widget.analysisData;
      _liveProvider = widget.analysisData?['provider']?.toString();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isBn = context.isBengali;
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final compactModeBar = width < 360 || textScale > 1.3;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: colorScheme.onSurface,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF60A5FA)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Image.asset(
                AppAssets.emblem,
                width: 18,
                height: 18,
                fit: BoxFit.contain,
                errorBuilder: (_, error, stack) => const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SKAVIA AI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
                      letterSpacing: 0.3,
                    ),
                  ),
                  Text(
                    _currentMode == AiScreenMode.chat
                        ? (isBn
                              ? 'কপাইলট • ${_liveProvider?.toUpperCase() ?? 'লাইভ এআই'}'
                              : 'Online')
                        : (isBn ? 'ডায়াগনস্টিক মোড' : 'Diagnostic Mode'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF10B981),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.history_rounded, color: colorScheme.onSurface),
            tooltip: context.pick('Conversations', 'কথোপকথন'),
            onPressed: _openConversationsSheet,
          ),
          if (!compactModeBar) _buildModeTogglePill(context),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (compactModeBar) _buildModeTogglePill(context, fullWidth: true),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _buildCurrentView(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
