import 'package:supabase_flutter/supabase_flutter.dart';

/// An exception whose message is written for the person using the app.
class UserFacingException implements Exception {
  final String message;

  const UserFacingException(this.message);

  @override
  String toString() => message;
}

/// Turns an exception into something a customer can act on. Messages written
/// for people (our own checks, or errors raised on purpose by a database
/// function) are kept. Everything else becomes a general "try again".
String userErrorText(Object error) {
  if (error is UserFacingException) return error.message;
  if (error is StateError) return error.message;
  if (error is PostgrestException && error.code == 'P0001') {
    return error.message;
  }
  return 'Check your connection and try again.';
}
