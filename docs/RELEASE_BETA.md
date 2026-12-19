# PaceKeong MVP 1.0 — Android Beta Build & Testing Guide

This guide explains how to build a local Android APK for yourself and friends without committing any secrets to the public GitHub repository.

## 1. Prerequisites

- Flutter `3.44.6` (matching CI in `.github/workflows/ci.yml`)
- Android SDK & Java 17 installed locally
- Local `.env` file at repository root (`C:\PaceKeong\.env`, gitignored) containing:
  ```env
  SUPABASE_URL=https://<your-project-ref>.supabase.co
  SUPABASE_PUBLISHABLE_KEY=<your-supabase-publishable-key>
  ```
- Supabase Edge Functions deployed and active:
  - `intervals-connect`
  - `intervals-sync`
  - `intervals-push-workout`
- Server secret `INTERVALS_ENCRYPTION_KEY` configured in Supabase Dashboard (Edge Functions → Secrets).

## 2. Optional Android Release Keystore (Recommended Before Sharing Widely)

By default, `mobile/android/app/build.gradle.kts` falls back to debug signing when `mobile/android/key.properties` is absent so CI and local tests always work. For persistent app updates across beta installs without uninstalling, generate a local release keystore (already gitignored):

```powershell
cd C:\PaceKeong\mobile\android
keytool -genkey -v -keystore pacekeong-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias pacekeong
```

Create a local gitignored file `mobile/android/key.properties`:

```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=pacekeong
storeFile=pacekeong-release.jks
```

> Never commit `key.properties`, `*.jks`, `*.keystore`, or `.env`. All are blocked by `.gitignore` and CI's Public Repo Secret Guard.

## 3. Build the Android Beta APK

```powershell
cd C:\PaceKeong\mobile
flutter build apk --release --dart-define-from-file=../.env
```

Output artifact (gitignored in `mobile/build/`):
- `mobile/build/app/outputs/flutter-apk/app-release.apk`

## 4. End-to-End Huawei Watch Fit 5 Verification Checklist

Each beta tester (you and your friends) gets their own isolated multi-user account enforced by Supabase Row Level Security (`auth.uid()`):

1. **Auth & Onboarding (`A1` → `A2`)**: Sign up / Sign in, set target race (e.g. Half Marathon `21.1K`) and HR zones.
2. **Huawei Watch Connection (`B6` / `M5`)**: Link **Huawei Health → Intervals.icu** (free), then enter your Intervals.icu `Athlete ID` and `Personal API Key` in PaceKeong Profile (encrypted server-side with AES-256-GCM).
3. **Shoe Rotation (`B4` / `M2`)**: Add your running shoes (including prior `Initial KM`) and mark one pair as **★ Default Shoe**.
4. **Watch Auto-Sync (`B1` / `B3`)**: Re-open the app or pull-to-refresh to import runs, walks, strength sessions, and TruSense wellness logs (`Sleep`, `RHR`, `HRV`, `VO2Max`, `CTL/ATL/TSB`).
5. **Per-Run Polish (`C1` / `M1` / `M3`)**: Tap any synced run to verify GPS polyline map (or Indoor Splits fallback), HR zones, per-km splits, swap shoe if you wore a different pair, and log RPE / feel / location.
6. **Run Share Studio (`C3` / `C4` / `M6`)**: Customize photo overlay or switch to **PNG Sticker (Alpha PNG)** and share directly to Instagram Stories or WhatsApp.
7. **Adaptive Plan & Push to Watch (`B2` / `C2` / `C5` / `C6`)**: Generate a 4-week rolling block, review Race Strategy & Fueling, and tap **Send to Huawei Watch Fit 5** on a running session (then open *Huawei Health → Exercise → Courses* to start on the watch).
