# SoundForge EQ — Publishing Playbook, Screenshot Guide & Maintenance Plan

> Verified Release-Signed APK on disk: `launch/release/SoundForge-EQ.apk`  
> SHA-256: `cabc482a869238e08c53bdabdbb940a4bd9149b8a4b3c1cfce14733817819ddb`  
> Signer DN: `CN=SoundForge EQ, OU=Development, O=Tausifonly001, C=IN` (APK Signature Scheme v2 verified)

> [!CAUTION]
> **NEVER upload the root `SoundForge-EQ.apk`!** That Dec 6 file is **outdated and debug-signed (`CN=Android Debug`)**. Always upload `launch/release/SoundForge-EQ.apk` (or download directly from the latest GitHub Release).

---

## 1. Real-Device Screenshot Capture Checklist (4–8 PNGs Needed)

App stores (Samsung, Indus, Uptodown, APKPure) require **real screenshots** of the running app — do not substitute graphic promo cards as UI screenshots. Attach your Android phone and capture clean screenshots (`1080×1920` or `1080×2400`) into `launch/assets/screenshots/`:

1. `01-eq-console.png` — Main **EQ** tab showing an active, pleasing curve (e.g., AutoEQ preset applied, Cyan-Slate theme, DSP running).
2. `02-bass-dynamics.png` — **Bass** or **Dynamics** tab showing Sub Shelf + 3-Band Multiband Compressor controls.
3. `03-autoeq-catalog.png` — Offline AutoEQ headphone picker with recognizable brands visible (Sony, Moondrop, KZ, Sennheiser, etc.).
4. `04-gaming-mode.png` — **Gaming Mode** screen showing Low-Latency DSP / Direct Zero-DSP toggle & Bluetooth latency status.
5. `05-ai-tuner.png` — **BYOK AI Sound Tuner** chat showing a real English/Hinglish tuning conversation (hide/blur any personal API key!).
6. `06-themes-or-calibration.png` — Ear Calibration wizard, Diagnostics signals, or AMOLED/Daylight theme comparison.

**Pro Tip:** Turn on Android *Demo Mode* (Developer Options → System UI Demo Mode) for a clean 100% battery / no-notification status bar!

---

## 2. Deploy Free Landing Page & Privacy Policy (Cloudflare Pages — ₹0)

