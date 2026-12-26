# Desktop and iOS

| System | Workflow | Files | Status |
| --- | --- | --- | --- |
| Windows 10 and 11, 64-bit | `release-windows.yml` | `SKAVIA-Windows-x64-Setup.exe`, `SKAVIA-Windows-x64.zip` | Released |
| Linux, 64-bit | `release-linux.yml` | `SKAVIA-Linux-x64.deb`, `SKAVIA-Linux-x64.tar.gz` | Released |
| macOS | `release-macos.yml` | `SKAVIA-macOS-Universal.dmg`, `SKAVIA-macOS-Universal.zip` | Builds, not signed or released |
| iPhone and iPad | `release-ios.yml` | `SKAVIA-iOS-Unsigned-Validation.zip` | Test build only |

- The Windows installer is not signed with a paid certificate, so Windows may show a warning on first start.
- Installing on an iPhone needs a paid Apple Developer account. Until then the workflow only proves that the app compiles.
- Desktop versions are published in the portal under **App releases → Review & Publish**.
- Google sign-in on a computer opens the browser and returns to the app.
