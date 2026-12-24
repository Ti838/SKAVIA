# SKAVIA v1.0.2+3 — Artifact Inventory

**Source GitHub Actions Run:** `51408448365` (`https://github.com/Ti838/SKAVIA/actions/runs/51408448365`)  
**Git Commit:** `909c5880214e52c2e74f04b4b3f720ae7cc04feb`  
**Signing Certificate SHA-256:** `a6c6ad658e258775d27e56e280f75c61f707aa8c27de62274e3ebd0a6f0c02c1` (`CN=SKAVIA, OU=BITA STUDIO, O=SKAVIA, L=Dhaka, ST=Dhaka, C=BD`)

| Artifact | Filename | Version Name | Version Code | ABIs | Size (Bytes) | SHA-256 |
|---|---|---|---|---|---|---|
| Universal APK | `SKAVIA-Android-Universal.apk` | `1.0.2` | `3` | `arm64-v8a`, `armeabi-v7a`, `x86_64` | `74,201,020` | `b4dd0ecad52b83ddb754ddab0581b5426e2d9ac2be56451f0bc255097892295d` |
| ARM64 Split APK | `SKAVIA-Android-arm64-v8a.apk` | `1.0.2` | `2003` | `arm64-v8a` | `27,774,633` | `1c1491e8ab238e071fd1308c4a77c9905c8c932e02a32ef5e97df3faf247cb76` |
| ARM32 Split APK | `SKAVIA-Android-armeabi-v7a.apk` | `1.0.2` | `1003` | `armeabi-v7a` | `25,773,183` | `db8b72c318e034db79d09fce5eff873b3a49ad8d3223fa60033df44e14f701c4` |
| x86_64 Split APK | `SKAVIA-Android-x86_64.apk` | `1.0.2` | `4003` | `x86_64` | `29,389,479` | `2ff73303929dc5cd8a1a61dae9986fd25fedd813bf6f9c9d49b0944f07a2ac89` |
| Play Store AAB | `SKAVIA-Android-Release.aab` | `1.0.2` | `3` | Universal bundle | `71,445,535` | `655cd90efe482f9f79cc0021807a374306204794d265c7c52db596c5a3149a51` |

*(Local Windows Gradle build equivalents in `build/app/outputs/` also pass `apksigner verify` and `zipalign -c -P 16 4` with the identical signing certificate; CI artifacts above are stored here so their SHA-256 matches GitHub Release assets directly.)*