import 'desktop_google_oauth_stub.dart'
    if (dart.library.io) 'desktop_google_oauth_io.dart'
    as impl;

class DesktopGoogleOAuthTokens {
  final String? idToken;
  final String? accessToken;

  const DesktopGoogleOAuthTokens({this.idToken, this.accessToken});
}

Future<DesktopGoogleOAuthTokens?> performDesktopGoogleOAuth({
  required String webOrigin,
}) {
  return impl.performDesktopGoogleOAuth(webOrigin: webOrigin);
}
