# SKAVIA — Mobile Theme & Map Report

**Date:** 2026-12-23
- **Theme System (`AppThemeService`):** Supports `ThemeMode.system`, `ThemeMode.light`, and `ThemeMode.dark` persisted in `SharedPreferences` (`skavia_theme_mode`) and restored during `AppBootstrap.init()`. All widget suites test 320dp + 2.0x text scale in both Light and Dark themes.
- **Map & Location (`LocationService`, `SkaviaMapTiles`):** Uses `geolocator` GPS with permission check + IP fallback, Haversine distance calculation, Nominatim forward/reverse geocoding, and theme-aware raster map tiles. Physical GPS/permission flows remain **NOT TESTED** on real hardware.
