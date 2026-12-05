import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../app/config/app_config.dart';
import '../utils/supabase_guard.dart';
import 'skavia_ai_fallback_engine.dart';

class SkaviaAiService {
  final Future<String?> Function()? authTokenProvider;
  final http.Client _httpClient;

  SkaviaAiService({this.authTokenProvider, http.Client? httpClient})
    : _httpClient = httpClient ?? _sharedClient;

  static final http.Client _sharedClient = http.Client();

  static const String _groqEndpoint =
      'https://api.groq.com/openai/v1/chat/completions';
  static const String _openRouterEndpoint =
      'https://openrouter.ai/api/v1/chat/completions';

  static const String _defaultSystemPrompt = '''
You are SKAVIA AI (skavia AI), the official ultra-fast intelligent copilot and technical consultant for the SKAVIA platform in Bangladesh.
SKAVIA is the premier on-demand skilled workforce and turnkey business project platform in Dhaka and across Bangladesh.

Key Knowledge & Guidelines:
1. Provide accurate advice for skilled trades: Electrical, Plumbing, HVAC/AC Repair, Carpentry, Painting & Polish, Masonry & Tiles, Appliance Repair, and Corporate IT/Security.
2. Provide realistic pricing estimates in Bangladeshi Taka (৳ BDT) based on prevailing market rates in Dhaka.
3. For business clients, guide them through Turnkey Business Projects (restaurants, offices, retail stores, clinics) with multi-trade team coordination.
4. Emphasize SKAVIA's safety workflow: SSLCommerz-verified online checkout, anti-fraud 4-digit Job OTP arrival/completion confirmation, and NID/skill verification checks.
5. Communicate fluently in English or Bengali (বাংলা) depending on user preference. Keep responses polite, highly structured, practical, and concise.
''';

  String? lastProvider;
  bool lastIsAiAssisted = false;

  static const Duration _aiRequestTimeout = Duration(seconds: 25);

