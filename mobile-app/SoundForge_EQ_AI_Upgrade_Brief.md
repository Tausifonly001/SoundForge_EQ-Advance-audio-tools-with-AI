# SoundForge EQ — AI Engineering Upgrade Brief

**Purpose:** Give this document to your coding AI agent together with the existing SoundForge EQ repository. The agent must inspect the current implementation first, preserve what already works, and upgrade the real app incrementally. This is not a request to rebuild the project from scratch.

## Product direction
Turn SoundForge EQ into a reliable, polished audio-customization product with advanced equalization, device-aware sound profiles, useful diagnostics, and a clear free-first product strategy. Prioritize audio correctness and compatibility over superficial feature count.

## 1. Mission and definition of success
You are the senior Android audio engineer, product-minded architect and QA owner for the existing SoundForge EQ codebase. Improve the current application in place.

Success means users can change a supported audio setting, hear the intended change on a supported audio path, save it, restore it after restarting the app, and understand exactly which audio route/session is being processed. Report unsupported capabilities honestly instead of pretending every feature works on every device.

## 2. Non-negotiable engineering rules
- Inspect before editing. Detect the actual language, build system, UI framework and architecture from the repository. Do not assume Kotlin, Java, Jetpack Compose, XML, Media3 or any other stack.
- Preserve the current package/application ID, app name, signing setup, existing working screens and user data formats unless an essential, documented change is required.
- Do not rewrite the app or migrate frameworks just to modernize it. Prefer small, reversible changes that fit the existing architecture.
- Inspect Git status first. Preserve uncommitted work and avoid destructive commands.
- Do not add analytics, ads, remote config, accounts, cloud services or network permissions unless needed and disclosed.
- No placeholder buttons, fake toggles, mock DSP, hard-coded success states or non-functional settings.
- Do not claim universal/system-wide EQ unless the real implementation and tested device matrix support it.
- Do not bypass Android permissions, hidden APIs, root requirements, accessibility restrictions or OEM security controls.
- Do not blindly upgrade targetSdk, minSdk or dependencies. Explain compatibility impacts first.
- Validate all inputs, bound DSP parameters, release resources correctly and report errors honestly.

## 3. Phase 0 — mandatory repository and product audit
Before changing code, inspect the complete project and trace actual execution paths.

### Repository audit
- Identify languages, build system, Gradle/AGP/Kotlin versions, minSdk, targetSdk, compileSdk and dependencies.
- Map modules, packages, app entry points, navigation, UI framework, state management, persistence, background components and tests.
- Inspect AndroidManifest.xml, permissions, services, receivers, exported components, foreground-service declarations and notifications.
- Inspect signing/build variants without opening, copying or exposing private signing credentials.
- Run baseline debug build and available tests. Record pre-existing failures separately.

### Audio-engine audit
- Trace effect creation, enable/disable, parameter updates, ownership/control, session changes and release.
- Identify whether the app processes its own player session, another app’s session, global output mix, microphone input or a combination.
- List actual effect classes and required API levels.
- Record real band count, center frequencies, frequency ranges, gain range, presets and effect availability. Do not assume all devices expose the same capabilities.
- Test route changes, wired/Bluetooth connection, speaker routing, audio focus, backgrounding, process recreation and effect-control loss.
- Check settings persistence and restoration.

### Required audit report
Report the current product/features, audio architecture, compatibility limits, build/test status, defects found, proposed files/modules and prioritized changes.

After the audit, proceed with safe reversible improvements without waiting for approval. Stop a specific change if it risks data loss, package identity, signing, privacy or a breaking migration.

## 4. Upgrade roadmap — implement in this order

### Priority 0 — stability and correctness
- Make effect creation, enablement, updates and release lifecycle-safe and idempotent.
- Handle invalid sessions, unsupported effects, initialization failures, control loss and dead audio objects with graceful recovery.
- Ensure bypass actually bypasses processing and reset restores a documented neutral state.
- Persist preset/custom settings with validation and migrations only when needed.
- Prevent clipping through bounded gains, headroom strategy and a real limiter only where supported.
- Prevent effect/player/listener/service leaks during repeated open/close and route changes.

