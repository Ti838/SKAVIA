# SKAVIA — Mobile Authentication & Session Report

**Date:** 2026-12-23
**Implementation:** [session_lifecycle_service.dart](file:///d:/SKAVIA/lib/core/services/session_lifecycle_service.dart), [bootstrap.dart](file:///d:/SKAVIA/lib/app/bootstrap.dart), [main_scaffold_screen.dart](file:///d:/SKAVIA/lib/features/navigation/presentation/screens/main_scaffold_screen.dart)

## Root Causes & Fixes
1. **Concurrent Token Refresh Races:** Multiple Supabase/Edge Function calls during token expiry could concurrently call `getIdToken()`. Added `SessionLifecycleService` with a single-flight `Completer<String?>` mutex (`getValidAccessToken`) so concurrent callers share one refresh.
2. **Explicit Lifecycle State Machine:** Added `SessionLifecycleState` (`initializing`, `unauthenticated`, `authenticated`, `refreshing`, `temporarilyOffline`, `sessionExpired`, `sessionRevoked`, `authenticationError`) integrated with `NetworkConnectivityService` so temporary network drops enter `temporarilyOffline` instead of logging users out.
3. **Cold-Start Restoration:** `AppBootstrap.init()` awaits `FirebaseAuth.instance.authStateChanges().first` (8s timeout) and `restoreDesktopSessionIfAvailable()` before Supabase initialization and claim bootstrap.
