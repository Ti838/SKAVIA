import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skavia/features/worker/data/datasources/worker_profile_remote_datasource.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('nothing in the app uses the login of the Supabase client', () {
    // The client gets its token from Firebase, so `client.auth` throws. On the
    // start screen that sent signed-in people back to the sign-in page.
    final use = RegExp(
      r'(client|[sS]upabase|sb|sbClient|_client|tryGetSupabaseClient\(\))\s*[!?]*\s*\.auth\b',
    );
    final found = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final line in file.readAsLinesSync())
            if (!line.trimLeft().startsWith('//') && use.hasMatch(line))
              '${file.path}: ${line.trim()}',
    ];
    expect(found, isEmpty);
  });

  test(
    'a saved worker profile loads with a client set up like the app',
    () async {
      final client = SupabaseClient(
        'https://example.supabase.co',
        'key',
        accessToken: () async => 'token',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'worker_profile_id': 'w1',
              'title': 'Phone repair',
              'worker_skills': <dynamic>[],
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          ),
        ),
      );
      expect(() => client.auth, throwsA(isA<AuthException>()));
      final profile = await WorkerProfileRemoteDataSource(supabase: client)
          .fetchWorkerProfile('u1');
      expect(profile?['title'], 'Phone repair');
    },
  );
}
