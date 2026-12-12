# Testing, CI & v2 Backlog

This document tracks automated verification, GitHub Actions CI configuration, known platform limitations, and the prioritized engineering backlog.

---

## 1. Automated Verification

### Flutter Client (`frontend-client/`)

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

Test coverage (`test/`) includes:
- **State machine & timing** (`call_state_machine_test.dart`, `call_provider_timing_test.dart`): deterministic fake-clock countdown expiry, cancellation races, double-trigger rejection, lifecycle transitions, error containment, repeated runs.
- **Setup preferences persistence** (`setup_preferences_test.dart`): `SetupPreferencesStore` round-trip save/load, out-of-bounds/corrupt value fallback, locale override & device-default restore, and `CallProvider` persistence integration.
- **Audio ordering** (`audio_service_test.dart`, `audio_service_ordering_test.dart`): player-level sequencing (`ringtone.play → ringtone.stop → voice.play → stopAll`), failure isolation, stale async generation guards.
- **v2.0 UX & offline guarantees** (`v2_ux_offline_test.dart`): `AudioService.playPreviewAsset`, ringtone preview toggle and auto-stop on arm/navigation, actionable missing-voice onboarding navigation, local offline trilingual script templates, and zero network requests on `CallEndedScreen`.
- **v2.1 Stealth & Audio Realism** (`v21_audio_realism_test.dart`, `stealth_blackout_widget_test.dart`, `v21_integration_test.dart`): loudspeaker ringtone vs. earpiece-by-default voice audio contexts, live `setSpeakerEnabled` / `setVoiceMuted` routing and error containment, generation-guarded `onVoiceComplete` auto-end, `HapticRingVibrationController` cadence & stop/dispose lifecycle, pitch-black OLED `StealthBlackoutScreen` (`immersiveSticky`, covert double-tap arm & long-press cancel/exit, `PopScope`, `Semantics` & keyboard shortcuts), automatic ringing timeout, persisted v2.1 setup preferences (`ringingTimeoutSeconds`, `autoEndOnVoiceComplete` with v1 JSON backwards compatibility), and `320×568 @ 1.5×` setup & blackout layout checks in `en`/`tl`/`ceb`.
- **Voice Script Manager** (`voice_scenario_store_test.dart`, `voice_script_manager_controller_test.dart`, `call_provider_recorded_voice_test.dart`, `voice_script_manager_widget_test.dart`): local CRUD, corruption tolerance, permissions, recording/preview lifecycle, mid-call guards.
- **UI, localization & assets** (`call_flow_widget_test.dart`, `feature_audit_test.dart`, `localization_and_assets_test.dart`, `ui_integration_test.dart`, `widget_test.dart`): end-to-end flows, `en`/`tl`/`ceb` key parity, `320×568` at `1.5×` text scale with vendored Roboto font metrics.
- **Optional companion API client** (`api_client_test.dart`): JSON parsing and offline fallbacks for the optional `backend-server/` client (unused by the default mobile UI).

### Local Python Audio Tools (`backend-tools/`)

```bash
python -m compileall scripts tests
python -m unittest discover -s tests -v
```

All Python tests run offline with mocked engines; one optional Windows SAPI integration test is skipped unless `GHOSTBUSTER_RUN_SAPI_TESTS=1` is set on Windows.

---

## 2. GitHub Actions CI

Defined in [`.github/workflows/flutter-ci.yml`](../../.github/workflows/flutter-ci.yml) with `permissions: contents: read`, branch concurrency cancellation, per-job timeouts, Gradle caching (`gradle/actions/setup-gradle@v6`), and pinned toolchains (**Flutter `3.47.7`**, **Python `3.11`**, **Java 17**):

