# YourTaich (Flutter shell)

This directory contains the Android/Flutter shell of YourTaich: onboarding, the
runtime installer and launcher (Kotlin + PRoot), settings, file/workspace import
and the full-screen WebView that hosts the bundled LearnHarness server.

For features, screenshots, downloads, architecture and licensing, see the
[root README](../README.md).

## Build

```powershell
flutter pub get
flutter build apk --release --target-platform android-arm64
```

The APK expects the arm64 runtime assets under
`android/app/src/main/assets/runtime/`; generate them with
`python -I ../scripts/build-runtime.py` first. The runtime archive and the
`jniLibs/` PRoot binaries are not stored in git.
