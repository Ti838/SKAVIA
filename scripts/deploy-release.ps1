# SKAVIA Android Release Build & Verification Script
# Usage: .\deploy-release.ps1
# Produces a signed release APK and outputs its SHA-256 checksum for GitHub Release / Super Admin Release Management.

$ErrorActionPreference = "Stop"
Set-Location (Resolve-Path "$PSScriptRoot\..")

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "   SKAVIA Android Release Build Check     " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

$pubspecContent = Get-Content "pubspec.yaml" -Raw
if ($pubspecContent -match "version:\s*([^\r\n]+)") {
    $currentVersion = $matches[1].Trim()
} else {
    throw "Could not read version from pubspec.yaml"
}

$webOrigin = if ($env:SKAVIA_WEB_ORIGIN) { $env:SKAVIA_WEB_ORIGIN.TrimEnd('/') } else { "https://skavia-bd.vercel.app" }

Write-Host "`n[1/3] Building release APK for version $currentVersion (origin: $webOrigin)..." -ForegroundColor Cyan
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define=SKAVIA_WEB_ORIGIN=$webOrigin
if ($LASTEXITCODE -ne 0) {
    throw "Flutter release build failed."
}

$apkSource = "build\app\outputs\flutter-apk\app-release.apk"
if (-not (Test-Path $apkSource)) {
    throw "Built APK not found at $apkSource"
}

$fileSizeBytes = (Get-Item $apkSource).Length
$apkSizeMB = [math]::Round(($fileSizeBytes / 1MB), 2)
$sha256 = (Get-FileHash -Path $apkSource -Algorithm SHA256).Hash.ToLower()

Write-Host "`n[2/3] Signed APK Metadata:" -ForegroundColor Green
Write-Host "   Path:    $apkSource"
Write-Host "   Version: $currentVersion"
Write-Host "   Size:    $apkSizeMB MB ($fileSizeBytes bytes)"
Write-Host "   SHA-256: $sha256"

Write-Host "`n[3/3] Next step:" -ForegroundColor Yellow
Write-Host "   Push tag v$($currentVersion.Split('+')[0]) to trigger .github/workflows/build-android-release.yml,"
Write-Host "   or upload $apkSource in Super Admin -> Releases (/releases) for certificate inspection and publication."