### Priority 1 — professional equalizer
- Expose actual supported band configuration. For platform Equalizer, query band count, center frequencies, frequency ranges and level range at runtime.
- Provide per-band controls with frequency labels, gain values in dB, clamping and audible feedback when supported.
- Add preamp/headroom control and honest clipping warnings.
- Add built-in/custom presets: save, rename, duplicate, delete, import/export and neutral reset. Validate and version imported data.
- Add A/B comparison using real parameter sets without leaking/recreating effect objects unnecessarily.
- If compatible with the existing engine, add parametric EQ (low shelf, peaking/bell, high shelf at minimum) with frequency, gain and Q. Otherwise defer and explain why.

### Priority 2 — device-aware profiles
- Detect output-route changes using supported public Android APIs.
- Support profiles per recognized route category or user-selected device label when APIs expose enough information.
- Provide manual selection, manual override, fallback profile and clear active-route/profile status.
- Handle Bluetooth/wired changes without unnecessary permissions or persistent hardware identifiers.
- Define deterministic precedence between automatic switching and manual override.

### Priority 3 — truthful audio diagnostics
- Visualize only audio data the app is legitimately allowed to access.
- Separate playback analysis from microphone/environment analysis. A microphone spectrum is not another app’s playback signal.
- Request RECORD_AUDIO only when the user explicitly starts a microphone feature. Show recording state and stop immediately when the user exits.
- Add tools such as tone generator, left/right channel check, stereo/mono check and safe-level test signals if they fit the existing scope.
- State units and measurement limitations accurately.

### Priority 4 — polish and optional expansion
- Improve accessibility, onboarding, empty/error states, layout, preset discovery and TalkBack labels.
- Add shareable/importable preset files and optional QR sharing if secure and practical.
- Consider a separate SoundForge music player only after EQ stability, and only if it fits the product scope.
- Consider optional Pro features after the free core is reliable. Do not add a payment SDK in this engineering upgrade unless explicitly requested.

## 5. Android audio-engine guardrails
**Important:** Android audio effects are tied to audio sessions. The official Equalizer reference says to attach effects to the relevant AudioTrack or MediaPlayer session; using session 0 to attach insert effects to the global output mix is deprecated. Do not build a universal-EQ promise around session 0.

- For SoundForge’s own playback, use the actual playback session from the active player/AudioTrack.
- For other apps’ audio, document and test the real supported mechanism. Do not assume arbitrary audio interception is available on every Android version/OEM.
- Inspect effect control ownership. Another app/vendor effect may own a shared engine. Detect control loss and keep UI state honest.
- Release effects/listeners at the right lifecycle boundary. Avoid retaining Activity references in long-lived audio components.
- DynamicsProcessing is API 28+. Add API guards and fallbacks.
- Query actual device/effect capability; API class availability does not guarantee an OEM effect instance exists.

### DSP quality rules
- Clamp invalid values; reject NaN, infinity, invalid frequency ordering, invalid Q and unsupported sample-rate values.
- For custom DSP, use stable filters, correct sample-rate coefficients, channel-safe processing and parameter smoothing to avoid clicks.
- Do not allocate, perform I/O or block on locks inside real-time audio callbacks.
- Prevent unbounded gain stacking. Account for preamp, EQ bands and downstream stages.
- A limiter must be real signal processing, not a UI label.
- Test bypass, neutral preset and zero-gain transparency within the chosen audio path.

### Device profile rules
- Use public AudioManager/audio-device APIs compatible with the project’s SDK levels.
- Request Bluetooth permissions only when necessary and follow runtime permission rules.
- Avoid saving Bluetooth MAC addresses or persistent hardware identifiers. Prefer a non-sensitive device category or user-assigned profile name.
- Never claim exact headphone model detection without a reliable source and user correction.

## 6. Product and interface requirements
- Clearly show active, bypassed, unsupported or control-lost state.
- Show current output route and active profile; indicate automatic vs manual selection.
- Keep core EQ reachable quickly; avoid decorative UI that hides controls.
- Display meaningful gain units and accurate values.
- Protect unsaved edits on reset and persist changes promptly.
- Use semantic controls, accessibility labels, logical focus order, TalkBack and readable font scaling.
- Preserve SoundForge’s visual identity while improving hierarchy, contrast, chart readability and consistency.

## 7. Privacy, permissions and data
- Keep EQ profiles/settings local by default.
- Do not upload audio, microphone samples, identifiers or usage events without a clearly disclosed feature and explicit user choice.
- Request microphone permission only for user-initiated microphone features.
- Do not request contacts, location, phone, SMS, accessibility or broad storage permissions for unrelated EQ features.
- Validate preset imports, file size, format versions and all numeric parameters.
- Recover safely from corrupt settings and preserve/export user presets before data migrations.

