import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../network/network_connectivity_service.dart';

/// Explicit authentication & session lifecycle states for SKAVIA mobile.
enum SessionLifecycleState {
  initializing,
  unauthenticated,
  authenticated,
  refreshing,
  temporarilyOffline,
  sessionExpired,
  sessionRevoked,
  authenticationError,
}

/// Coordinates Firebase Auth session state, single-flight token refreshes,
/// and offline resilience so concurrent API calls never race or cause
/// spurious logouts during temporary network drops.
class SessionLifecycleService {
  SessionLifecycleService._internal();
  static final SessionLifecycleService instance =
      SessionLifecycleService._internal();

  final ValueNotifier<SessionLifecycleState> stateNotifier =
      ValueNotifier<SessionLifecycleState>(SessionLifecycleState.initializing);

  Completer<String?>? _activeRefresh;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<NetworkQualityState>? _connectivitySub;
  bool _started = false;

  SessionLifecycleState get state => stateNotifier.value;

  void startListening() {
    if (_started) return;
    _started = true;

    try {
      _authSub = FirebaseAuth.instance.idTokenChanges().listen(
        (user) {
          if (user == null) {
            if (stateNotifier.value != SessionLifecycleState.sessionRevoked) {
              stateNotifier.value = SessionLifecycleState.unauthenticated;
            }
          } else {
            if ((NetworkConnectivityService.instance.currentState ==
                NetworkQualityState.offline)) {
              stateNotifier.value = SessionLifecycleState.temporarilyOffline;
            } else {
              stateNotifier.value = SessionLifecycleState.authenticated;
            }
          }
        },
        onError: (_) {
          stateNotifier.value = SessionLifecycleState.authenticationError;
        },
      );
    } catch (e) {
      debugPrint('[SessionLifecycleService] Firebase listener notice: $e');
    }

    _connectivitySub = NetworkConnectivityService.instance.stateStream.listen((
      netState,
    ) {
      final isOffline = netState == NetworkQualityState.offline;
      User? current;
      try {
        current = FirebaseAuth.instance.currentUser;
      } catch (_) {
        current = null;
      }
      if (current == null) return;
      if (isOffline) {
        stateNotifier.value = SessionLifecycleState.temporarilyOffline;
      } else {
        stateNotifier.value = SessionLifecycleState.authenticated;
      }
    });
  }

  /// Single-flight ID token provider for Supabase & edge function requests.
  /// Ensures concurrent callers share a single refresh operation and never
  /// falsely sign out during temporary offline periods.
  Future<String?> getValidAccessToken({bool forceRefresh = false}) async {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      user = null;
    }
    if (user == null) {
      stateNotifier.value = SessionLifecycleState.unauthenticated;
      return null;
    }

    if (!forceRefresh && _activeRefresh == null) {
      try {
        final token = await user.getIdToken(false);
        if (token != null && token.isNotEmpty) {
          stateNotifier.value =
              (NetworkConnectivityService.instance.currentState ==
                  NetworkQualityState.offline)
              ? SessionLifecycleState.temporarilyOffline
              : SessionLifecycleState.authenticated;
          return token;
        }
      } catch (e) {
        if ((NetworkConnectivityService.instance.currentState ==
            NetworkQualityState.offline)) {
          stateNotifier.value = SessionLifecycleState.temporarilyOffline;
          return null;
        }
      }
    }

    if (_activeRefresh != null) {
      return _activeRefresh!.future;
    }

    final completer = Completer<String?>();
    _activeRefresh = completer;
    stateNotifier.value = SessionLifecycleState.refreshing;

    try {
      final token = await user
          .getIdToken(true)
          .timeout(const Duration(seconds: 10));
      if (token != null && token.isNotEmpty) {
        stateNotifier.value = SessionLifecycleState.authenticated;
        completer.complete(token);
      } else {
        stateNotifier.value = SessionLifecycleState.sessionExpired;
        completer.complete(null);
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-disabled' ||
          e.code == 'user-token-expired' ||
          e.code == 'invalid-user-token') {
        stateNotifier.value = SessionLifecycleState.sessionRevoked;
      } else if ((NetworkConnectivityService.instance.currentState ==
              NetworkQualityState.offline) ||
          e.code == 'network-request-failed') {
        stateNotifier.value = SessionLifecycleState.temporarilyOffline;
      } else {
        stateNotifier.value = SessionLifecycleState.authenticationError;
      }
      completer.complete(null);
    } catch (_) {
      stateNotifier.value =
          (NetworkConnectivityService.instance.currentState ==
              NetworkQualityState.offline)
          ? SessionLifecycleState.temporarilyOffline
          : SessionLifecycleState.sessionExpired;
      completer.complete(null);
    } finally {
      _activeRefresh = null;
    }

    return completer.future;
  }

  void markUnauthenticated() {
    stateNotifier.value = SessionLifecycleState.unauthenticated;
  }

  Future<void> dispose() async {
    await _authSub?.cancel();
    await _connectivitySub?.cancel();
    _authSub = null;
    _connectivitySub = null;
    _started = false;
  }
}
