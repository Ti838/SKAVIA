part of 'skavia_ai_screen.dart';

/// The current view and the switch above it.
mixin _SkaviaAiScreenStateSections
    on
        _SkaviaAiScreenStateBase,
        _SkaviaAiScreenStateAnalysis,
        _SkaviaAiScreenStateChat {
  List<Map<String, dynamic>> get _quickSuggestions {
    switch (widget.appContext) {
      case 'worker':
        return [
          {
            'icon': Icons.work_outline_rounded,
            'label': pickText(
              'Show open matching job leads',
              'আমার সঙ্গে মেলে এমন খোলা কাজ দেখাও',
            ),
          },
          {
            'icon': Icons.account_balance_wallet_outlined,
            'label': pickText(
              'Check my recent earnings & payouts',
              'আমার সাম্প্রতিক আয় ও পাওনা দেখাও',
            ),
          },
          {
            'icon': Icons.request_quote_outlined,
            'label': pickText(
              'Help me draft a service proposal',
              'একটি কাজের প্রস্তাব লিখতে সাহায্য করো',
            ),
          },
          {
            'icon': Icons.assignment_outlined,
            'label': pickText(
              'Check my active service requests',
              'আমার চলমান সার্ভিস অনুরোধ দেখাও',
            ),
          },
        ];
      case 'business':
        return [
          {
            'icon': Icons.business_center_outlined,
            'label': pickText(
              'Summarize my active business projects',
              'আমার চলমান প্রজেক্টের সারাংশ দাও',
            ),
          },
          {
            'icon': Icons.architecture_rounded,
            'label': pickText(
              'Plan a multi-branch office setup',
              'একাধিক শাখার অফিস সাজানোর পরিকল্পনা করো',
            ),
          },
          {
            'icon': Icons.insights_rounded,
            'label': pickText(
              'Review project budgets & milestones',
              'প্রজেক্টের বাজেট ও মাইলস্টোন দেখাও',
            ),
          },
          {
            'icon': Icons.category_outlined,
            'label': pickText(
              'Compare SKAVIA branch services',
              'SKAVIA-র শাখাগুলোর সার্ভিস তুলনা করো',
            ),
          },
        ];
      case 'team_leader':
        return [
          {
            'icon': Icons.groups_rounded,
            'label': pickText(
              'Summarize team tasks & deadlines',
              'টিমের টাস্ক ও শেষ তারিখের সারাংশ দাও',
            ),
          },
          {
            'icon': Icons.checklist_rounded,
            'label': pickText(
              'Explain high-priority team tasks',
              'টিমের জরুরি টাস্কগুলো বুঝিয়ে দাও',
            ),
          },
          {
            'icon': Icons.engineering_outlined,
            'label': pickText(
              'Coordinate specialist task allocation',
              'বিশেষজ্ঞদের মধ্যে টাস্ক ভাগ করতে সাহায্য করো',
            ),
          },
          {
            'icon': Icons.trending_up_rounded,
            'label': pickText(
              'Check team progress status',
              'টিমের অগ্রগতি দেখাও',
            ),
          },
        ];
      default:
        return [
          {
            'icon': Icons.ac_unit,
            'label': pickText(
              'AC Repair in Gulshan',
              'গুলশানে এসি মেরামত (AC Repair)',
            ),
          },
          {
            'icon': Icons.flash_on,
            'label': pickText(
              'Emergency Electrician',
              'জরুরি ইলেকট্রিশিয়ান (Electrician)',
            ),
          },
          {
            'icon': Icons.videocam_rounded,
            'label': pickText(
              'CCTV & POS Network Setup',
              'সিসিটিভি ও POS নেটওয়ার্ক বসানো (CCTV)',
            ),
          },
          {
            'icon': Icons.receipt_long_outlined,
            'label': pickText(
              'Check my booking status',
              'আমার বুকিংয়ের অবস্থা দেখাও',
            ),
          },
        ];
    }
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
}
