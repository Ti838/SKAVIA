part of 'skavia_ai_screen.dart';

/// Asking and answering.
mixin _SkaviaAiScreenStateChat
    on _SkaviaAiScreenStateBase, _SkaviaAiScreenStateHistory {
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
            if (ai.lastToolTimeline.isNotEmpty)
              'timeline': jsonEncode(ai.lastToolTimeline),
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
}
