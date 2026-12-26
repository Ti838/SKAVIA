# Building

The version is set in `pubspec.yaml` as `X.Y.Z+BUILD`. The build number must go up with every release.

## Android

```powershell
flutter build apk --release                     # one APK for all phones
flutter build apk --release --split-per-abi     # one APK per processor type
flutter build appbundle --release               # AAB for Google Play
```

A release build stops if signing is not configured. See [signing](android-release.md#signing). For a quick local build use `flutter build apk --debug`.

| Setting | Value |
| --- | --- |
| Application ID | `com.example.skavia` |
| Oldest Android | 7.0 (API 24) |
| Target | Android 16 (API 36) |
| Java | 17 |
| Code shrinking | On |

Do not change the application ID or the signing key. Android would treat the result as a different app, and people could not update.

## Desktop

```powershell
flutter build windows --release
flutter build linux --release
flutter build macos --release
```

Each must be built on its own system. The release workflows do this.

## Website and portals

```powershell
cd admin-web
npm ci
npm run build
npm run start
```
