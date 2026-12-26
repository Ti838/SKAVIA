import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/config/app_config.dart';
import 'package:skavia/features/authentication/data/datasources/auth_remote_datasource.dart';

String _buildJwt(Map<String, dynamic> payload) {
  final header = base64Url
      .encode(utf8.encode('{"alg":"RS256","typ":"JWT"}'))
      .replaceAll('=', '');
  final body = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return '$header.$body.signature';
}

void main() {
  group('AuthRemoteDataSource.jwtHasAuthenticatedRole', () {
    test('returns true when role claim is authenticated', () {
      final jwt = _buildJwt({'sub': 'uid-123', 'role': 'authenticated'});
      expect(AuthRemoteDataSource.jwtHasAuthenticatedRole(jwt), isTrue);
    });

    test('returns false when role claim is missing or not authenticated', () {
      final missingRole = _buildJwt({'sub': 'uid-123', 'aud': 'skavia-113a3'});
      final anonRole = _buildJwt({'sub': 'uid-123', 'role': 'anon'});
      expect(
        AuthRemoteDataSource.jwtHasAuthenticatedRole(missingRole),
        isFalse,
      );
      expect(AuthRemoteDataSource.jwtHasAuthenticatedRole(anonRole), isFalse);
    });

    test('returns false for null, empty, or malformed JWT strings', () {
      expect(AuthRemoteDataSource.jwtHasAuthenticatedRole(null), isFalse);
      expect(AuthRemoteDataSource.jwtHasAuthenticatedRole(''), isFalse);
      expect(
        AuthRemoteDataSource.jwtHasAuthenticatedRole('not-a-jwt'),
        isFalse,
      );
      expect(
        AuthRemoteDataSource.jwtHasAuthenticatedRole('a.!!!invalid!!!.c'),
        isFalse,
      );
    });
  });

  test('AppConfig exposes firebaseSyncUrl under active Supabase origin', () {
    expect(
      AppConfig.firebaseSyncUrl,
      '${AppConfig.supabaseUrl}/functions/v1/sync-firebase-auth',
    );
  });
}