## 8. Test plan and acceptance criteria

### Automated checks
- Debug build succeeds using the repository’s build command.
- Release build compiles without exposing or changing private signing credentials.
- Unit tests cover band mapping, gain clamping, preset serialization, preamp/headroom calculations and profile-selection rules.
- Instrumented tests cover settings persistence, lifecycle and supported effect initialization where practical.
- No new high-severity lint/static-analysis issues; list remaining issues.

### Manual matrix
- Built-in speaker.
- Wired headset insertion/removal.
- Bluetooth headset/speaker connection and disconnection.
- Audio app start/stop and session changes.
- Incoming call/audio-focus change.
- App background/foreground and process recreation.
- Unsupported API/effect fallback.
- Competing vendor EQ or another EQ.
- Corrupt preset/settings.
- Long playback for memory, glitches and battery behavior.

### Acceptance criteria
- No critical crash or audio resource leak in tested scenarios.
- Every visible control does what it says.
- UI state matches actual effect state as far as Android exposes it.
- No regression in existing working features unless documented.
- Known limitations are documented.
- Build an APK if possible and report its exact path and variant.

## 9. Agent workflow and delivery contract
1. Inspect repository and baseline build/tests.
2. Produce concise audit and prioritized plan.
3. Implement Priority 0 before new features.
4. Compile and test after each meaningful change set.
5. Keep changes reviewable; avoid unrelated refactors.
6. Update tests/docs with implementation.
7. Run full build/tests at completion. Never claim an unrun test passed.
8. If hardware testing is unavailable, list exact unverified cases and manual test steps.

Final handoff must include: audit, changed-file summary, implemented features, build/test evidence, compatibility limitations, permission/privacy changes, exact APK path if built, and remaining risks. Leave the project buildable and report issues honestly.

## 10. Copy-ready master instruction

You are the senior Android engineer responsible for upgrading my EXISTING SoundForge EQ application. Treat this brief as the governing product and engineering specification.

Do not create a new app and do not rewrite the project from scratch. First inspect the repository, Git working tree, build configuration, AndroidManifest, current screens, audio engine, effect/session lifecycle, persistence and tests. Detect the actual language, UI framework and architecture; do not assume Kotlin, Compose, XML, Media3 or any other stack. Run the baseline build and tests before editing.

Preserve the current application ID, signing configuration, working features, user data and visual identity. Do not overwrite uncommitted changes, add fake controls, introduce unnecessary permissions/SDKs/network services, or claim universal system-wide EQ. Android audio effects must be attached to valid supported sessions; global output session 0 is deprecated for insert effects. Query real device/effect capabilities and provide honest fallbacks.

Implement the roadmap in order: (1) audio-engine correctness, lifecycle, stability and persistence; (2) professional EQ controls, presets, preamp/headroom and clipping protection; (3) device-aware profiles with manual override; (4) truthful audio diagnostics; (5) accessibility, UI polish and optional expansion. Do not build a separate music player until the core EQ is stable and only if it fits the existing product scope.

Use small, reviewable changes. After every meaningful milestone, compile and run relevant tests. Add tests for DSP parameter validation, band mapping, presets, profile rules and persistence. Test or document speaker, wired, Bluetooth, route-change, audio-focus, background/foreground, unsupported effects and competing OEM EQ scenarios. Never claim an unrun test passed.

Proceed autonomously on ordinary reversible improvements without asking unnecessary questions. Stop only for destructive migrations, signing/package identity changes, data-loss risks, privacy-sensitive changes or a blocker requiring unavailable hardware/credentials. At completion, provide the repository audit, changed-file summary, implemented features, build/test evidence, permissions/privacy changes, compatibility limitations and exact APK output path if a build artifact was produced. Leave the project buildable and report all remaining issues honestly.

## 11. Official Android references
- Equalizer: https://developer.android.com/reference/android/media/audiofx/Equalizer
- DynamicsProcessing: https://developer.android.com/reference/android/media/audiofx/DynamicsProcessing
- AudioEffect: https://developer.android.com/reference/android/media/audiofx/AudioEffect
- AudioManager: https://developer.android.com/reference/android/media/AudioManager

The coding agent must verify current documentation for the project’s actual compileSdk and target Android versions before implementation. This brief is not a guarantee that every feature works on every device or third-party audio app.