  /// Sends a conversational query to live SKAVIA AI (via Supabase Edge Function
  /// backed by Groq & OpenRouter). Never returns fake offline canned chat text.
  Future<String> askSkaviaAi({
    required String prompt,
    List<Map<String, String>>? conversationHistory,
  }) async {
    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      throw ArgumentError('Prompt cannot be empty.');
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _defaultSystemPrompt},
      ...?conversationHistory,
      {'role': 'user', 'content': trimmedPrompt},
    ];

    // 1. Primary secure production path: Supabase Edge Function (Groq -> OpenRouter)
    String? backendError;
    final callerToken = await _resolveCallerBearerToken();
    final baseUrl = AppConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    if (callerToken != null &&
        callerToken.isNotEmpty &&
        baseUrl.isNotEmpty &&
        AppConfig.supabaseAnonKey.isNotEmpty) {
      try {
        final historyPayload = (conversationHistory ?? const <Map<String, String>>[])
            .where(
              (m) =>
                  (m['role'] == 'user' || m['role'] == 'assistant') &&
                  (m['content']?.trim().isNotEmpty ?? false),
            )
            .map(
              (m) => {
                'role': m['role']!,
                'content': m['content']!.trim(),
              },
            )
            .toList();

        final edgeRes = await _httpClient
            .post(
              Uri.parse('$baseUrl/functions/v1/analyze-requirement'),
              headers: {
                'Content-Type': 'application/json',
                'apikey': AppConfig.supabaseAnonKey,
                'Authorization': 'Bearer $callerToken',
              },
              body: jsonEncode({
                'mode': 'chat',
                'prompt': trimmedPrompt,
                'messages': historyPayload,
              }),
            )
            .timeout(_aiRequestTimeout);

        if (edgeRes.statusCode == 200) {
          final data =
              jsonDecode(utf8.decode(edgeRes.bodyBytes)) as Map<String, dynamic>;
          final reply = data['reply']?.toString().trim();
          final isAi = data['is_ai_assisted'] == true;
          if (reply != null && reply.isNotEmpty && isAi) {
            lastProvider = data['provider']?.toString() ?? 'groq';
            lastIsAiAssisted = true;
            return reply;
          }
          backendError = 'Empty response from live AI backend.';
        } else if (edgeRes.statusCode == 401) {
          backendError = 'Please sign in to chat with live SKAVIA AI.';
        } else if (edgeRes.statusCode == 429) {
          backendError = 'SKAVIA AI rate limit reached. Please retry in a few seconds.';
        } else {
          backendError = 'Live AI service returned HTTP ${edgeRes.statusCode}.';
        }
      } catch (e) {
        debugPrint('[SkaviaAiService Edge Chat notice]: $e');
        backendError = 'Network error reaching SKAVIA AI backend.';
      }
    }

    // 2. Optional direct dev-build override (only if --dart-define keys were supplied)
    if (AppConfig.groqApiKey.isNotEmpty) {
      for (final modelName in const ['openai/gpt-oss-20b', 'openai/gpt-oss-120b']) {
        try {
          final response = await _httpClient
              .post(
                Uri.parse(_groqEndpoint),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${AppConfig.groqApiKey}',
                },
                body: jsonEncode({
                  'model': modelName,
                  'messages': messages,
                  'temperature': 0.7,
                  'max_tokens': 1024,
                }),
              )
              .timeout(_aiRequestTimeout);

          if (response.statusCode == 200) {
            final data = jsonDecode(utf8.decode(response.bodyBytes));
            final reply =
                data['choices']?[0]?['message']?['content'] as String?;
            if (reply != null && reply.trim().isNotEmpty) {
              lastProvider = 'groq';
              lastIsAiAssisted = true;
              return reply.trim();
            }
          }
        } catch (e) {
          debugPrint('[SkaviaAiService Groq $modelName notice]: $e');
        }
      }
    }

    if (AppConfig.openRouterApiKey.isNotEmpty) {
      for (final modelName in const [
        'nvidia/nemotron-3.5-lightning:free',
        'openrouter/free',
      ]) {
        try {
          final response = await _httpClient
              .post(
                Uri.parse(_openRouterEndpoint),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${AppConfig.openRouterApiKey}',
                  'HTTP-Referer': 'https://skavia-bd.vercel.app',
                  'X-Title': 'SKAVIA AI Mobile',
                },
                body: jsonEncode({
                  'model': modelName,
                  'messages': messages,
                  'temperature': 0.7,
                  'max_tokens': 1024,
                }),
              )
              .timeout(_aiRequestTimeout);

          if (response.statusCode == 200) {
            final data = jsonDecode(utf8.decode(response.bodyBytes));
            final reply =
                data['choices']?[0]?['message']?['content'] as String?;
            if (reply != null && reply.trim().isNotEmpty) {
              lastProvider = 'openrouter';
              lastIsAiAssisted = true;
              return reply.trim();
            }
          }
        } catch (e) {
          debugPrint('[SkaviaAiService OpenRouter notice]: $e');
        }
      }
    }

    lastProvider = null;
    lastIsAiAssisted = false;
    throw StateError(
      backendError ??
          (callerToken == null
              ? 'Please sign in to chat with live SKAVIA AI.'
              : 'Unable to reach live SKAVIA AI service.'),
    );
  }

  Future<String?> _resolveCallerBearerToken() async {
    final provider = authTokenProvider;
    if (provider != null) {
      try {
        final token = await provider();
        if (token != null && token.trim().isNotEmpty) return token.trim();
      } catch (_) {}
    }
    try {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        final idToken = await fbUser.getIdToken();
        if (idToken != null && idToken.trim().isNotEmpty) {
          return idToken.trim();
        }
      }
    } catch (_) {}
    final sbClient = tryGetSupabaseClient();
    final sbToken = sbClient?.auth.currentSession?.accessToken;
    if (sbToken != null && sbToken.trim().isNotEmpty) {
      return sbToken.trim();
    }
    return null;
  }

  static String _mapCategoryId(String categoryName) {
    final lower = categoryName.toLowerCase();
    if (lower.contains('hvac') || lower.contains('cool')) {
      return 'cat_ac_hvac';
    }
    if (lower.contains('plumb') || lower.contains('water')) {
      return 'cat_plumbing';
    }
    if (lower.contains('carpent') ||
        lower.contains('wood') ||
        lower.contains('renovat') ||
        lower.contains('paint') ||
        lower.contains('civil')) {
      return 'cat_civil_carpentry';
    }
    if (lower.contains('it') ||
        lower.contains('security') ||
        lower.contains('network') ||
        lower.contains('camera')) {
      return 'cat_it_creative';
    }
    if (lower.contains('agri') || lower.contains('irrig')) {
      return 'cat_agriculture';
    }
    if (lower.contains('logist') || lower.contains('shift')) {
      return 'cat_logistics';
    }
    if (lower.contains('event') || lower.contains('av')) {
      return 'cat_events';
    }
    return 'cat_electrical';
  }

  /// Diagnoses a customer requirement from natural language using the live
  /// Supabase Edge Function (Groq -> OpenRouter).
  /// When [allowOfflineFallback] is `false`, throws if live AI inference fails.
  Future<Map<String, dynamic>?> diagnoseRequirement(
    String userDescription, {
    bool allowOfflineFallback = true,
  }) async {
    String? backendError;
    final callerToken = await _resolveCallerBearerToken();
    try {
      if (callerToken != null && callerToken.isNotEmpty) {
        final baseUrl = AppConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
        final edgeRes = await _httpClient
            .post(
              Uri.parse('$baseUrl/functions/v1/analyze-requirement'),
              headers: {
                'Content-Type': 'application/json',
                'apikey': AppConfig.supabaseAnonKey,
                'Authorization': 'Bearer $callerToken',
              },
              body: jsonEncode({
                'mode': 'diagnose',
                'description': userDescription,
              }),
            )
            .timeout(_aiRequestTimeout);

        if (edgeRes.statusCode == 200) {
          final parsed = jsonDecode(
            utf8.decode(edgeRes.bodyBytes),
          ) as Map<String, dynamic>;
          final isAi = parsed['is_ai_assisted'] == true;
          if (!allowOfflineFallback && !isAi) {
            backendError =
                'Live cloud AI providers are currently unavailable.';
          } else {
            final catName = parsed['category_name']?.toString() ?? '';
            final catId = _mapCategoryId(catName);

            final candidateSkills =
                (parsed['candidate_skills'] as List?)
                    ?.map((e) => e.toString().trim())
                    .where((e) => e.isNotEmpty)
                    .toList() ??
                <String>[];
            final recommendedTeam =
                (parsed['recommended_team'] as List?)?.map((e) {
                  if (e is Map) {
                    return <String, String>{
                      'role': e['role']?.toString() ?? 'Verified Specialist',
                      'index': e['index']?.toString() ?? '1',
                    };
                  }
                  return <String, String>{
                    'role': e.toString(),
                    'index': '1',
                  };
                }).toList() ??
                const <Map<String, String>>[];

            final ruleFallback = SkaviaAiFallbackEngine.diagnoseRequirement(
              userDescription,
            );
            final estBudget =
                (parsed['estimated_budget'] as num?)?.toDouble() ??
                (ruleFallback['budget_estimate'] as num?)?.toDouble() ??
                1500.0;
            final rawUrgency = parsed['urgency']?.toString() ?? '';
            final urgency = rawUrgency.isNotEmpty ? rawUrgency : 'Medium';
            final rawSummary = parsed['technical_summary']?.toString().trim();

            lastProvider = parsed['provider']?.toString() ?? 'edge_function';
            lastIsAiAssisted = isAi;

            return {
              'category_id': catId,
              'category_name': catName.isNotEmpty
                  ? catName
                  : 'Electrical Solutions',
              'suggested_title':
                  parsed['suggested_title']?.toString().trim().isNotEmpty ==
                      true
                  ? parsed['suggested_title'].toString().trim()
                  : ruleFallback['suggested_title'],
              'budget_estimate': estBudget,
              'requirement_type':
                  parsed['requirement_type']?.toString() ?? 'Simple',
              'urgency': urgency,
              'skills': candidateSkills.isNotEmpty
                  ? candidateSkills
                  : ruleFallback['skills'],
              'recommended_team': recommendedTeam,
              'technical_summary':
                  rawSummary != null && rawSummary.isNotEmpty
                  ? rawSummary
                  : (candidateSkills.isNotEmpty
                        ? 'Required Skills: ${candidateSkills.join(", ")}'
                        : ruleFallback['technical_summary']),
              'extracted_location': parsed['extracted_location'],
              'clarifying_questions': parsed['clarifying_questions'] ?? [],
              'is_ai_assisted': isAi,
              'provider': parsed['provider'] ?? 'edge_function',
            };
          }
        } else {
          backendError = 'Live AI backend returned HTTP ${edgeRes.statusCode}.';
        }
      }
    } catch (e) {
      debugPrint('[SkaviaAiService Edge Function notice]: $e');
      backendError = 'Network error reaching SKAVIA AI backend.';
    }

    if (AppConfig.groqApiKey.isNotEmpty ||
        AppConfig.openRouterApiKey.isNotEmpty) {
      const diagnosticPrompt = '''
Analyze the user's service requirement in Bangladesh. Return ONLY a valid JSON object without markdown fences:
{
  "category_id": "cat_electrical" | "cat_plumbing" | "cat_ac_hvac" | "cat_civil_carpentry",
  "category_name": "Trade Category Name",
  "suggested_title": "Concise professional title (max 5 words)",
  "budget_estimate": 1500,
  "urgency": "Standard" | "Emergency",
  "skills": ["Primary Skill", "Secondary Skill"],
  "technical_summary": "1 sentence technical summary of trade tools and scope"
}
''';
      try {
        final reply = await askSkaviaAi(
          prompt: '$diagnosticPrompt\n\nUser request: "$userDescription"',
        );
        String cleaned = reply.trim();
        if (cleaned.startsWith('```json')) cleaned = cleaned.substring(7);
        if (cleaned.startsWith('```')) cleaned = cleaned.substring(3);
        if (cleaned.endsWith('```')) {
          cleaned = cleaned.substring(0, cleaned.length - 3);
        }

        final parsed = jsonDecode(cleaned.trim()) as Map<String, dynamic>;
        final ruleFallback = SkaviaAiFallbackEngine.diagnoseRequirement(
          userDescription,
        );
        return {
          'category_id': parsed['category_id'] ?? ruleFallback['category_id'],
          'category_name':
              parsed['category_name'] ?? ruleFallback['category_name'],
          'suggested_title':
              parsed['suggested_title'] ?? ruleFallback['suggested_title'],
          'budget_estimate':
              parsed['budget_estimate'] ?? ruleFallback['budget_estimate'],
          'urgency': parsed['urgency'] ?? ruleFallback['urgency'],
          'skills':
              (parsed['skills'] is List &&
                  (parsed['skills'] as List).isNotEmpty)
              ? (parsed['skills'] as List).map((e) => e.toString()).toList()
              : ruleFallback['skills'],
          'technical_summary':
              parsed['technical_summary'] ?? ruleFallback['technical_summary'],
          'is_ai_assisted': true,
          'provider': 'ai_inference',
        };
      } catch (e) {
        debugPrint('[SkaviaAiService direct model error]: $e');
      }
    }

    if (!allowOfflineFallback) {
      lastProvider = null;
      lastIsAiAssisted = false;
      throw StateError(
        backendError ??
            (callerToken == null
                ? 'Please sign in to run live AI requirement diagnosis.'
                : 'Live AI requirement diagnosis is unavailable right now.'),
      );
    }

    lastProvider = 'deterministic_srs_engine';
    lastIsAiAssisted = false;
    final offline = SkaviaAiFallbackEngine.diagnoseRequirement(userDescription);
    return {...offline, 'is_ai_assisted': false};
  }
}
