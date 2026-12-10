import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/supabase_guard.dart';
import '../../../core/utils/uuid_util.dart';

/// Reads effective, counsel-published policy versions and records user consent.
/// Policy text is deliberately never bundled into the app.
class LegalConsentService {
  static const requiredPolicyCodes = <String>{
    'SKV-LEGAL-TERMS',
    'SKV-LEGAL-PRIVACY',
  };

  SupabaseClient? get _client => tryGetSupabaseClient();

  Future<List<Map<String, dynamic>>> getCurrentRequiredPolicies({
    required String languageCode,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Legal policy service is unavailable.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await client
        .from('legal_policy_documents')
        .select(
          'policy_document_id, policy_code, version, language_code, title, summary, body_markdown, content_sha256, effective_at, expires_at',
        )
        .eq('status', 'Published')
        .inFilter('policy_code', requiredPolicyCodes.toList())
        .inFilter('audience', ['all', 'customer'])
        .lte('effective_at', now)
        .or('expires_at.is.null,expires_at.gt.$now')
        .order('effective_at', ascending: false);

    final policies = List<Map<String, dynamic>>.from(rows);
    final selected = <String, Map<String, dynamic>>{};
    for (final code in requiredPolicyCodes) {
      final matches = policies
          .where((row) => row['policy_code'] == code)
          .toList();
      final preferred = matches
          .where((row) => row['language_code'] == languageCode)
          .firstOrNull;
      final fallback = matches
          .where((row) => row['language_code'] == 'en')
          .firstOrNull;
      final policy = preferred ?? fallback;
      if (policy != null) selected[code] = policy;
    }
    if (selected.length != requiredPolicyCodes.length) {
      throw StateError(
        'Current Terms and Privacy Policy are not available yet.',
      );
    }
    return [selected['SKV-LEGAL-TERMS']!, selected['SKV-LEGAL-PRIVACY']!];
  }

  Future<void> recordAcceptance(List<Map<String, dynamic>> policies) async {
    final client = _client;
    if (client == null) {
      throw StateError('Legal policy service is unavailable.');
    }
    final package = await PackageInfo.fromPlatform();
    for (final policy in policies) {
      final prior = await client
          .from('policy_consent_events')
          .select('event_type, content_sha256')
          .eq('policy_document_id', policy['policy_document_id'] as String)
          .order('created_at', ascending: false)
          .limit(1);
      if (prior.isNotEmpty &&
          prior.first['event_type'] == 'Accepted' &&
          prior.first['content_sha256'] == policy['content_sha256']) {
        continue;
      }
      final result = await client.rpc(
        'record_policy_consent',
        params: {
          'p_policy_document_id': policy['policy_document_id'],
          'p_event_type': 'Accepted',
          'p_consent_source': 'mobile',
          'p_app_version': '${package.version}+${package.buildNumber}',
          'p_idempotency_key': UuidUtil.generateUuidV4(),
        },
      );
      if (result is! Map || result['success'] != true) {
        throw StateError(
          result is Map
              ? (result['error']?.toString() ?? 'Policy consent failed.')
              : 'Policy consent failed.',
        );
      }
    }
  }

  Future<List<Map<String, dynamic>>> getConsentHistory() async {
    final client = _client;
    if (client == null) {
      throw StateError('Legal policy service is unavailable.');
    }
    final result = await client.rpc('get_my_policy_consent_history');
    if (result is! List) {
      throw StateError('Could not load your policy consent history.');
    }
    return result
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