1. Confirm `launch/site/privacy-policy.html`, `launch/site/terms.html`, and `launch/PRIVACY_POLICY.md` list your preferred support channel (currently configured to GitHub Issues with zero invented email addresses; add a dedicated public email alias before submitting to any store portal that requires one).
2. Create a free account at [dash.cloudflare.com](https://dash.cloudflare.com) (no credit card required).
3. Go to **Workers & Pages → Create → Pages → Upload assets** (zero Git setup needed!).
4. Project name: `soundforge-eq` → gives you free HTTPS URL **`https://soundforge-eq.pages.dev`**!
5. Drag and drop the **`launch/site/`** folder (`index.html`, `style.css`, `privacy-policy.html`, `terms.html`, `_headers`, `icon-512.png`, `og-banner-1200x630.png`).
6. Enable **Web Analytics** (free, cookie-less, zero banner needed) inside Cloudflare dashboard → *Workers & Pages → soundforge-eq → Metrics*.
7. Optional: Add `https://soundforge-eq.pages.dev` to **Google Search Console** (free, HTML meta tag verification) for organic search visibility.
8. Verify live URLs before submitting to any store:
   - `https://soundforge-eq.pages.dev/`
   - `https://soundforge-eq.pages.dev/privacy-policy.html`
   - `https://soundforge-eq.pages.dev/terms.html`

---

## 3. Recommended Minimal Source Edits (Awaiting Your Approval — Rule 6)

No app source code has been modified yet. Before cutting `v1.0.1` (and before **Feb 1, 2027** for Samsung Galaxy Store!), here are the **5 highest-impact minimal launch improvements**:

1. **Remove stale tracked debug `SoundForge-EQ.apk` from repo root** (`git rm SoundForge-EQ.apk` + add note pointing users to GitHub Releases) so nobody installs an outdated debug APK.
2. **Add `android:required="false"` hardware feature hints in `AndroidManifest.xml`:**
   ```xml
   <uses-feature android:name="android.hardware.microphone" android:required="false" />
   <uses-feature android:name="android.hardware.bluetooth" android:required="false" />
   ```
   Prevents stores from hiding the app on tablets or devices lacking a mic/BT chip.
3. **Bump `targetSdk` to `36` (Android 16) before Feb 1, 2027** — mandatory for Samsung Galaxy Store new submissions and updates starting **Feb 1, 2027**! *(Note: our ELF alignment audit already confirmed `arm64-v8a` & `x86_64` `.so` libraries use `0x10000` (64 KB) alignment and `armeabi-v7a` uses `0x4000` (16 KB)! We'll run `zipalign -c -P 16` verification too.)*
4. **Add `--split-per-abi` APKs in GitHub Actions workflow** alongside the universal APK — shrinks `arm64-v8a` downloads sharply for Indian users on mobile data!
5. **Startup support popup UX:** Consider showing `showSupportDeveloperPopup` only after e.g. launch #3 (instead of cold-start launch #1) to protect Day-1 ratings and reviews on stores.

---

## 4. Platform-by-Platform Submission Checklist (Execute One-by-One)

> **Authorization Rule:** You create/log into each developer portal and handle personal KYC/ID steps. Never share passwords, OTPs, PAN, or bank scans. I can review forms, copy, and asset specs with you live.

### A. GitHub Releases (`v1.0.0`) — Ready Immediately Upon Approval
- Update repo description, website URL, and 15 topics from `launch/aso_and_store_listings.md`.
- Upload `launch/assets/github-social-preview-1280x640.png` (*Settings → General → Social preview*).
- Create clean annotated tag `v1.0.0` at `9da7545` (so CI publishes a permanent versioned release alongside `latest`).
- **Verify:** Open release page, confirm `Release Keystore (Verified)`, download APK, check SHA-256 matches.

### B. itch.io (No KYC — ₹0 Forever)
1. Register/log in at [itch.io/register](https://itch.io/register) → **Dashboard → Create new project**.
2. Paste copy from `launch/aso_and_store_listings.md` §6; set Classification = **Tool**, Pricing = **$0 or donate** (or Free).
3. Upload `launch/assets/itch-cover-630x500.png` + real screenshots.
4. Upload `launch/release/SoundForge-EQ.apk`, tick **Android** platform checkbox.
5. Set visibility to **Public** → verify download works on phone!

### C. Uptodown Developers Console (No Govt ID — ₹0 Forever)
1. Register/log in at [en.uptodown.com/developers-console](https://en.uptodown.com/developers-console) (`www.uptodown.dev/apps`).
2. Add app → Package: `com.soundforge.eq.soundforge_mobile`, upload `icon-512.png`, `feature-graphic-1024x500.png`, real screenshots, Privacy Policy URL, and copy from §4.
3. Upload `launch/release/SoundForge-EQ.apk` → submit for editorial review.
4. Track review status in dashboard (typically a few days).

### D. APKPure Developer Console (₹0 Forever)
1. Register at [developer.apkpure.com](https://developer.apkpure.com).
2. Create app entry, paste §5 metadata, upload icon, banner, real screenshots, and `launch/release/SoundForge-EQ.apk`.
3. Wait for manual safety verification (typically several business days).

### E. Samsung Galaxy Store (Individual KYC — ₹0 Forever)
1. Register free Samsung Account → Seller Portal at [seller.samsungapps.com](https://seller.samsungapps.com).
2. Complete individual developer profile (keep app **Free** — no Commercial/Business upgrade or D-U-N-S needed for free apps!).
3. Add New Application → Android → upload `launch/release/SoundForge-EQ.apk`, `icon-512.png`, `feature-graphic-1024x500.png`, 4–8 real screenshots, Privacy Policy URL, and §2 metadata.
4. Complete Content Rating & Age Rating + declare permissions (`RECORD_AUDIO`, `BLUETOOTH_CONNECT`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`).
5. Use **Samsung Remote Test Lab** (free!) to test on real Galaxy devices if you don't own one.
6. Submit for review! **Remember:** bump `targetSdk` to `36` for updates on or after **Feb 1, 2027**.

### F. Indus Appstore — PhonePe (Individual PAN — Free Year 1)
1. Register at [developer.phonepeappstore.com](https://developer.phonepeappstore.com) as **Individual** (PAN verification).
2. Create app, upload `launch/release/SoundForge-EQ.apk`, assets, Privacy Policy URL, and **both English & Hindi** listings from §3!
3. Submit for compliance review.
4. **Calendar Reminder:** Check Indus developer fee announcements around **Nov 2027** (Year 2).

### G. Tier 2 (Optional Later)
- **Huawei AppGallery:** Requires Govt ID + bank document scan (₹0 forever).
- **Xiaomi GetApps:** Free registration; individual KYC varies.
- **F-Droid / IzzyOnDroid:** Only unlocked if you relicense `mobile-app/` under an OSI/FSF license (`GPLv3`/`MIT`/`Apache-2.0`).

### H. Free Discovery Directories (Submit After Cloudflare Pages Is Live)
- **AlternativeTo:** Free queue (no payment!).
- **Softpedia & Malavida:** Submit official download URL + SHA-256.
- **Product Hunt:** Schedule launch on Day 16 pairing APK + Web DSP demo.

---

## 5. Post-Launch Maintenance, Update Strategy & 2027 Watchlist

- **Update Cadence:** Ship `v1.0.x` bug-fix / AutoEQ preset updates every **2–4 weeks** during the first 90 days; always bump BOTH `versionName` and `versionCode` in `mobile-app/pubspec.yaml` and tag `vX.Y.Z`.
- **Single Source of Truth:** GitHub Actions produces the signed APK → download once → push identical signed binary (same keystore forever!) to Samsung, Indus, Uptodown, APKPure, itch.io so users can cross-upgrade safely without losing presets.
- **Back Up Your Keystore!** Store an offline encrypted backup of the `.jks` keystore and passwords. Losing it breaks updates on every store AND blocks future Google Android Developer Verification registration!
- **Google Android Developer Verification Watch (2027):** Pilot started **Sep 30, 2026** (BR/ID/SG/TH), expanding **globally in 2027**. Plan to reserve **US$25** (one-time Google Play / Android Developer Console fee) once voluntary tips or savings allow, before 2027 global enforcement affects standard sideloading UX.
