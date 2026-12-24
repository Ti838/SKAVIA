import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/services/skavia_ai_service.dart';
import 'package:skavia/features/ai_assistant/data/ai_conversation_store.dart';
import 'package:skavia/features/ai_assistant/presentation/screens/skavia_ai_screen.dart';
import 'package:skavia/features/ai_assistant/presentation/widgets/contextual_ai_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AiConversationStore migrates legacy history and supports rename, delete, restore', () async {
    SharedPreferences.setMockInitialValues({
      AiConversationStore.legacyHistoryKey: jsonEncode([
        {'role': 'user', 'content': 'Need AC service in Banani'},
        {'role': 'assistant', 'content': 'I can help you book an AC specialist.'},
      ]),
    });

    final loaded = await AiConversationStore.loadConversations(userId: 'guest');
    expect(loaded.length, 1);
    expect(loaded.first.title, contains('Need AC service'));
    expect(loaded.first.messages.length, 2);

    loaded.first.title = 'Banani AC Booking';
    loaded.first.isDeleted = true;
    await AiConversationStore.saveConversations(loaded, userId: 'guest');

    final reloadedDeleted = await AiConversationStore.loadConversations(userId: 'guest');
    expect(reloadedDeleted.first.title, 'Banani AC Booking');
    expect(reloadedDeleted.first.isDeleted, isTrue);

    reloadedDeleted.first.isDeleted = false;
    await AiConversationStore.saveConversations(reloadedDeleted, userId: 'guest');

    final restored = await AiConversationStore.loadConversations(userId: 'guest');
    expect(restored.first.isDeleted, isFalse);
  });

  test('SkaviaAiService forwards app_context and workflow_hint to centralized backend', () async {
    Map<String, dynamic>? capturedBody;
    final client = MockClient((req) async {
      capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'reply': 'Matched 2 open electrical jobs.',
          'provider': 'groq',
          'is_ai_assisted': true,
          'tool_timeline': [
            {'tool': 'get_worker_matching_opportunities', 'status': 'completed', 'summary': 'ok'},
          ],
        }),
        200,
      );
    });

    final service = SkaviaAiService(
      authTokenProvider: () async => 'test-token',
      httpClient: client,
    );

    final reply = await service.askSkaviaAi(
      prompt: 'Show matching leads',
      appContext: 'worker',
      workflowHint: 'worker_job_matching',
    );

    expect(reply, 'Matched 2 open electrical jobs.');
    expect(capturedBody?['app_context'], 'worker');
    expect(capturedBody?['workflow_hint'], 'worker_job_matching');
    expect(service.lastToolTimeline.first['tool'], 'get_worker_matching_opportunities');
  });

  testWidgets('SkaviaAiScreen adapts quick suggestions per role context', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SkaviaAiScreen(appContext: 'team_leader'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Summarize team tasks & deadlines'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const SkaviaAiScreen(appContext: 'business'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Summarize my active business projects'), findsOneWidget);
  });

  testWidgets('ContextualAiCard renders without overflow at 320dp and 2.0x textScale', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2.0),
          ),
          child: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(12),
              child: ContextualAiCard(
                title: 'AI Job & Proposal Assistant',
                subtitle: 'Find matching leads, review earnings, or draft quotes',
                appContext: 'worker',
                workflowHint: 'worker_job_matching',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AI Job & Proposal Assistant'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AiConversationStore isolates conversations between two accounts and merges two devices without duplicates', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final convA = AiConversation(
      id: '11111111-1111-4111-8111-111111111111',
      userId: 'uid-alpha',
      title: 'Alpha Project',
      appContext: 'business',
      roleSnapshot: 'business',
      createdAt: now,
      updatedAt: now,
      messages: [
        {'id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role': 'user', 'content': 'Plan office wiring'},
      ],
    );
    final convB = AiConversation(
      id: '22222222-2222-4222-8222-222222222222',
      userId: 'uid-beta',
      title: 'Beta Private Chat',
      appContext: 'worker',
      roleSnapshot: 'worker',
      createdAt: now,
      updatedAt: now,
      messages: [
        {'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'role': 'user', 'content': 'My private earnings'},
      ],
    );

    await AiConversationStore.saveConversations([convA], userId: 'uid-alpha');
    await AiConversationStore.saveConversations([convB], userId: 'uid-beta');

    final loadedA = await AiConversationStore.loadConversations(userId: 'uid-alpha');
    final loadedB = await AiConversationStore.loadConversations(userId: 'uid-beta');
    expect(loadedA.map((c) => c.id), ['11111111-1111-4111-8111-111111111111']);
    expect(loadedB.map((c) => c.id), ['22222222-2222-4222-8222-222222222222']);

    // Device 2 adds an assistant reply to convA with a newer updatedAt
    final convADevice2 = AiConversation(
      id: '11111111-1111-4111-8111-111111111111',
      userId: 'uid-alpha',
      title: 'Alpha Project',
      appContext: 'business',
      roleSnapshot: 'business',
      createdAt: now,
      updatedAt: now.add(const Duration(seconds: 10)),
      messages: [
        {'id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'role': 'user', 'content': 'Plan office wiring'},
        {'id': 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', 'role': 'assistant', 'content': 'Scope prepared.'},
      ],
    );

    final merged = AiConversationStore.mergeConversations([convA], [convADevice2]);
    expect(merged.length, 1);
    expect(merged.first.messages.length, 2);
  });
}