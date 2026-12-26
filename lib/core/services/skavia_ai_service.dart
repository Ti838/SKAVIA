import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../app/config/app_config.dart';
import '../localization/bilingual_text.dart';
import '../utils/supabase_guard.dart';
import 'skavia_ai_fallback_engine.dart';

/// Advisory AI client routing prompts through Supabase's analyze-requirement Edge Function.
/// AI outputs remain strictly advisory; they never authorize payments, escrow releases, or RBAC changes.
class SkaviaAiService {
  final Future<String?> Function()? authTokenProvider;
  final http.Client _httpClient;

  SkaviaAiService({this.authTokenProvider, http.Client? httpClient})
    : _httpClient = httpClient ?? _sharedClient;

  static final http.Client _sharedClient = http.Client();

  String? lastProvider;
  bool lastIsAiAssisted = false;
  List<Map<String, dynamic>> lastToolTimeline = const [];

  static const Duration _aiRequestTimeout = Duration(seconds: 25);

  /// Sends a conversational query to live SKAVIA AI (via Supabase Edge Function
  /// backed by server-side providers. Provider secrets are never embedded in the app.
  Future<String> askSkaviaAi({
    required String prompt,
    List<Map<String, String>>? conversationHistory,
    String appContext = 'customer',
    String? workflowHint,
  }) async {
    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      throw ArgumentError('Prompt cannot be empty.');
    }

    // AI providers are called only from the server-side Edge Function.
    String? backendError;
    final callerToken = await _resolveCallerBearerToken();
    final baseUrl = AppConfig.supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    if (callerToken != null &&
        callerToken.isNotEmpty &&
        baseUrl.isNotEmpty &&
        AppConfig.supabaseAnonKey.isNotEmpty) {
      try {
        final historyPayload =
            (conversationHistory ?? const <Map<String, String>>[])
                .where(
                  (m) =>
                      (m['role'] == 'user' || m['role'] == 'assistant') &&
                      (m['content']?.trim().isNotEmpty ?? false),
                )
                .map(
                  (m) => {'role': m['role']!, 'content': m['content']!.trim()},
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
                'app_context': appContext,
                if (workflowHint != null && workflowHint.trim().isNotEmpty)
                  'workflow_hint': workflowHint.trim(),
                'messages': historyPayload,
              }),
            )
            .timeout(_aiRequestTimeout);

        if (edgeRes.statusCode == 200) {
          final data = jsonDecode(
            utf8.decode(edgeRes.bodyBytes),
          ) as Map<String, dynamic>;
          final reply = data['reply']?.toString().trim();
          final isAi = data['is_ai_assisted'] == true;
          if (reply != null && reply.isNotEmpty && isAi) {
            lastProvider = data['provider']?.toString() ?? 'groq';
            lastIsAiAssisted = true;
            final rawTimeline = data['tool_timeline'];
            lastToolTimeline = rawTimeline is List
                ? rawTimeline
                      .whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList()
                : const [];
            return reply;
          }
          backendError = pickText(
            'SKAVIA AI had no answer. Please ask again.',
            'SKAVIA AI উত্তর দিতে পারেনি। আবার জিজ্ঞেস করুন।',
          );
        } else if (edgeRes.statusCode == 401) {
          backendError = pickText(
            'Please sign in to use SKAVIA AI.',
            'SKAVIA AI ব্যবহার করতে সাইন ইন করুন।',
          );
        } else if (edgeRes.statusCode == 429) {
          backendError = pickText(
            'SKAVIA AI is busy. Try again in a few seconds.',
            'SKAVIA AI এখন ব্যস্ত। কয়েক সেকেন্ড পরে আবার চেষ্টা করুন।',
          );
        } else {
          backendError = pickText(
            'SKAVIA AI is not available right now.',
            'SKAVIA AI এখন কাজ করছে না।',
          );
        }
      } catch (e) {
        debugPrint('[SkaviaAiService Edge Chat notice]: $e');
        backendError = pickText(
          'Could not reach SKAVIA AI. Check your internet.',
          'SKAVIA AI-তে পৌঁছানো যায়নি। ইন্টারনেট দেখে নিন।',
        );
      }
    }

    lastProvider = null;
    lastIsAiAssisted = false;
    throw StateError(
      backendError ??
          (callerToken == null
              ? pickText(
                  'Please sign in to use SKAVIA AI.',
                  'SKAVIA AI ব্যবহার করতে সাইন ইন করুন।',
                )
              : pickText(
                  'SKAVIA AI is not available right now.',
                  'SKAVIA AI এখন কাজ করছে না।',
                )),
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
    if (RegExp(r'\bac\b').hasMatch(lower) ||
        lower.contains('hvac') ||
        lower.contains('cool')) {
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
    if (RegExp(r'\bit\b').hasMatch(lower) ||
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
    if (lower.contains('event') || RegExp(r'\bav\b').hasMatch(lower)) {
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
            backendError = pickText(
              'SKAVIA AI is not available right now.',
              'SKAVIA AI এখন কাজ করছে না।',
            );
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
                  return <String, String>{'role': e.toString(), 'index': '1'};
                }).toList() ??
                const <Map<String, String>>[];

            final ruleFallback = SkaviaAiFallbackEngine.diagnoseRequirement(
              userDescription,
            );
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
              // AI output is not a quote. Budget comes from the user or a verified quote.
              'budget_estimate': null,
              'requirement_type':
                  parsed['requirement_type']?.toString() ?? 'Simple',
              'urgency': urgency,
              'skills': candidateSkills.isNotEmpty
                  ? candidateSkills
                  : ruleFallback['skills'],
              'recommended_team': recommendedTeam,
              'technical_summary': rawSummary != null && rawSummary.isNotEmpty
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
          backendError = pickText(
            'SKAVIA AI is not available right now.',
            'SKAVIA AI এখন কাজ করছে না।',
          );
        }
      }
    } catch (e) {
      debugPrint('[SkaviaAiService Edge Function notice]: $e');
      backendError = pickText(
        'Could not reach SKAVIA AI. Check your internet.',
        'SKAVIA AI-তে পৌঁছানো যায়নি। ইন্টারনেট দেখে নিন।',
      );
    }

    if (!allowOfflineFallback) {
      lastProvider = null;
      lastIsAiAssisted = false;
      throw StateError(
        backendError ??
            (callerToken == null
                ? pickText(
                    'Please sign in to use SKAVIA AI.',
                    'SKAVIA AI ব্যবহার করতে সাইন ইন করুন।',
                  )
                : pickText(
                    'SKAVIA AI is not available right now.',
                    'SKAVIA AI এখন কাজ করছে না।',
                  )),
      );
    }

    lastProvider = 'deterministic_srs_engine';
    lastIsAiAssisted = false;
    final offline = SkaviaAiFallbackEngine.diagnoseRequirement(userDescription);
    return {...offline, 'is_ai_assisted': false};
  }
}
