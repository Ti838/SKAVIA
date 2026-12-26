import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:url_launcher/url_launcher.dart';

import 'desktop_google_oauth.dart';

String _generateNonce() {
  const chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-';
  final rng = Random.secure();
  return List.generate(32, (_) => chars[rng.nextInt(chars.length)]).join();
}

Future<DesktopGoogleOAuthTokens?> performDesktopGoogleOAuth({
  required String webOrigin,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final state = _generateNonce();
  final completer = Completer<DesktopGoogleOAuthTokens?>();

  try {
    server.listen((HttpRequest request) async {
      try {
        if (request.uri.path != '/callback') {
          request.response
            ..statusCode = HttpStatus.notFound
            ..write('Not Found');
          await request.response.close();
          return;
        }

        final reqState = request.uri.queryParameters['state'];
        final idToken = request.uri.queryParameters['id_token'];
        final accessToken = request.uri.queryParameters['access_token'];

        if (reqState != state ||
            ((idToken == null || idToken.isEmpty) &&
                (accessToken == null || accessToken.isEmpty))) {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType.html
            ..write(
              '<!doctype html><html><body style="font-family:system-ui;padding:40px;text-align:center"><h2>Authentication Invalid or Cancelled</h2><p>Please return to SKAVIA Desktop and try again.</p></body></html>',
            );
          await request.response.close();
          if (!completer.isCompleted) completer.complete(null);
          return;
        }

        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..write(
            '<!doctype html><html><body style="font-family:system-ui;padding:48px;text-align:center;background:#f8fafc;color:#0f172a"><h2>SKAVIA Sign-In Complete</h2><p>Your Google account is connected. You can close this tab and return to the SKAVIA Desktop app.</p></body></html>',
          );
        await request.response.close();

        if (!completer.isCompleted) {
          completer.complete(
            DesktopGoogleOAuthTokens(
              idToken: idToken,
              accessToken: accessToken,
            ),
          );
        }
      } catch (_) {
        if (!completer.isCompleted) completer.complete(null);
      }
    });

    final cleanOrigin = webOrigin.replaceAll(RegExp(r'/+$'), '');
    final authUrl = Uri.parse(
      '$cleanOrigin/desktop-auth?port=${server.port}&state=${Uri.encodeQueryComponent(state)}',
    );
    final launched = await launchUrl(
      authUrl,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw StateError('Could not launch browser for Google Sign-In.');
    }

    return await completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => null,
    );
  } finally {
    await server.close(force: true);
  }
}
