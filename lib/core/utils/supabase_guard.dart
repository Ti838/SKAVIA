import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';

/// The signed-in person's id, or null when nobody is signed in.
///
/// Firebase holds the sign-in. `SupabaseClient.auth` must never be used: it
/// throws, because the client gets its token from Firebase.
String? currentAppUserId() {
  try {
    final uid = fb.FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) return uid;
  } catch (_) {}
  return null;
}

/// Safely returns [Supabase.instance.client] when initialized, or `null` in
/// offline/headless unit tests where `Supabase.initialize` has not been called.
///
/// Checking `Supabase.instance.isInitialized` directly throws an `AssertionError`
/// when uninitialized because the `Supabase.instance` getter itself asserts
/// initialization, so any probe must live inside a `try` block.
SupabaseClient? tryGetSupabaseClient() {
  try {
    final instance = Supabase.instance;
    if (!instance.isInitialized) return null;
    return instance.client;
  } catch (_) {
    return null;
  }
}
