# SKAVIA — Desktop (Windows, Linux, macOS), iOS & Beta Channel Release Guide

**App Version:** `1.0.1+2` (`versionName: 1.0.1`, `versionCode: 2`)  
**Policy:** Zero-Budget (free GitHub Actions runners `windows-latest`, `ubuntu-latest`, `macos-latest` + SKAVIA Super Admin `/releases`).

---

## 1. Supported Platforms & Artifacts

| Platform | Workflow | Output Artifacts | Local Workstation Status |
|---|---|---|---|
| **Windows x64 Desktop** | `.github/workflows/release-windows.yml` | `SKAVIA-Windows-x64-Setup.exe` (Inno Setup 6), `SKAVIA-Windows-x64.zip`, `.sha256`, `release-metadata.json` | Requires `windows-latest` runner (Visual Studio C++ workload not installed locally). |
| **Linux x64 Desktop** | `.github/workflows/release-linux.yml` | `SKAVIA-Linux-x64.deb` (Debian/Ubuntu), `SKAVIA-Linux-x64.tar.gz`, `.sha256`, `release-metadata.json` | Built cleanly on `ubuntu-latest` GitHub Actions runner. |
| **macOS Universal Desktop** | `.github/workflows/release-macos.yml` | `SKAVIA-macOS-Universal.dmg`, `SKAVIA-macOS-Universal.zip`, `checksums-sha256.txt` | Built on `macos-latest` runner (requires macOS). |
| **iOS** | `.github/workflows/release-ios.yml` | `SKAVIA-iOS-Unsigned-Validation.zip` (free) or `SKAVIA-iOS-Signed.ipa` (requires paid Apple Developer certs) | Blocked locally (Windows host; no Apple Developer membership). |
| **Android Universal + Split** | `.github/workflows/build-android-release.yml` | `SKAVIA-Android-Universal.apk`, `arm64-v8a`, `armeabi-v7a`, `x86_64`, `SKAVIA-Android-Release.aab` | **Built & verified locally** (`74,201,170` B APK, `71,485,994` B AAB). |

---

## 2. Beta & Internal Channel Releases (`beta` / `internal` / `stable`)
1. Open **GitHub → Actions** and choose the target workflow (`Windows`, `Linux`, or `Android`).
2. Click **Run workflow**, select `channel`:
   - `stable` → tag `v1.0.1` (`prerelease: false`)
   - `beta` → tag `v1.0.1-beta.2` (`prerelease: true`)
   - `internal` → tag `v1.0.1-internal.2` (`prerelease: true`)
3. Keep `publish_github_release: false` to download and inspect the Actions artifacts + SHA-256 first, or set `publish_github_release: true` to create the GitHub Release asset URLs.
4. Log in to **SKAVIA Super Admin (`/login` → `/releases`)**, select the matching platform (`android`, `windows`, `linux`, or `macos`) and channel (`stable`, `beta`, `internal`), paste the permanent release URL & SHA-256 checksum, and click **Approve & Publish**.
5. Published releases appear automatically on `https://skavia-bd.vercel.app/download` with OS/architecture auto-detection and SHA-256 verification.