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

class _SkaviaAiScreenState extends State<SkaviaAiScreen> {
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
      'content': pickText('Hello! I am SKAVIA AI, your enterprise project assistant. Tell me what skills, service, or team you need, and I will find verified professionals in Dhaka for you.', 'হ্যালো! আমি SKAVIA AI, আপনার প্রজেক্ট সহকারী। কী দক্ষতা, সার্ভিস বা টিম লাগবে বলুন, আমি ঢাকায় যাচাইকৃত পেশাদার খুঁজে দেব।'),
    },
  ];

  bool _isGenerating = false;
  int _generationToken = 0;

  final List<String> _analysisChecklist = [
    pickText('Reviewing requirement scope...', 'কাজের পরিধি দেখা হচ্ছে...'),
    pickText('Identifying required trade skills...', 'প্রয়োজনীয় দক্ষতা খোঁজা হচ্ছে...'),
    pickText('Checking service categories...', 'সার্ভিসের ধরন মেলানো হচ্ছে...'),
    pickText('Preparing recommendations...', 'পরামর্শ তৈরি হচ্ছে...'),
  ];

  List<AiConversation> _conversations = [];
  String? _activeConversationId;

  List<Map<String, dynamic>> get _quickSuggestions {
    switch (widget.appContext) {
      case 'worker':
        return [
          {'icon': Icons.work_outline_rounded, 'label': pickText('Show open matching job leads', 'আমার সঙ্গে মেলে এমন খোলা কাজ দেখাও')},
          {'icon': Icons.account_balance_wallet_outlined, 'label': pickText('Check my recent earnings & payouts', 'আমার সাম্প্রতিক আয় ও পাওনা দেখাও')},
          {'icon': Icons.request_quote_outlined, 'label': pickText('Help me draft a service proposal', 'একটি কাজের প্রস্তাব লিখতে সাহায্য করো')},
          {'icon': Icons.assignment_outlined, 'label': pickText('Check my active service requests', 'আমার চলমান সার্ভিস অনুরোধ দেখাও')},
        ];
      case 'business':
        return [
          {'icon': Icons.business_center_outlined, 'label': pickText('Summarize my active business projects', 'আমার চলমান প্রজেক্টের সারাংশ দাও')},
          {'icon': Icons.architecture_rounded, 'label': pickText('Plan a multi-branch office setup', 'একাধিক শাখার অফিস সাজানোর পরিকল্পনা করো')},
          {'icon': Icons.insights_rounded, 'label': pickText('Review project budgets & milestones', 'প্রজেক্টের বাজেট ও মাইলস্টোন দেখাও')},
          {'icon': Icons.category_outlined, 'label': pickText('Compare SKAVIA branch services', 'SKAVIA-র শাখাগুলোর সার্ভিস তুলনা করো')},
        ];
      case 'team_leader':
        return [
          {'icon': Icons.groups_rounded, 'label': pickText('Summarize team tasks & deadlines', 'টিমের টাস্ক ও শেষ তারিখের সারাংশ দাও')},
          {'icon': Icons.checklist_rounded, 'label': pickText('Explain high-priority team tasks', 'টিমের জরুরি টাস্কগুলো বুঝিয়ে দাও')},
          {'icon': Icons.engineering_outlined, 'label': pickText('Coordinate specialist task allocation', 'বিশেষজ্ঞদের মধ্যে টাস্ক ভাগ করতে সাহায্য করো')},
          {'icon': Icons.trending_up_rounded, 'label': pickText('Check team progress status', 'টিমের অগ্রগতি দেখাও')},
        ];
      default:
        return [
          {'icon': Icons.ac_unit, 'label': pickText('AC Repair in Gulshan', 'গুলশানে এসি মেরামত (AC Repair)')},
          {'icon': Icons.flash_on, 'label': pickText('Emergency Electrician', 'জরুরি ইলেকট্রিশিয়ান (Electrician)')},
          {'icon': Icons.videocam_rounded, 'label': pickText('CCTV & POS Network Setup', 'সিসিটিভি ও POS নেটওয়ার্ক বসানো (CCTV)')},
          {'icon': Icons.receipt_long_outlined, 'label': pickText('Check my booking status', 'আমার বুকিংয়ের অবস্থা দেখাও')},
        ];
    }
  }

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
    final title = _effectiveAnalysisData?['suggested_title']
        ?.toString()
        .trim();
    if (title != null && title.isNotEmpty) return title;
    final categoryName = _effectiveAnalysisData?['category_name']
        ?.toString()
        .trim();
    if (categoryName != null && categoryName.isNotEmpty) {
      return '$categoryName Project';
    }
    return '';
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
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
          content: Text(pickText('Live AI Match Error. ${userErrorText(e)}', 'এআই মিল খুঁজতে সমস্যা হয়েছে। ${userErrorText(e)}')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _restoreHistory() async {
    try {
      final loaded = await AiConversationStore.loadConversations();
      if (!mounted) return;
      if (loaded.isNotEmpty) {
        _conversations = loaded;
        final active = loaded.firstWhere(
          (c) => !c.isDeleted && c.appContext == widget.appContext,
          orElse: () => loaded.firstWhere((c) => !c.isDeleted, orElse: () => loaded.first),
        );
        if (!active.isDeleted && active.messages.isNotEmpty && _messages.length <= 1 && (widget.initialPrompt == null || widget.initialPrompt!.trim().isEmpty)) {
          setState(() {
            _activeConversationId = active.id;
            _messages
              ..clear()
              ..addAll(active.messages);
          });
          return;
        }
      }
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(AiConversationStore.legacyHistoryKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final restored = decoded
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')))
          .toList();
      if (restored.isNotEmpty && _messages.length <= 1) {
        setState(() {
          _messages
            ..clear()
            ..addAll(restored);
        });
      }
    } catch (_) {}
  }

  Future<void> _persistHistory() async {
    try {
      final trimmed = _messages.length > 40 ? _messages.sublist(_messages.length - 40) : List<Map<String, String>>.from(_messages);

      final uid = AiConversationStore.resolveCurrentUserId();
      final now = DateTime.now();
      final existingIdx = _activeConversationId == null
          ? -1
          : _conversations.indexWhere((c) => c.id == _activeConversationId);
      if (existingIdx >= 0) {
        _conversations[existingIdx].messages = trimmed;
        _conversations[existingIdx].updatedAt = now;
        await AiConversationStore.saveConversations(_conversations, userId: uid);
        await AiConversationStore.syncConversationRemote(_conversations[existingIdx]);
      } else {
        final firstUser = trimmed.firstWhere(
          (m) => m['role'] == 'user' && (m['content']?.trim().isNotEmpty ?? false),
          orElse: () => {'content': 'SKAVIA ${widget.appContext} AI'},
        );
        final rawTitle = (firstUser['content'] ?? 'SKAVIA AI').trim();
        final conv = AiConversation(
          id: UuidUtil.generateUuidV4(),
          userId: uid,
          title: rawTitle.length > 42 ? '${rawTitle.substring(0, 42)}...' : rawTitle,
          appContext: widget.appContext,
          roleSnapshot: widget.appContext,
          createdAt: now,
          updatedAt: now,
          messages: trimmed,
        );
        _activeConversationId = conv.id;
        _conversations.insert(0, conv);
        await AiConversationStore.saveConversations(_conversations, userId: uid);
        await AiConversationStore.syncConversationRemote(conv);
      }
    } catch (_) {}
  }

  void _startNewConversation() {
    setState(() {
      _activeConversationId = null;
      _messages
        ..clear()
        ..add({
          'role': 'assistant',
          'content': pickText('Hello! I am SKAVIA AI (${widget.appContext.replaceAll('_', ' ')} assistant). How can I help you today?', 'হ্যালো! আমি SKAVIA AI। আজ আপনাকে কীভাবে সাহায্য করতে পারি?'),
        });
    });
  }

  Future<void> _openConversationsSheet() async {
    final loaded = await AiConversationStore.loadConversations();
    if (!mounted) return;
    setState(() => _conversations = loaded);
    String searchQuery = '';
    bool showDeleted = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = _conversations.where((c) {
            if (showDeleted != c.isDeleted) return false;
            if (searchQuery.trim().isEmpty) return true;
            final q = searchQuery.toLowerCase();
            return c.title.toLowerCase().contains(q) ||
                c.appContext.toLowerCase().contains(q) ||
                c.messages.any((m) => (m['content'] ?? '').toLowerCase().contains(q));
          }).toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          pickText('AI Conversations', 'এআই কথোপকথন'),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _startNewConversation();
                        },
                        icon: const Icon(Icons.add_comment_outlined, size: 18),
                        label: Text(pickText('New Chat', 'নতুন চ্যাট')),
                      ),
                    ],
                  ),
                  TextField(
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: pickText('Search conversations...', 'কথোপকথন খুঁজুন...'),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setSheetState(() => searchQuery = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilterChip(
                        label: Text(pickText('Active', 'সক্রিয়')),
                        selected: !showDeleted,
                        onSelected: (_) => setSheetState(() => showDeleted = false),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(pickText('Deleted', 'মুছে ফেলা')),
                        selected: showDeleted,
                        onSelected: (_) => setSheetState(() => showDeleted = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: filtered.isEmpty
                        ? Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(pickText('No conversations found.', 'কোনো কথোপকথন পাওয়া যায়নি।')),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final conv = filtered[idx];
                              return ListTile(
                                dense: true,
                                title: Text(conv.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(pickText('${conv.appContext.toUpperCase()} • ${conv.messages.length} msgs', '${conv.appContext.toUpperCase()} • ${Formatters.toBengaliDigits(conv.messages.length)}টি বার্তা')),
                                onTap: conv.isDeleted
                                    ? null
                                    : () {
                                        Navigator.pop(sheetCtx);
                                        setState(() {
                                          _activeConversationId = conv.id;
                                          _messages
                                            ..clear()
                                            ..addAll(conv.messages);
                                        });
                                      },
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!conv.isDeleted)
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 18),
                                        tooltip: pickText('Rename', 'নাম বদলান'),
                                        onPressed: () async {
                                          final ctrl = TextEditingController(text: conv.title);
                                          final newName = await showDialog<String>(
                                            context: ctx,
                                            builder: (dCtx) => AlertDialog(
                                              title: Text(pickText('Rename Conversation', 'কথোপকথনের নাম বদলান')),
                                              content: TextField(controller: ctrl, autofocus: true),
                                              actions: [
                                                TextButton(onPressed: () => Navigator.pop(dCtx), child: Text(pickText('Cancel', 'বাতিল'))),
                                                FilledButton(onPressed: () => Navigator.pop(dCtx, ctrl.text.trim()), child: Text(pickText('Save', 'সংরক্ষণ করুন'))),
                                              ],
                                            ),
                                          );
                                          if (newName != null && newName.isNotEmpty) {
                                            conv.title = newName;
                                            conv.updatedAt = DateTime.now();
                                            await AiConversationStore.saveConversations(_conversations);
                                            await AiConversationStore.syncConversationRemote(conv);
                                            setSheetState(() {});
                                          }
                                        },
                                      ),
                                    IconButton(
                                      icon: Icon(
                                        conv.isDeleted ? Icons.restore_from_trash : Icons.delete_outline,
                                        size: 18,
                                      ),
                                      tooltip: conv.isDeleted ? pickText('Restore', 'ফিরিয়ে আনুন') : pickText('Delete', 'মুছুন'),
                                      onPressed: () async {
                                        conv.isDeleted = !conv.isDeleted;
                                        conv.updatedAt = DateTime.now();
                                        await AiConversationStore.saveConversations(_conversations);
                                        await AiConversationStore.syncConversationRemote(conv);
                                        setSheetState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _stopGenerating() {
    if (!_isGenerating) return;
    setState(() {
      _generationToken += 1;
      _isGenerating = false;
    });
  }

  Future<void> _sendMessage(String userText) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty || _isGenerating) return;
    final token = ++_generationToken;

    setState(() {
      _messages.add({'role': 'user', 'content': trimmed});
      _isGenerating = true;
    });
    _textController.clear();
    _scrollToBottom();
    _persistHistory();

    try {
      final ai = SkaviaAiService();
      final reply = await ai.askSkaviaAi(
        prompt: trimmed,
        appContext: widget.appContext,
        workflowHint: widget.workflowHint,
        conversationHistory: _messages
            .take(_messages.length - 1)
            .map(
              (m) => {
                'role': m['role'] ?? 'user',
                'content': m['content'] ?? '',
              },
            )
            .toList(),
      );

      if (mounted && token == _generationToken) {
        setState(() {
          _messages.add({
            'role': 'assistant',
            'content': reply,
            if (ai.lastToolTimeline.isNotEmpty) 'timeline': jsonEncode(ai.lastToolTimeline),
          });
          _liveProvider = ai.lastProvider ?? _liveProvider;
          _isGenerating = false;
        });
        _persistHistory();
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted && token == _generationToken) {
        setState(() {
          _messages.add({
            'role': 'assistant',
            'content': '⚠️ $e',
            'isError': 'true',
          });
          _isGenerating = false;
        });
        _persistHistory();
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildCurrentView() {
    final isBn = context.isBengali;
    switch (_currentMode) {
      case AiScreenMode.analyzing:
        final checklist = isBn
            ? [
                'প্রয়োজনীয় কাজের পরিধি পর্যালোচনা করা হচ্ছে...',
                'প্রয়োজনীয় ট্রেড ও দক্ষতা চিহ্নিত করা হচ্ছে...',
                'সার্ভিস বিভাগ যাচাই করা হচ্ছে...',
                'সুপারিশ প্রস্তুত করা হচ্ছে...',
              ]
            : _analysisChecklist;
        return AiAnalyzingView(
          checklist: checklist,
          onResultsTap: () =>
              setState(() => _currentMode = AiScreenMode.results),
        );
      case AiScreenMode.results:
        return AiResultsView(
          requiredSkills: _resolvedRequiredSkills,
          recommendedTeam: _resolvedRecommendedTeam,
          projectSummary: _resolvedSummary,
          projectTitle: _resolvedProjectTitle,
          projectId: _effectiveAnalysisData?['project_id']?.toString(),
          onEditRequest: () => setState(() => _currentMode = AiScreenMode.chat),
        );
      case AiScreenMode.chat:
        return AiChatView(
          quickSuggestions: _quickSuggestions,
          messages: _messages,
          isGenerating: _isGenerating,
          scrollController: _scrollController,
          textController: _textController,
          onSendMessage: _sendMessage,
          onStopGenerating: _stopGenerating,
        );
    }
  }

  Widget _buildModeTogglePill(BuildContext context, {bool fullWidth = false}) {
    final colorScheme = context.colorScheme;
    final tokens = context.skavia;
    final isBn = context.isBengali;
    final isChat = _currentMode == AiScreenMode.chat;

    Widget buildOption({
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) {
      final pill = GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: fullWidth ? 12 : 8,
            vertical: fullWidth ? 7 : 4,
          ),
          alignment: fullWidth ? Alignment.center : null,
          decoration: BoxDecoration(
            color: active ? tokens.brandAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active
                  ? tokens.onBrandAccent
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
      return fullWidth ? Expanded(child: pill) : pill;
    }

    return Container(
      margin: fullWidth
          ? const EdgeInsets.fromLTRB(16, 4, 16, 8)
          : const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.subtleBorder),
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          buildOption(
            label: isBn ? 'চ্যাট' : 'Chat',
            active: isChat,
            onTap: () => setState(() => _currentMode = AiScreenMode.chat),
          ),
          buildOption(
            label: isBn ? 'ম্যাচিং' : 'Match',
            active: !isChat,
            onTap: _switchToMatchMode,
          ),
        ],
      ),
    );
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
                              : 'Copilot • ${_liveProvider?.toUpperCase() ?? 'Live AI'}')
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
