# Piks

Self-hosted private photo & video library — native **iOS** and **Android** clients in one repo.

| Platform | Path | CI |
|----------|------|----|
| Android (Kotlin + Jetpack Compose) | [`android/`](./android) | [Build Piks Android](./.github/workflows/android-ci.yml) |
| iOS (Swift + SwiftUI) | [`ios/`](./ios) | [Build Piks iOS](./.github/workflows/ios-ci.yml) |

The backend lives in a separate private repository.

## Versioning

Each client keeps its own `version.properties` under `android/` and `ios/`. Bump and commit the platform you are releasing; tag the monorepo with `v*` (for example `v0.1.57`) to publish GitHub Release artifacts from CI.

## GitHub Actions secrets

Copy these repository secrets into **Settings → Secrets and variables → Actions** on this repo (values cannot be migrated automatically from `piks-android` / `piks-ios`):

**Android**

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

**iOS / TestFlight**

- `APPLE_TEAM_ID`
- `APPLE_DIST_CERT_P12_BASE64`
- `APPLE_DIST_CERT_PASSWORD`
- `APPLE_APP_PROFILE_BASE64`
- `APPLE_SHARE_EXT_PROFILE_BASE64`
- `APPLE_BUNDLE_ID`
- `APPLE_APP_GROUP`
- `ASC_API_KEY_ID`
- `ASC_API_ISSUER_ID`
- `ASC_API_KEY_P8_BASE64`
