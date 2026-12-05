import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skavia/core/services/skavia_ai_service.dart';

void main() {
  group('SkaviaAiService Live Backend Contract', () {
    test(
      'askSkaviaAi routes chat through Supabase analyze-requirement and sets provider metadata',
      () async {
        Uri? capturedUri;
        Map<String, dynamic>? capturedBody;
        String? capturedAuth;

        final mockClient = MockClient((request) async {
          capturedUri = request.url;
          capturedAuth = request.headers['Authorization'];
          capturedBody =
              jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'reply': 'Dhaka split AC gas refill usually costs BDT 2,200 - 3,000.',
              'provider': 'groq',
              'model': 'openai/gpt-oss-20b',
              'is_ai_assisted': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ai = SkaviaAiService(
          authTokenProvider: () async => 'firebase-live-jwt-token',
          httpClient: mockClient,
        );

        final reply = await ai.askSkaviaAi(
          prompt: 'AC gas charge korate koto lagbe?',
          conversationHistory: const [
            {'role': 'assistant', 'content': 'Hello!'},
          ],
        );

        expect(capturedUri.toString(), endsWith('/functions/v1/analyze-requirement'));
        expect(capturedAuth, 'Bearer firebase-live-jwt-token');
        expect(capturedBody?['mode'], 'chat');
        expect(capturedBody?['prompt'], 'AC gas charge korate koto lagbe?');
        expect(reply, contains('BDT 2,200'));
        expect(ai.lastProvider, 'groq');
        expect(ai.lastIsAiAssisted, isTrue);
      },
    );

    test(
      'askSkaviaAi throws honestly instead of returning fake offline chat when unauthenticated or backend fails',
      () async {
        final unauthAi = SkaviaAiService(
          authTokenProvider: () async => null,
          httpClient: MockClient(
            (_) async => http.Response('unexpected', 500),
          ),
        );
        await expectLater(
          unauthAi.askSkaviaAi(prompt: 'Hello'),
          throwsStateError,
        );

        final unavailableAi = SkaviaAiService(
          authTokenProvider: () async => 'jwt-token',
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({'error': 'LIVE_AI_UNAVAILABLE', 'is_ai_assisted': false}),
              503,
            ),
          ),
        );
        await expectLater(
          unavailableAi.askSkaviaAi(prompt: 'Hello'),
          throwsStateError,
        );
      },
    );

    test(
      'diagnoseRequirement preserves live AI title, team roles, summary, and rejects local_rule_fallback when strict',
      () async {
        final liveAi = SkaviaAiService(
          authTokenProvider: () async => 'jwt-token',
          httpClient: MockClient((request) async {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['mode'], 'diagnose');
            return http.Response(
              jsonEncode({
                'category_name': 'HVAC & Cooling Systems',
                'suggested_title': 'Split AC Cooling & Gas Inspection',
                'candidate_skills': ['Inverter Diagnostics', 'R410A Charging'],
                'requirement_type': 'Simple',
                'urgency': 'High',
                'extracted_location': 'Banani, Dhaka',
                'estimated_budget': 2500,
                'technical_summary': 'Check evaporator coil pressure and recharge refrigerant.',
                'recommended_team': [
                  {'role': 'Senior HVAC Technician', 'index': '1'},
                ],
                'clarifying_questions': ['What ton capacity is the AC?'],
                'provider': 'groq',
                'is_ai_assisted': true,
              }),
              200,
            );
          }),
        );

        final diag = await liveAi.diagnoseRequirement(
          'Banani te AC thanda hocche na',
          allowOfflineFallback: false,
        );

        expect(diag, isNotNull);
        expect(diag!['category_id'], 'cat_ac_hvac');
        expect(diag['suggested_title'], 'Split AC Cooling & Gas Inspection');
        expect(diag['technical_summary'], contains('evaporator coil'));
        expect((diag['recommended_team'] as List).first['role'], 'Senior HVAC Technician');
        expect(diag['provider'], 'groq');
        expect(diag['is_ai_assisted'], isTrue);

        final fakeFallbackOnlyAi = SkaviaAiService(
          authTokenProvider: () async => 'jwt-token',
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'category_name': 'Electrical Solutions',
                'provider': 'local_rule_fallback',
                'is_ai_assisted': false,
              }),
              200,
            ),
          ),
        );

        await expectLater(
          fakeFallbackOnlyAi.diagnoseRequirement(
            'Fix switchboard',
            allowOfflineFallback: false,
          ),
          throwsStateError,
        );
      },
    );
  });
}
