# Security Policy — SoundForge EQ

## Architecture & Secret Isolation

- **Zero developer backend / zero trackers:** SoundForge EQ ships with zero advertising SDKs, zero analytics SDKs, and zero telemetry servers.
- **BYOK AI Key Storage (Android):** User-supplied AI API keys are encrypted locally using **AndroidKeyStore AES-256-GCM** (`MainActivity.kt`) and excluded from `.soundforge.json` backups and Android cloud backups (`android:allowBackup="false"`).
- **HTTPS Enforcement:** External AI provider calls require HTTPS (HTTP is restricted strictly to `localhost` / `127.0.0.1` / `::1`).
- **Release Integrity:** Official Android APKs are signed via GitHub Actions Secrets (never committed to source control), verified with `apksigner` and `zipalign -c -P 16 4`, and shipped alongside `SHA256SUMS.txt`.

## Verifying Downloads

Always download APKs exclusively from official sources and verify SHA-256 against `SHA256SUMS.txt` on the matching release:
- GitHub Releases: https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/releases
- itch.io: https://tausifonly001.itch.io/soundforge-eq

## Reporting a Vulnerability

Do **not** post real API keys, signing secrets, or exploitable zero-day payloads in public issues. Open a brief notice on [GitHub Issues](https://github.com/Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI/issues) titled `[SECURITY] <short summary>` without sensitive details to coordinate safe disclosure.

## Repository Commit Hygiene

Contributors and local checkouts should enable the bundled pre-commit guard:
```bash
git config core.hooksPath .githooks
```
It automatically blocks `.env`, keystores, APKs, heavy media, files >5 MiB, and common hardcoded secret patterns.
