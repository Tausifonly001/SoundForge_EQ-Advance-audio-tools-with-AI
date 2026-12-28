# SoundForge EQ — Android App (`mobile-app/`)

Native Android system-wide audio DSP workstation built with **Flutter** and **Kotlin** (`DynamicsProcessing` API 28+, graceful fallback on API 26–27, target API 36, 16 KB page-size aligned).

For full documentation, downloads, Privacy Policy, and screenshots, see the root [README.md](../README.md) and [live website](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/).

## Development & Tests

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Official signed release APKs are built and verified automatically by [`.github/workflows/android-release.yml`](../.github/workflows/android-release.yml).
