# iOS Release Procedure

## Current status

The Flutter iOS project is present, but no iOS GitHub Actions release workflow, signing configuration, Xcode archive, TestFlight upload or App Store approval was verified in this checkout. Source presence does not establish a store-ready iOS build.

## Release gates

1. Confirm production Bundle ID, Apple Developer team, account ownership, signing certificate, provisioning profile and App Store Connect record.
2. Build and archive on a supported macOS/Xcode toolchain; resolve CocoaPods and signing errors.
3. Review permission prompts, privacy manifest/required-reason APIs, App Privacy answers, age rating, support/privacy URLs and account deletion.
4. Test sign-in, messaging/push, media permissions, approved payment flow, account recovery and App Lock on supported iPhone/iPad devices and OS versions.
5. Upload to TestFlight, collect tester evidence, fix crash/accessibility issues, submit App Review and record approval/phased rollout controls.
6. Preserve Bundle ID and signing continuity for updates.

The SKAVIA App Lock adds an NSFaceIDUsageDescription string and delegates biometric/device-passcode prompts to the OS. It still needs an iOS build and physical-device verification.
