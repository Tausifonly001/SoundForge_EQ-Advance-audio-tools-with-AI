# Privacy Policy — SoundForge EQ

**Effective Date:** December 28, 2026  
**Last Updated:** December 28, 2026  
**Developer:** Tausifonly001 (MD Tausif Ali Ansari)  
**App Package:** `com.soundforge.eq.soundforge_mobile`  
**Support & Privacy Contact:** [GitHub Issues](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/issues) • [GitHub Discussions](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/discussions)

---

## Summary (Plain Language)

- **Zero accounts required.** You do not create a login to use SoundForge EQ.
- **Zero ads, zero trackers, zero analytics SDKs.** We do not sell, rent, or share your data with advertisers or data brokers.
- **Everything stays on your device** unless you explicitly configure your own third-party AI API key or tap an external support link.
- **Bring Your Own Key (BYOK).** Your AI API keys are encrypted locally using **AndroidKeyStore AES-256-GCM** and are never sent to us.

---

## 1. Information We Do NOT Collect

SoundForge EQ does **not** operate a developer-controlled tracking server and does **not** collect:
- Name, email address, phone number, or account credentials
- Advertising IDs or behavioral analytics
- Crash telemetry or automated usage profiling
- Background audio recordings or microphone audio sent over the internet
- Contacts, location, photos, SMS, or call logs
- Payment card numbers, bank account numbers, or UPI PINs

---

## 2. Permissions Used & Exact Purpose

SoundForge EQ requests only the permissions required for its audio and diagnostic features:

| Permission | When Requested | Exact Purpose | Leaves Your Device? |
| --- | --- | --- | --- |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Automatic when DSP is active | Keeps the system-wide audio DSP engine running smoothly in the background | No |
| `POST_NOTIFICATIONS` | Android 13+ runtime prompt | Shows the persistent media-DSP control notification | No |
| `MODIFY_AUDIO_SETTINGS` | Install-time (normal permission) | Attaches hardware `DynamicsProcessing` / EQ / limiter effects to audio output | No |
| `INTERNET` | Only when you use BYOK AI Tuner | Connects directly from your device to the AI provider endpoint you choose (`OpenRouter`, `Groq`, `Google Gemini`, `OpenCode`, or a Custom OpenAI-compatible URL) | Only to **your chosen AI provider** when you send a prompt |
| `RECORD_AUDIO` | Strictly opt-in runtime prompt | Used only if you enable the Live FFT Spectrum or Acoustic Latency Test; audio is processed in real time in memory and discarded immediately | No (never recorded, saved, or uploaded) |
| `BLUETOOTH` (Android ≤ 11) / `BLUETOOTH_CONNECT` (Android 12+) | Strictly opt-in runtime prompt | Reads bonded earbud profile UUIDs (A2DP / LE Audio TMAP / GMAP) for Gaming Mode latency diagnostics | No |

---

## 3. BYOK AI Sound Tuner (Third-Party Providers)

SoundForge EQ includes an optional **Bring Your Own Key (BYOK)** AI Sound Tuner chat interface. When you choose to enter your own API key and send messages:
1. **Direct connection:** Requests travel directly from your device to the provider you select (`OpenRouter`, `Groq`, `Google Gemini`, `OpenCode`, or your configured custom URL). We have **no backend proxy** and **never see your API key or prompts**.
2. **Encryption at rest:** On Android, your API key is encrypted locally inside **AndroidKeyStore AES-256-GCM** encrypted preferences (`MainActivity.kt`).
3. **Backup exclusion:** `.soundforge.json` preset/studio backup exports **explicitly exclude** stored AI API keys.
4. **Provider policies apply:** Prompts, conversation history sent for multi-turn context, and basic technical tuning context you include are subject to the privacy policy and terms of the AI provider you selected.
5. **Local chat threads:** Saved conversation history stays strictly in local device storage until you delete it or uninstall the app.

---

## 4. Voluntary Developer Support (External Links)

SoundForge EQ is free to use with no paywalls, ads, or locked features. If you voluntarily choose to open the **Support the Developer** screen:
- **India (UPI):** Tapping a UPI option builds a static, amount-free `upi://pay` link and hands off execution to your installed UPI app (e.g., Google Pay, PhonePe, Paytm, BHIM). SoundForge EQ **cannot** read your bank details, UPI PIN, or confirm payment completion.
- **International (Buy Me a Coffee):** Tapping the support link opens `buymeacoffee.com` in your external web browser. Payments are processed solely by Buy Me a Coffee under their privacy policy and terms.

---

## 5. Companion Web Studio (`frontend/` & Hosted Static Demo)

If you use the hosted static **Web 32-Bit DSP Studio** (`/studio/`):
- Audio files, presets, and BYOK API keys stay locally in your browser (`localStorage` / in-memory Web Audio API).
- Audio you load stays locally in your browser and is not uploaded to SoundForge EQ.
- Styling/animation libraries (`Tailwind CSS` browser build and `GSAP`) are loaded from `cdn.jsdelivr.net` in the Web Studio only.
- Optional cloud preset sync (`frontend/api/` PHP + MySQL backend) is **not enabled** on the hosted static demo; it runs only if you explicitly self-host your own PHP/MySQL server and configure `db_connect.php`.
- The landing page, Privacy Policy, and Terms load zero third-party scripts or trackers.

---

## 6. Data Retention, Deletion & User Rights (India DPDP Act / GDPR / CCPA)

Because SoundForge EQ stores user settings, presets, calibration curves, local chat history, and encrypted AI keys **locally on your device**:
- **Access & export:** Export your audio studio presets anytime as `.soundforge.json`.
- **Delete everything:** Clear the app's storage in **Android Settings → Apps → SoundForge EQ → Storage → Clear data**, or uninstall the app.
- For requests concerning third-party AI API data or voluntary support transactions, contact the respective AI provider or payment platform directly.

---

## 7. Children's Privacy

SoundForge EQ is a general-audience audio utility not directed at children under 13 (or the equivalent age under applicable local law). We do not knowingly collect personal information from children.

---

## 8. Hearing Safety Notice

Equalizer boosts, loudness gain, and limiter bypasses can produce high audio output levels. Always listen at safe volume levels to avoid hearing damage or speaker/headphone distortion.

---

## 9. Changes to This Policy

We may update this Privacy Policy when new app features or distribution requirements are added. Updates will be posted on this page with an updated **Last Updated** date.

---

## 10. Contact

For privacy questions, security disclosures, or bug reports:
- **Issue Tracker (Primary Support Channel):** [https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/issues](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/issues)
- **Developer Profile:** [https://github.com/Tausifonly001](https://github.com/Tausifonly001) (MD Tausif Ali Ansari)
