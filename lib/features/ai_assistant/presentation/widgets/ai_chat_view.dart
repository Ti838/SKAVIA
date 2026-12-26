import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Interactive Copilot Chat View (with Groq 70B & Quick Suggestions)
class AiChatView extends StatelessWidget {
  final List<Map<String, dynamic>> quickSuggestions;
  final List<Map<String, String>> messages;
  final bool isGenerating;
  final ScrollController scrollController;
  final TextEditingController textController;
  final ValueChanged<String> onSendMessage;
  final VoidCallback? onStopGenerating;
  final VoidCallback? onNewChat;

  const AiChatView({
    super.key,
    required this.quickSuggestions,
    required this.messages,
    required this.isGenerating,
    required this.scrollController,
    required this.textController,
    required this.onSendMessage,
    this.onStopGenerating,
    this.onNewChat,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = context.skavia;

    return Column(
      key: const ValueKey('chat_view'),
      children: [
        // Quick suggestions bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.subtleCardBg,
            border: Border(
              bottom: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: quickSuggestions.map((suggestion) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    avatar: Icon(
                      suggestion['icon'] as IconData,
                      size: 14,
                      color: colorScheme.primary,
                    ),
                    label: Text(
                      suggestion['label'] as String,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    backgroundColor: colorScheme.surface,
                    side: BorderSide(color: colorScheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onPressed: () =>
                        onSendMessage(suggestion['label'] as String),
                  ),
                );
              }).toList(),
            ),
          ),
        ),

        // Messages list
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final msg = messages[index];
              final isUser = msg['role'] == 'user';
              final content = msg['content'] ?? '';

              return Align(
                alignment: isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.82,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isUser
                        ? context.skavia.brandAccent
                        : tokens.subtleCardBg,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 18),
                    ),
                    border: isUser
                        ? null
                        : Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isUser) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              AppAssets.emblem,
                              width: 14,
                              height: 14,
                              errorBuilder: (_, error, stack) => Icon(
                                Icons.auto_awesome,
                                size: 14,
                                color: context.skavia.brandAccent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'SKAVIA AI',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: context.skavia.brandAccent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        content,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: isUser
                              ? context.skavia.onBrandAccent
                              : colorScheme.onSurface,
                          height: 1.4,
                        ),
                      ),
                      if (!isUser) ...[
                        if ((msg['timeline'] ?? '').isNotEmpty &&
                            msg['timeline'] != '[]')
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children:
                                  (jsonDecode(msg['timeline']!)
                                          as List<dynamic>)
                                      .whereType<Map>()
                                      .map(
                                        (ev) => Chip(
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          avatar: Icon(
                                            ev['status'] == 'completed'
                                                ? Icons.check_circle_outline
                                                : Icons.error_outline,
                                            size: 13,
                                            color: ev['status'] == 'completed'
                                                ? tokens.success
                                                : colorScheme.error,
                                          ),
                                          label: Text(
                                            '${ev['tool']}: ${ev['status']}',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: content));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.pick(
                                        'Copied response to clipboard',
                                        'উত্তরটি কপি হয়েছে',
                                      ),
                                    ),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                  horizontal: 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 13,
                                      color: tokens.mutedText,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      context.pick('Copy', 'কপি করুন'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: tokens.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if ((msg['isError'] == 'true' ||
                                    msg['error'] == 'true') &&
                                index > 0 &&
                                messages[index - 1]['role'] == 'user')
                              Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: InkWell(
                                  onTap: () => onSendMessage(
                                    messages[index - 1]['content'] ?? '',
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.refresh_rounded,
                                        size: 13,
                                        color: colorScheme.primary,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        context.pick(
                                          'Retry',
                                          'আবার চেষ্টা করুন',
                                        ),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Generating indicator
        if (isGenerating)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  context.pick(
                    'SKAVIA AI is analyzing...',
                    'SKAVIA AI বিশ্লেষণ করছে...',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),

        // Chat Input bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: tokens.subtleCardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: textController,
                    minLines: 1,
                    maxLines: 4,
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: context.pick(
                        'Ask SKAVIA AI anything...',
                        'SKAVIA AI-কে যেকোনো প্রশ্ন করুন...',
                      ),
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      filled: false,
                      fillColor: Colors.transparent,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onSubmitted: onSendMessage,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: isGenerating && onStopGenerating != null
                      ? colorScheme.error
                      : context.skavia.brandAccent,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  tooltip: isGenerating
                      ? context.pick('Stop generating', 'উত্তর তৈরি থামান')
                      : context.pick('Send message', 'বার্তা পাঠান'),
                  icon: Icon(
                    isGenerating && onStopGenerating != null
                        ? Icons.stop_rounded
                        : Icons.send_rounded,
                    color: isGenerating && onStopGenerating != null
                        ? colorScheme.onError
                        : context.skavia.onBrandAccent,
                    size: 20,
                  ),
                  onPressed: isGenerating && onStopGenerating != null
                      ? onStopGenerating
                      : () => onSendMessage(textController.text),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
