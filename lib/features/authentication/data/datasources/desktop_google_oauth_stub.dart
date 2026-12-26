import 'desktop_google_oauth.dart';

Future<DesktopGoogleOAuthTokens?> performDesktopGoogleOAuth({
  required String webOrigin,
}) async {
  throw UnsupportedError(
    'Desktop loopback OAuth is only supported on IO desktop platforms.',
  );
}
