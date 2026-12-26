# SoundForge EQ — Mobile Studio & 32-Bit Web DSP + BYOK AI Chatbot

> **Copyright © 2026 [Tausifonly001](https://github.com/Tausifonly001) — All Rights Reserved.**  
> This repository is **Proprietary Source-Visible**. See [LICENSE](LICENSE) for full terms.

**SoundForge EQ** is a dual-platform studio-grade audio DSP workstation spanning a **native Android system-wide DSP engine (Flutter + Kotlin)** and an **independent 32-bit floating-point Web Audio DSP studio (`frontend/`)**, powered by a **zero-backend BYOK OpenAI-compatible AI Sound Tuner Chatbot**.

---

## Download Android APK (Automated GitHub Releases)

[![Download Latest SoundForge EQ APK](https://img.shields.io/badge/Download-Latest%20SoundForge--EQ.apk-22d3ee?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases/latest/download/SoundForge-EQ.apk)

- **Latest Release (Auto-Built):** [Download `SoundForge-EQ.apk`](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases/latest/download/SoundForge-EQ.apk) • [All Releases & `SHA256SUMS.txt`](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases)
- **Automated CI/CD:** [`.github/workflows/android-release.yml`](.github/workflows/android-release.yml) automatically runs `flutter analyze`, `flutter test`, builds the release APK, verifies its signature, generates `SHA256SUMS.txt`, and publishes it to GitHub Releases on pushes to `main` (touching `mobile-app/**`) and on `v*` version tags.
- **Minimum Android:** Android 8.0 Oreo+ (`API 26+`, full `DynamicsProcessing` DSP on Android 9+ / `API 28+`)
- **Install Steps:** Tap the download button above → open `SoundForge-EQ.apk` on your phone → allow *"Install unknown apps"* if prompted → verify integrity against `SHA256SUMS.txt` on the release page.
- **Signing Note:** Production release signing uses GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`). Each release page states clearly whether that build is release-signed or debug-signed.

---

## Core Architecture

### 1. Android System-Wide DSP Studio (`mobile-app/`)
- **Android Hardware DSP Pipeline (`SoundForgeService.kt`, Kotlin):**
  - `DynamicsProcessing` (API 28+) multi-stage `PreEQ`, `3-Band MBC` (Multiband Compressor with adjustable crossovers), `PostEQ` headphone correction layer, `Limiter`, and `InputGain` with graceful `Equalizer + LoudnessEnhancer + Virtualizer` fallback on older hardware.
  - Per-app session attachment (`AudioManager.AudioPlaybackCallback`), optional Legacy Session `0` global mode, Quick Settings Tile, and Bluetooth/Wired/Speaker automatic route & device switching.
- **Flutter Studio Console (`lib/main.dart`, `dsp_engine.dart`):**
  - `7-Band`, `10-Band`, `12-Band`, and `Custom (up to 35 bands)` consoles + independent Left/Right channel editing.
  - Dual-Stage `PostEQ` layer + built-in offline AutoEQ catalog (`autoeq_catalog.dart`).
  - Guided Left/Right **Ear Calibration Wizard** (pure-tone audiogram generator) & Diagnostics signal generator (`Pink Noise`, `Sine`, `20Hz–20kHz Sweep`, `Polarity Check`).
  - 25-step **Undo/Redo** history & **Studio Themes** (`Cyan-Slate`, `AMOLED`, `Daylight Studio`).
  - Full `.soundforge.json` backup/restore (explicitly excludes stored AI API keys).

### 2. Web 32-Bit DSP Studio (`frontend/`)
- **Independent 32-Bit Web Audio Engine (`assets/js/audioEngine.js` & `visualizer.js`):**
  - Up to **35 parametric bands**, `7 / 10 / 12 / 31-Band ISO / Custom` console modes, drag-and-drop canvas curve + FFT spectrum + oscilloscope.
  - **Dual-Stage `PostEQ`** headphone correction stack + **Offline AutoEQ Headphone Finder** (`autoeqCatalog.js`).
  - **3-Band Multiband Compressor** (Low/Mid/High `BiquadFilterNode` crossover split + independent `DynamicsCompressorNode` stages), **Sub-Bass Shelf (`-24..+24 dB`)**, **Sub-Rumble High-Pass Guard**, `4x Oversampled` tube warmth, Bauer headphone crossfeed, spatial ambience reverb, A/B snapshots, Auto-Preamp headroom calculation, and 25-step Undo/Redo.
  - **Guided L/R Ear Calibration Wizard**, **Offline Browser Presets** (works with zero backend), `.soundforge.json` Studio Backup/Restore, and optional PHP/MySQL Cloud Preset Sync (`frontend/api/`).

### 3. Zero-Backend BYOK AI Sound Tuner Chatbot
- **Mobile (`ai_chat_screen.dart` / `ai_sound_tuner.dart`) & Web (`aiChatbot.js`):**
  - **Bring Your Own Key (BYOK)**: Users pick a provider (`OpenRouter`, `Groq`, `Google Gemini`, `OpenCode / Zen`, or `Custom OpenAI-Compatible`), paste their own API key, and tune sound naturally in **Hinglish or English**.
  - **Auto-Model Self-Healing**: Automatically discovers `/models` and falls back across vetted free/pro models if a provider deprecates or rate-limits a model.
  - **Multi-Turn Conversation Memory & History**: Remembers conversational context (`16`-message window + automatic session digest), persists saved chat threads locally, and supports follow-up refinements (*"thoda aur sub-bass aur soundstage wide karo"*).
  - **Strict Secret Isolation**: Mobile stores API keys in **AndroidKeyStore AES-256-GCM encrypted preferences** (`MainActivity.kt`); Web stores keys strictly in local browser storage and strips keys from all `.soundforge.json` exports.

---

## Quick Start

### Web Studio (Zero Backend Required for DSP + AI)
1. Serve `frontend/` statically or via XAMPP/Apache (`http://localhost/projects/SoundForge%20AI/frontend/index.php`).
2. Load local audio files (`MP3/WAV/FLAC/OGG/M4A`), CORS audio streams, Live Mic input, or built-in Test Signals.
3. Open **AI Tuner -> Provider & Key**, choose OpenRouter / Groq / Gemini / OpenCode, paste your API key, and chat to tune live DSP.
4. *(Optional)* To enable multi-device MySQL Cloud Presets, import `setup.sql` into MySQL/MariaDB and configure `frontend/api/db_connect.php`.

### Android Studio App
1. Install Flutter SDK (`>= 3.x`) and Android SDK (`minSdk = 26`).
2. ```bash
   cd mobile-app
   flutter pub get
   flutter test
   flutter build apk --release
   ```

---

## Copyright & License

**Copyright © 2026 Tausifonly001. All Rights Reserved.**

This project is released as **Proprietary Source-Visible Software** under [LICENSE](LICENSE).  
Public viewing for educational review and portfolio inspection is welcomed; copying, rebranding, redistributing, or commercial publishing without explicit written permission from **Tausifonly001** is strictly prohibited.
