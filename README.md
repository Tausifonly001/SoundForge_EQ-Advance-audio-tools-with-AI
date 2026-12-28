<div align="center">
  <img src="launch/assets/readme-hero-banner-1280x480.png" alt="SoundForge EQ — Studio-Grade Android DSP, AutoEQ, Gaming Mode & BYOK AI" width="100%" />

  <br/><br/>

  [![Website & Live Web Studio](https://img.shields.io/badge/Website-Live%20Web%20DSP%20Studio-2dd4bf?style=for-the-badge)](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/)
  [![Download Latest arm64 APK](https://img.shields.io/badge/Download-arm64--v8a%20APK%20(17%20MB)-38bdf8?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases/latest/download/SoundForge-EQ-arm64-v8a.apk)
  [![Live on itch.io](https://img.shields.io/badge/itch.io-Download%20Free-fa5c5c?style=for-the-badge&logo=itchdotio&logoColor=white)](https://tausifonly001.itch.io/soundforge-eq)
  [![Privacy Policy](https://img.shields.io/badge/Privacy-Zero%20Ads%20%E2%80%A2%20Zero%20Trackers-34d399?style=for-the-badge)](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/privacy-policy.html)

  <p>
    <strong>Copyright © 2026 <a href="https://github.com/Tausifonly001">Tausifonly001</a> — All Rights Reserved.</strong><br/>
    Proprietary Source-Visible Software • See <a href="LICENSE">LICENSE</a> for full terms.
  </p>
</div>

**SoundForge EQ** is a free, ad-free, tracker-free audio DSP workstation spanning a **native Android system-wide DSP engine (Flutter + Kotlin)** and an **independent 32-bit Web Audio DSP studio (`frontend/`)**, powered by an optional **zero-backend BYOK OpenAI-compatible AI Sound Tuner** (English & Hinglish).

## Real Device Screenshots

<p align="center">
  <img src="https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/assets/screenshots/06-eq-active.png" alt="Active 10-Band EQ Console" width="22%" />
  &nbsp;
  <img src="https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/assets/screenshots/03-dynamics-mbc.png" alt="Limiter & 3-Band Multiband Compressor" width="22%" />
  &nbsp;
  <img src="https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/assets/screenshots/05-presets-autoeq.png" alt="30 Offline AutoEQ Profiles" width="22%" />
  &nbsp;
  <img src="https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/assets/screenshots/07-gaming-mode.png" alt="Low-Latency Gaming Mode" width="22%" />
</p>
<p align="center"><sub>Captured directly on a physical Android device (Xiaomi <code>2412DPC0AI</code>, Android 17 / API 37).</sub></p>

---

## Download & Live Links

- **Official Website & Privacy Policy:** [https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/)
- **Try Live 32-Bit Web DSP Studio:** [https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/studio/](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/studio/)
- **Android APK (Recommended — `arm64-v8a`):** [Download `SoundForge-EQ-arm64-v8a.apk`](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases/latest/download/SoundForge-EQ-arm64-v8a.apk)
- **Android APK (Universal — all ABIs):** [Download `SoundForge-EQ.apk`](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases/latest/download/SoundForge-EQ.apk)
- **Also Live on itch.io:** [tausifonly001.itch.io/soundforge-eq](https://tausifonly001.itch.io/soundforge-eq)
- **All Releases & Checksums:** [GitHub Releases & `SHA256SUMS.txt`](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases)
- **Auto-Updates (Obtainium):** Add `https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI` in [Obtainium](https://github.com/ImranR98/Obtainium).
- **Requirements:** Android 8.0+ (`minSdk 26`, `targetSdk 36`, 16 KB page-size aligned; full `DynamicsProcessing` DSP on Android 9+ / `API 28+`).
- **Privacy Policy:** [Privacy Policy](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/privacy-policy.html) • **Issues & Support:** [GitHub Issues](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/issues)

---

## Core Architecture

### 1. Android System-Wide DSP Studio (`mobile-app/`)
- **Hardware DSP Pipeline (`SoundForgeService.kt`, Kotlin):**
  - `DynamicsProcessing` (API 28+) multi-stage `PreEQ`, `3-Band MBC` (Multiband Compressor with adjustable crossovers), `PostEQ` headphone correction, `Limiter`, and `InputGain` with `Equalizer + LoudnessEnhancer + Virtualizer` fallback on older hardware.
  - Per-app session attachment (`AudioPlaybackCallback`), optional Legacy Session `0` global mode, Quick Settings Tile, and automatic Bluetooth/Wired/Speaker routing. *(System-wide effect attachment may vary by OEM or player app.)*
- **Studio Console (`lib/main.dart`, `dsp_engine.dart`):**
  - `7`, `10`, `12`, and `Custom (up to 35 bands)` consoles + independent Left/Right channel editing.
  - **30 Offline AutoEQ Profiles** across 18 brands (`7Hz`, `AKG`, `Apple`, `Audio-Technica`, `Beyerdynamic`, `Bose`, `JBL`, `KZ`, `Marshall`, `Moondrop`, `Nothing`, `OnePlus`, `Philips`, `Realme`, `Samsung`, `Sennheiser`, `Sony`, `Truthear`).
  - **Gaming Mode & Latency Diagnostics (`gaming_mode.dart`, `BluetoothLatencyInspector.kt`, `LatencyBenchmarkEngine.kt`):** Low-Latency DSP (`5–20 ms` frames) vs Direct Zero-DSP passthrough, stage bypass toggles, Bluetooth A2DP / LE Audio (`TMAP`/`GMAP`) profile inspection, and acoustic latency benchmark.
  - Guided L/R **Ear Calibration Wizard** + Diagnostics (`Pink Noise`, `Sine`, `20 Hz–20 kHz Sweep`, `Polarity Check`).
  - 25-step **Undo/Redo**, **3 Studio Themes** (`Cyan-Slate`, `AMOLED`, `Daylight`), `.soundforge.json` backup/restore (explicitly excludes AI API keys).

### 2. Web 32-Bit DSP Studio (`frontend/` + hosted `/studio/`)
- Independent 32-bit Web Audio engine with up to 35 parametric bands, Dual-Stage `PostEQ`, offline AutoEQ catalog, 3-band MBC, sub-bass shelf, crossfeed, reverb, spectrum visualizer, oscilloscope, offline browser presets, and optional self-hosted PHP/MySQL preset sync (`frontend/api/`).

### 3. Optional Zero-Backend BYOK AI Sound Tuner
- Supports **OpenRouter**, **Groq**, **Google Gemini**, **OpenCode**, and **Custom HTTPS OpenAI-compatible** endpoints in **English or Hinglish**.
- Multi-turn conversation memory, auto-model discovery/fallback, and **AndroidKeyStore AES-256-GCM** encrypted local API key storage (`MainActivity.kt`).
- **Zero ads, zero analytics SDKs, zero developer backend proxy.**

---

## Automated CI/CD & Verification

[`.github/workflows/android-release.yml`](.github/workflows/android-release.yml) automatically runs:
1. `flutter analyze` & `flutter test` on Flutter `3.29.3` (stable)
2. Universal + Split-ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`) release builds targeting `API 36`
3. Release keystore verification (`apksigner verify --print-certs`)
4. **16 KB page-size alignment check** (`zipalign -c -P 16 4`)
5. `SHA256SUMS.txt` generation and automated GitHub Release publishing

---

## Repository Structure

```text
SoundForge AI/
├── mobile-app/         # Flutter UI + native Kotlin DynamicsProcessing DSP engine
├── frontend/           # Independent 32-bit Web Audio DSP Studio (+ optional PHP/MySQL API)
├── ai-service/         # Optional Node.js AI microservice (.env gitignored)
├── launch/
│   ├── site/           # Live GitHub Pages site, /studio/ static demo, Privacy & Terms
│   ├── assets/         # Master store icons & banners (heavy exports/videos gitignored)
│   ├── *.md            # ASO listings, publishing playbook & 30-day marketing calendar
│   └── *.py / *.ps1    # Asset/ad renderers & live GitHub download stats checker
├── .github/workflows/  # Automated API 36 release CI & GitHub Pages deployment
├── .githooks/          # Pre-commit guard blocking secrets, APKs & >5 MiB files
├── PRIVACY_POLICY.md   # Privacy Policy & Android permission disclosures
├── SECURITY.md         # Security policy & APK checksum verification guide
└── LICENSE             # Proprietary Source-Visible License (All Rights Reserved)
```

To enable commit safety checks on any local clone:
```bash
git config core.hooksPath .githooks
```

---

## Development Quick Start

### Android Studio App
```bash
cd mobile-app
flutter pub get
flutter test
flutter build apk --release
```

### Web Studio (Zero Backend Required)
Open `launch/site/studio/index.html` via any local static server (or visit the [live hosted studio](https://tausifonly001.github.io/SoundForge_EQ-Advance-audio-tools-with-AI/studio/)). For optional multi-device MySQL preset sync, import `setup.sql` and configure `frontend/api/db_connect.php`.

---

## Copyright & License

**Copyright © 2026 Tausifonly001. All Rights Reserved.**

Released as **Proprietary Source-Visible Software** under [LICENSE](LICENSE). Viewing for personal study and security inspection is permitted; copying, rebranding, modifying for redistribution, or uploading unauthorized mirrors without written permission from **Tausifonly001** is strictly prohibited.
