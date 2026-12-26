import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/features/ai_assistant/presentation/screens/skavia_ai_screen.dart';
import 'package:skavia/features/ai_assistant/presentation/widgets/ai_chat_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'SkaviaAiScreen restores saved conversation & tool timeline without re-executing actions',
    (tester) async {
      final saved = [
        {'role': 'user', 'content': 'Find AC repair service'},
        {
          'role': 'assistant',
          'content': 'SKAVIA TECH handles AC Servicing.',
          'timeline': jsonEncode([
            {
              'tool': 'lookup_branches_and_services',
              'status': 'completed',
              'summary': 'Loaded active branches and services.',
            },
          ]),
        },
      ];
      SharedPreferences.setMockInitialValues({
        'skavia_mobile_ai_history_v1': jsonEncode(saved),
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const SkaviaAiScreen(initialMode: AiScreenMode.chat),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Find AC repair service'), findsOneWidget);
      expect(find.text('SKAVIA TECH handles AC Servicing.'), findsOneWidget);
      expect(
        find.text('lookup_branches_and_services: completed'),
        findsOneWidget,
      );
      expect(find.text('Copy'), findsOneWidget);
    },
  );

  testWidgets(
    'AiChatView displays Stop while generating and Retry on failed response',
    (tester) async {
      var stopped = false;
      var retriedPrompt = '';
      final textCtrl = TextEditingController();
      final scrollCtrl = ScrollController();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: AiChatView(
              quickSuggestions: const [],
              messages: const [
                {'role': 'user', 'content': 'Check wallet'},
                {
                  'role': 'assistant',
                  'content': 'Network timeout',
                  'isError': 'true',
                },
              ],
              isGenerating: true,
              scrollController: scrollCtrl,
              textController: textCtrl,
              onSendMessage: (msg) => retriedPrompt = msg,
              onStopGenerating: () => stopped = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byTooltip('Stop generating'), findsOneWidget);
      await tester.tap(find.byTooltip('Stop generating'));
      expect(stopped, isTrue);

      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retriedPrompt, 'Check wallet');

      textCtrl.dispose();
      scrollCtrl.dispose();
    },
  );
}
