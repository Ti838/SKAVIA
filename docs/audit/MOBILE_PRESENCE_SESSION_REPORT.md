# SKAVIA — Mobile Presence & Session Report

**Date:** 2026-12-23

- **Session Lifecycle (`SessionLifecycleService`):** Explicit states (`initializing`, `unauthenticated`, `authenticated`, `refreshing`, `temporarilyOffline`, `sessionExpired`, `sessionRevoked`, `authenticationError`), single-flight `Completer<String?>` mutex, `NetworkConnectivityService.stateStream` offline awareness.
- **Multi-Device Presence (`PresenceService`):** Persistent per-device `deviceId`, 35s foreground heartbeat, 90s stale-session expiry, `AppLifecycleState` (`resumed`/`paused`/`detached`) + `clearOnLogout()`, reference-counted Realtime `watchUserPresence` / `unwatchUserPresence` with `getCachedPresence` replay, and privacy toggles (`Show Online Status`, `Show Last Seen Timestamp`) in `PrivacyControlsCard`.
