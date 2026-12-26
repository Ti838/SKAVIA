import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/supabase_guard.dart';
import '../../../core/utils/uuid_util.dart';

class AiConversation {
  final String id;
  final String userId;
  String title;
  final String appContext;
  final String roleSnapshot;
  bool isDeleted;
  DateTime createdAt;
  DateTime updatedAt;
  List<Map<String, String>> messages;

  AiConversation({
    required this.id,
    required this.userId,
    required this.title,
    required this.appContext,
    required this.roleSnapshot,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'app_context': appContext,
    'role_snapshot': roleSnapshot,
    'is_deleted': isDeleted,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'messages': messages,
  };

  factory AiConversation.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final parsedMsgs = <Map<String, String>>[];
    if (rawMsgs is List) {
      for (final m in rawMsgs) {
        if (m is Map) {
          parsedMsgs.add(
            m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
          );
        }
      }
    }
    final rawId = json['id']?.toString() ?? '';
    return AiConversation(
      id: UuidUtil.isValidUuid(rawId) ? rawId : UuidUtil.generateUuidV4(),
      userId: json['user_id']?.toString() ?? 'guest',
      title: json['title']?.toString() ?? 'SKAVIA AI Chat',
      appContext: json['app_context']?.toString() ?? 'customer',
      roleSnapshot: json['role_snapshot']?.toString() ?? 'customer',
      isDeleted: json['is_deleted'] == true,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now(),
      messages: parsedMsgs,
    );
  }
}

class AiConversationStore {
  static const String legacyHistoryKey = 'skavia_mobile_ai_history_v1';
  static const String _storePrefix = 'skavia_mobile_ai_conversations_v2_';

