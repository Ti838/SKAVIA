part of 'skavia_ai_screen.dart';

/// Earlier conversations.
mixin _SkaviaAiScreenStateHistory on _SkaviaAiScreenStateBase {
  Future<void> _restoreHistory() async {
    try {
      final loaded = await AiConversationStore.loadConversations();
      if (!mounted) return;
      if (loaded.isNotEmpty) {
        _conversations = loaded;
        final active = loaded.firstWhere(
          (c) => !c.isDeleted && c.appContext == widget.appContext,
          orElse: () => loaded.firstWhere(
            (c) => !c.isDeleted,
            orElse: () => loaded.first,
          ),
        );
        if (!active.isDeleted &&
            active.messages.isNotEmpty &&
            _messages.length <= 1 &&
            (widget.initialPrompt == null ||
                widget.initialPrompt!.trim().isEmpty)) {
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
          .map(
            (m) => m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
          )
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
      final trimmed = _messages.length > 40
          ? _messages.sublist(_messages.length - 40)
          : List<Map<String, String>>.from(_messages);

      final uid = AiConversationStore.resolveCurrentUserId();
      final now = DateTime.now();
      final existingIdx = _activeConversationId == null
          ? -1
          : _conversations.indexWhere((c) => c.id == _activeConversationId);
      if (existingIdx >= 0) {
        _conversations[existingIdx].messages = trimmed;
        _conversations[existingIdx].updatedAt = now;
        await AiConversationStore.saveConversations(
          _conversations,
          userId: uid,
        );
        await AiConversationStore.syncConversationRemote(
          _conversations[existingIdx],
        );
      } else {
        final firstUser = trimmed.firstWhere(
          (m) =>
              m['role'] == 'user' && (m['content']?.trim().isNotEmpty ?? false),
          orElse: () => {'content': 'SKAVIA ${widget.appContext} AI'},
        );
        final rawTitle = (firstUser['content'] ?? 'SKAVIA AI').trim();
        final conv = AiConversation(
          id: UuidUtil.generateUuidV4(),
          userId: uid,
          title: rawTitle.length > 42
              ? '${rawTitle.substring(0, 42)}...'
              : rawTitle,
          appContext: widget.appContext,
          roleSnapshot: widget.appContext,
          createdAt: now,
          updatedAt: now,
          messages: trimmed,
        );
        _activeConversationId = conv.id;
        _conversations.insert(0, conv);
        await AiConversationStore.saveConversations(
          _conversations,
          userId: uid,
        );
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
          'content': pickText(
            'Hello! I am SKAVIA AI (${widget.appContext.replaceAll('_', ' ')} assistant). How can I help you today?',
            'হ্যালো! আমি SKAVIA AI। আজ আপনাকে কীভাবে সাহায্য করতে পারি?',
          ),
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
                c.messages.any(
                  (m) => (m['content'] ?? '').toLowerCase().contains(q),
                );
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
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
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
                      hintText: pickText(
                        'Search conversations...',
                        'কথোপকথন খুঁজুন...',
                      ),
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
                        onSelected: (_) =>
                            setSheetState(() => showDeleted = false),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(pickText('Deleted', 'মুছে ফেলা')),
                        selected: showDeleted,
                        onSelected: (_) =>
                            setSheetState(() => showDeleted = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: filtered.isEmpty
                        ? Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              pickText(
                                'No conversations found.',
                                'কোনো কথোপকথন পাওয়া যায়নি।',
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final conv = filtered[idx];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  conv.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  pickText(
                                    '${conv.appContext.toUpperCase()} • ${conv.messages.length} msgs',
                                    '${conv.appContext.toUpperCase()} • ${Formatters.toBengaliDigits(conv.messages.length)}টি বার্তা',
                                  ),
                                ),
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
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        tooltip: pickText(
                                          'Rename',
                                          'নাম বদলান',
                                        ),
                                        onPressed: () async {
                                          final ctrl = TextEditingController(
                                            text: conv.title,
                                          );
                                          final newName =
                                              await showDialog<String>(
                                                context: ctx,
                                                builder: (dCtx) => AlertDialog(
                                                  title: Text(
                                                    pickText(
                                                      'Rename Conversation',
                                                      'কথোপকথনের নাম বদলান',
                                                    ),
                                                  ),
                                                  content: TextField(
                                                    controller: ctrl,
                                                    autofocus: true,
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(dCtx),
                                                      child: Text(
                                                        pickText(
                                                          'Cancel',
                                                          'বাতিল',
                                                        ),
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                            dCtx,
                                                            ctrl.text.trim(),
                                                          ),
                                                      child: Text(
                                                        pickText(
                                                          'Save',
                                                          'সংরক্ষণ করুন',
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                          if (newName != null &&
                                              newName.isNotEmpty) {
                                            conv.title = newName;
                                            conv.updatedAt = DateTime.now();
                                            await AiConversationStore.saveConversations(
                                              _conversations,
                                            );
                                            await AiConversationStore.syncConversationRemote(
                                              conv,
                                            );
                                            setSheetState(() {});
                                          }
                                        },
                                      ),
                                    IconButton(
                                      icon: Icon(
                                        conv.isDeleted
                                            ? Icons.restore_from_trash
                                            : Icons.delete_outline,
                                        size: 18,
                                      ),
                                      tooltip: conv.isDeleted
                                          ? pickText('Restore', 'ফিরিয়ে আনুন')
                                          : pickText('Delete', 'মুছুন'),
                                      onPressed: () async {
                                        conv.isDeleted = !conv.isDeleted;
                                        conv.updatedAt = DateTime.now();
                                        await AiConversationStore.saveConversations(
                                          _conversations,
                                        );
                                        await AiConversationStore.syncConversationRemote(
                                          conv,
                                        );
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
}