| Job | Working Directory | Timeout | Checks |
| :--- | :--- | :--- | :--- |
| `flutter-verify` | `frontend-client/` | 15m | `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, `flutter test --reporter expanded` |
| `android-build` | `frontend-client/` | 25m | Cached Gradle build: `flutter build apk --debug` (gated on `flutter-verify`) |
| `python-verify` | `backend-tools/` | 10m | `python -m compileall scripts tests`, `python -m unittest discover -s tests -v` |
| `repo-hygiene` | repository root | 5m | `python .github/scripts/check_repo_hygiene.py` (Markdown links, forbidden secrets/artifacts, conflict markers) |

Supporting GitHub automation:
- [`.github/pull_request_template.md`](../../.github/pull_request_template.md) — PR verification & privacy checklist.
- [`.github/dependabot.yml`](../../.github/dependabot.yml) — Weekly grouped security updates for GitHub Actions.

---

## 3. Known Limitations

- **Default persona voice tracks:** `peer_mom.mp3` and `peer_landlord.mp3` are not bundled by default; users either record voices in-app via the actionable onboarding CTA to the [Voice Script Manager](../features/voice-script-manager.md) or stage licensed tracks via `backend-tools/scripts/stage_asset.py`.
- **Launcher icon branding:** Android (`mipmap-*/ic_launcher.png`) and iOS launcher icons currently retain the default Flutter icon; replacing them with the GhostBuster mascot (`docs/assets/ghostbuster-mascot.jpg`) is pending teammate sign-off.
- **Physical-device & platform matrix:** Core flows were verified on an Android emulator; physical Android audio routing (earpiece vs. speaker, real-call interruption), iOS (`isIdleTimerDisabled`, `NSMicrophoneUsageDescription`, Xcode build), and Web recording behavior remain unverified on real hardware.
- **Accessibility & typography:** Screens fit `320×568` up to `1.5×` text scale in `en`/`tl`/`ceb`; `≥ 1.75×` text scales can overflow on setup, countdown, and ended screens, and some `Semantics` labels remain English-only.
- **Background execution:** Foreground Dart timers stop when the app is backgrounded or locked.
- **Optional companion backend:** As of v2.0, the Flutter mobile UI makes **zero** network requests (local offline trilingual script templates and zero-telemetry call completion). `backend-server/` and `GhostBusterApiClient` remain in the repository strictly as an optional companion module unused by default.

---

## 4. Prioritized v2 Roadmap & Backlog

| Milestone | Status & Items |
| :--- | :--- |
| **v2.0 — Clean Baseline** | **Completed:** Strict offline-first & zero-telemetry mobile flow (removed silent HTTP calls from setup script generation and `CallEndedScreen`, keeping `backend-server/` optional/unused by default); persisted setup choices (`personaId`, `ringtoneId`, `delaySeconds`, `scriptLanguage`, `localeOverride`) via `SetupPreferencesStore`; ringtone preview on setup via `AudioService.playPreviewAsset`; actionable missing-voice onboarding banner linking to Voice Script Manager; mascot asset & root README branding (`docs/assets/ghostbuster-mascot.jpg`).<br>**Deferred (pending team sign-off):** Replace default Flutter Android/iOS launcher icons with the GhostBuster mascot icon. |
| **v2.1 — Stealth & Audio Realism** | **Completed:** Stealth Blackout Mode (`StealthBlackoutScreen` pure `#000000` OLED full-screen + `SystemUiMode.immersiveSticky` + covert double-tap arm & long-press cancel/exit + haptic confirmation + `FLAG_KEEP_SCREEN_ON` + localized `Semantics` & keyboard accessibility); earpiece-by-default vs. loudspeaker audio routing (`AudioService.setSpeakerEnabled`, `setVoiceMuted`) with transient audio-focus contexts (`AndroidAudioFocus.gainTransient`); synced ring vibration cadence (`RingVibrationController` / `HapticRingVibrationController`); configurable automatic ringing timeout (`ringingTimeoutSeconds`); optional auto-end on natural voice completion (`onVoiceComplete` + `autoEndOnVoiceComplete`); persisted v2.1 preferences via `SetupPreferencesStore` with full v1 JSON backwards compatibility. |
| **v2.2 — Customization & Polish** | Custom caller CRUD (with avatar photo); selectable OS-style call skins (GhostBuster / Android / iOS); working dial-pad DTMF tones; Hacktoberfest Cebu Easter egg pack; native `tl`/`ceb` QA, localized `Semantics`, and `≥ 1.75×` text-scale fixes. |
| **v2.3 — Hardware & Release** | Physical Android device matrix verification; proximity sensor dimming; signed APK/AAB release workflow; optional native Android background trigger (`AlarmManager` + full-screen intent). |
