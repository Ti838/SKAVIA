# Windows Desktop Support (`windows/`)

- **Runner Configuration:** Configured with `"SKAVIA"` window title (`windows/runner/main.cpp`), `"SKAVIA Workforce Platform"` version resource metadata (`windows/runner/Runner.rc`), and DPI-scaled `WM_GETMINMAXINFO` minimum window size (`480x600`) in `windows/runner/win32_window.cpp`.
- **Desktop Layout & Keyboard Support:** Adaptive `DashboardNavigationRail` renders above `760dp` (extended sidebar `>= 1120dp`), paired with `Ctrl+1..5` tab shortcuts in `main_scaffold_screen.dart` and `kIsWeb`-safe `NetworkConnectivityService`.
- **Build Machine Constraint (Verified via `flutter doctor -v`):** Visual Studio "Desktop development with C++" workload is **not installed** on the current Windows host (`[X] Visual Studio - develop Windows apps`), so compiled `.exe`/MSIX artifacts were **not** generated here and require building on a Windows machine with Visual Studio C++ Build Tools installed.