  static String resolveCurrentUserId() {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  static String _prefsKey(String userId) => '$_storePrefix$userId';

  static List<AiConversation> mergeConversations(
    List<AiConversation> local,
    List<AiConversation> remote,
  ) {
    final byId = {for (final c in local) c.id: c};
    for (final rc in remote) {
      final existing = byId[rc.id];
      if (existing == null || rc.updatedAt.isAfter(existing.updatedAt)) {
        byId[rc.id] = rc;
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return merged;
  }

  static Future<List<AiConversation>> loadConversations({
    String? userId,
  }) async {
    final uid = userId ?? resolveCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey(uid));

    final list = <AiConversation>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            list.add(AiConversation.fromJson(item));
          } else if (item is Map) {
            list.add(AiConversation.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      } catch (_) {}
    }

    final legacyRaw = prefs.getString(legacyHistoryKey);
    if (list.isEmpty && legacyRaw != null && legacyRaw.isNotEmpty) {
      try {
        final decodedLegacy = jsonDecode(legacyRaw) as List<dynamic>;
        final migratedMsgs = decodedLegacy
            .whereType<Map>()
            .map(
              (m) =>
                  m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
            )
            .toList();
        if (migratedMsgs.isNotEmpty) {
          final firstUser = migratedMsgs.firstWhere(
            (m) =>
                m['role'] == 'user' &&
                (m['content']?.trim().isNotEmpty ?? false),
            orElse: () => {'content': 'Migrated SKAVIA AI Chat'},
          );
          final titleText = (firstUser['content'] ?? 'Migrated SKAVIA AI Chat')
              .trim();
          final now = DateTime.now();
          list.add(
            AiConversation(
              id: UuidUtil.generateUuidV4(),
              userId: uid,
              title: titleText.length > 42
                  ? '${titleText.substring(0, 42)}...'
                  : titleText,
              appContext: 'customer',
              roleSnapshot: 'customer',
              createdAt: now,
              updatedAt: now,
              messages: migratedMsgs,
            ),
          );
          await saveConversations(list, userId: uid);
          await prefs.remove(legacyHistoryKey);
        }
      } catch (_) {}
    }

    if (uid != 'guest') {
      final remote = await _tryLoadRemote(uid);
      if (remote.isNotEmpty) {
        final merged = mergeConversations(list, remote);
        await saveConversations(merged, userId: uid);
        return merged;
      }
    }

    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  static Future<void> saveConversations(
    List<AiConversation> conversations, {
    String? userId,
  }) async {
    final uid = userId ?? resolveCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey(uid),
      jsonEncode(conversations.map((c) => c.toJson()).toList()),
    );
  }

  static Future<void> syncConversationRemote(AiConversation conv) async {
    if (conv.userId == 'guest' || !UuidUtil.isValidUuid(conv.id)) return;
    final sb = tryGetSupabaseClient();
    if (sb == null) return;
    try {
      await sb.from('ai_conversations').upsert({
        'conversation_id': conv.id,
        'user_id': conv.userId,
        'title': conv.title,
        'app_context': conv.appContext,
        'role_snapshot': conv.roleSnapshot,
        'is_deleted': conv.isDeleted,
        'deleted_at': conv.isDeleted ? DateTime.now().toIso8601String() : null,
        'updated_at': conv.updatedAt.toIso8601String(),
      });

      final msgRows = <Map<String, dynamic>>[];
      for (final m in conv.messages) {
        final msgId = (m['id'] != null && UuidUtil.isValidUuid(m['id']!))
            ? m['id']!
            : UuidUtil.generateUuidV4();
        m['id'] = msgId;
        dynamic timelineJson = const <dynamic>[];
        final rawTimeline = m['timeline'];
        if (rawTimeline != null && rawTimeline.isNotEmpty) {
          try {
            timelineJson = jsonDecode(rawTimeline);
          } catch (_) {}
        }
        msgRows.add({
          'message_id': msgId,
          'conversation_id': conv.id,
          'user_id': conv.userId,
          'role': m['role'] == 'user' ? 'user' : 'assistant',
          'content': m['content'] ?? '',
          'model_used': m['model'],
          'tool_timeline': timelineJson,
          'is_error': m['isError'] == 'true',
        });
      }
      if (msgRows.isNotEmpty) {
        await sb.from('ai_messages').upsert(msgRows, onConflict: 'message_id');
      }
    } catch (_) {
      // Local-first persistence remains intact when offline or pre-migration.
    }
  }

  static Future<List<AiConversation>> _tryLoadRemote(String uid) async {
    final sb = tryGetSupabaseClient();
    if (sb == null) return const [];
    try {
      final rows = await sb
          .from('ai_conversations')
          .select(
            'conversation_id, user_id, title, app_context, role_snapshot, is_deleted, created_at, updated_at',
          )
          .eq('user_id', uid)
          .order('updated_at', ascending: false)
          .limit(30);
      final result = <AiConversation>[];
      for (final row in rows) {
        final cid = row['conversation_id']?.toString() ?? '';
        if (cid.isEmpty) continue;
        final msgRows = await sb
            .from('ai_messages')
            .select(
              'message_id, role, content, model_used, tool_timeline, is_error, created_at',
            )
            .eq('conversation_id', cid)
            .order('created_at', ascending: true);
        final msgs = <Map<String, String>>[];
        for (final m in msgRows) {
          final rawTl = m['tool_timeline'];
          final encodedTl = (rawTl is List && rawTl.isNotEmpty)
              ? jsonEncode(rawTl)
              : null;
          msgs.add({
            if (m['message_id'] != null) 'id': m['message_id'].toString(),
            'role': m['role']?.toString() ?? 'assistant',
            'content': m['content']?.toString() ?? '',
            if (m['model_used'] != null) 'model': m['model_used'].toString(),
            'timeline': ?encodedTl,
            if (m['is_error'] == true) 'isError': 'true',
          });
        }
        result.add(
          AiConversation(
            id: cid,
            userId: uid,
            title: row['title']?.toString() ?? 'SKAVIA AI Chat',
            appContext: row['app_context']?.toString() ?? 'customer',
            roleSnapshot: row['role_snapshot']?.toString() ?? 'customer',
            isDeleted: row['is_deleted'] == true,
            createdAt:
                DateTime.tryParse(row['created_at']?.toString() ?? '') ??
                DateTime.now(),
            updatedAt:
                DateTime.tryParse(row['updated_at']?.toString() ?? '') ??
                DateTime.now(),
            messages: msgs,
          ),
        );
      }
      return result;
    } catch (_) {
      return const [];
    }
  }
}
