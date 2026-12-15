# Testing, CI & v2 Backlog

This document tracks automated verification, GitHub Actions CI configuration, known platform limitations, and the prioritized engineering backlog.

---

## 1. Automated Verification

### Flutter Client (`frontend-client/`)

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
dart tool/fast_test.dart   # Balanced 4-shard runner (or `flutter test` for single files)
flutter build apk --debug --no-pub
```

Test coverage (`test/`) includes:
- **State machine & timing** (`call_state_machine_test.dart`, `call_provider_timing_test.dart`): deterministic fake-clock countdown expiry, cancellation races, double-trigger rejection, lifecycle transitions, error containment, repeated runs.
- **Setup preferences persistence** (`setup_preferences_test.dart`): `SetupPreferencesStore` round-trip save/load, out-of-bounds/corrupt value fallback, locale override & device-default restore, and `CallProvider` persistence integration.
- **Audio ordering** (`audio_service_test.dart`, `audio_service_ordering_test.dart`): player-level sequencing (`ringtone.play → ringtone.stop → voice.play → stopAll`), failure isolation, stale async generation guards.
- **v2.0 UX & offline guarantees** (`v2_ux_offline_test.dart`): `AudioService.playPreviewAsset`, ringtone preview toggle and auto-stop on arm/navigation, actionable missing-voice onboarding navigation, local offline trilingual script templates, and zero network requests on `CallEndedScreen`.
- **v2.1 Stealth & Audio Realism** (`v21_audio_realism_test.dart`, `stealth_blackout_widget_test.dart`, `v21_integration_test.dart`): loudspeaker ringtone vs. earpiece-by-default voice audio contexts, live `setSpeakerEnabled` / `setVoiceMuted` routing and error containment, generation-guarded `onVoiceComplete` auto-end, `HapticRingVibrationController` cadence & stop/dispose lifecycle, pitch-black OLED `StealthBlackoutScreen` (`immersiveSticky`, covert double-tap arm & long-press cancel/exit, `PopScope`, `Semantics` & keyboard shortcuts), automatic ringing timeout, persisted v2.1 setup preferences (`ringingTimeoutSeconds`, `autoEndOnVoiceComplete` with v1 JSON backwards compatibility), and `320×568 @ 1.5×` setup & blackout layout checks in `en`/`tl`/`ceb`.
- **v2.2 Customization, Skins, DTMF & Accessibility** (`v22_dtmf_test.dart`, `v22_personas_and_easter_egg_test.dart`, `v22_customization_test.dart`, `v22_skins_and_a11y_test.dart`): pure-Dart ITU-T Q.23 PCM WAV synthesis (`DtmfSynthesizer`) & isolated `_dtmfPlayer` playback, caching, non-interference, and error containment; `CallerPersonaStore` (`ghostbuster.custom_callers.v1`) CRUD, max-20 cap, protected-ID refusal, and corrupt JSON recovery; `CallProvider` custom caller management, `CallScreenSkin` persistence, 5-tap logo Hacktoberfest Cebu 2026 Easter Egg unlock & persisted toggle, trilingual comedy preset scripts, and active-only DTMF guard; `IncomingCallScreen` & `ActiveCallScreen` rendering across `ghostbuster`/`android`/`ios` skins, live keypad DTMF digit callbacks, localized call-screen `Semantics` across `en`/`tl`/`ceb`, and `320×568 @ 2.0×` text-scale overflow checks across setup, countdown, incoming, active, and ended screens.
- **v2.3 Hardware & Release Readiness** (`v23_proximity_test.dart`, `v23_release_guards_test.dart`): `PlatformProximitySensorController` channel contract (`ghostbuster/screen`, `ghostbuster/proximity`), rapid toggle race/error containment, `CallProvider.isProximityNear` lifecycle & speakerphone bypass, `ActiveCallScreen` opaque `#000000` cheek-guard shield & `semanticsProximityScreenDimmed` (`en`/`tl`/`ceb` at `320×568 @ 2.0×`), release-manifest privacy (`RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `VIBRATE`, `allowBackup="false"`, zero `INTERNET`) & native `MainActivity.kt`/`AppDelegate.swift` contracts, GhostBuster mascot legacy & adaptive icon PNG dimensions (`#0B0D12` background) and dark launch splash checks, `2.3.0+1` version guard, R8/ProGuard & strict release signing config (`GHOSTBUSTER_REQUIRE_RELEASE_SIGNING`), `key.properties` hygiene blocking, and `.github/workflows/android-release.yml` policy checks.
- **Real-Phone Hardening** (`v24_phone_audio_hardening_test.dart`, `v24_voice_manager_hardening_test.dart`, `v24_ui_navigation_hardening_test.dart`): native `ghostbuster/audio` call routing & ring vibration controller contracts, seamless no-restart mid-call speaker toggle, iOS `audio/wav` DTMF & `AVAudioSession` reset, `onPreviewComplete` loudspeaker previews, race-free `answerCall()`, `permission_handler` Open Settings CTA, serialized `VoiceScenarioStore`, temp `.m4a` cleanup, save/delete preview races, `PopScope` back guards, 360dp 3-button active call row & >= 48dp delay chips, `ScreenPreviewHost` localized built-in caller names, and `SystemUiMode.manual` blackout restoration.
- **Quiet Utility UI/UX Redesign** (`v25_ui_redesign_test.dart`): Matte Obsidian / Crisp Paper `GhostPalette` theme tokens, flat 5-tap `GhostLogo`, `192`-key ARB parity, streamlined Quiet Utility Setup layout (compact header with App Language & Theme pickers, inset Caller hero row, Delay strip, unified Audio group with Ringtone + active Voice Recording clip name & Clear, Call Behavior, pinned bottom Arm + Stealth Blackout dock, and removal of non-audible text/AI script editor, Situation/Event, Script Language, and manual Call Screen Style picker), unified platform-adaptive `IncomingCallScreen` (dual-circle Decline/Answer) & `ActiveCallScreen` (caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout bar + backspace on DTMF keypad, red End Call button, zero `EmergencyScriptCard`, `#000000` proximity cheek-guard), and Quiet Utility / studio `CountdownScreen`, `CallEndedScreen`, & `VoiceScriptManagerScreen` (no `'Bell MT'`, deterministic 11-bar amplitude visualizer, active clip rename sync).
- **Voice Script Manager** (`voice_scenario_store_test.dart`, `voice_script_manager_controller_test.dart`, `call_provider_recorded_voice_test.dart`, `voice_script_manager_widget_test.dart`): local CRUD, corruption tolerance, permissions, recording/preview lifecycle, mid-call guards.
- **UI, localization & assets** (`call_flow_widget_test.dart`, `feature_audit_test.dart`, `localization_and_assets_test.dart`, `ui_integration_test.dart`, `widget_test.dart`): end-to-end flows, `en`/`tl`/`ceb` 192-key parity, and responsive layout checks with vendored Roboto font metrics.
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
| `flutter-verify` | `frontend-client/` | 15m | `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test tool`, `flutter analyze --no-pub`, `dart tool/fast_test.dart --shards=4 --reporter=compact` |
| `android-build` | `frontend-client/` | 25m | Runs in parallel with `flutter-verify`; Gradle build cache (`org.gradle.caching=true`, `org.gradle.parallel=true`): `flutter build apk --debug --no-pub` |
| `python-verify` | `backend-tools/` | 10m | Conditional `pip install` (skipped when `requirements.txt` has no third-party deps), `python -m compileall scripts tests`, `python -m unittest discover -s tests -v` |
| `repo-hygiene` | repository root | 5m | `python .github/scripts/check_repo_hygiene.py` (Markdown links, forbidden secrets/artifacts, conflict markers) |

Supporting GitHub automation:
- [`.github/workflows/android-release.yml`](../../.github/workflows/android-release.yml) — Tag (`v*.*.*`) and manual `workflow_dispatch` release pipeline (runs full Flutter/Python/hygiene verification, decodes keystore from `ANDROID_KEYSTORE_BASE64`, enforces `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` on tags, builds signed R8 universal APK, ABI-split APKs, and Play Store AAB with `SHA256SUMS.txt`, cleans up the temporary keystore, and creates a draft GitHub Release).
- [`.github/pull_request_template.md`](../../.github/pull_request_template.md) — PR verification & privacy checklist.
- [`.github/dependabot.yml`](../../.github/dependabot.yml) — Weekly grouped security updates for GitHub Actions.

Maintainer operational guides:
- [**Physical Device Verification Matrix**](device-verification-matrix.md) — Hardware QA sign-off table for Android & iOS.
- [**Android Release & Signing Runbook**](release-and-signing.md) — Keystore setup, strict local signing, CI secrets, checksum/permission verification, and Play Console submission.

---

## 3. Known Limitations

- **Default persona voice tracks:** `peer_mom.mp3` and `peer_landlord.mp3` are not bundled by default; users either record voices in-app via the actionable onboarding CTA to the [Voice Script Manager](../features/voice-script-manager.md) or stage licensed tracks via `backend-tools/scripts/stage_asset.py`.
- **Launcher icon & splash branding:** Resolved in v2.3 — Android legacy (`mipmap-*/ic_launcher.png`), adaptive (`mipmap-anydpi-v26/ic_launcher.xml` + `#0B0D12` background), and cold-start dark launch splash (`launch_mascot.png`) now use the GhostBuster mascot. iOS `AppIcon` assets remain recommended for verification alongside Xcode archival.
- **Physical-device & platform matrix:** Core flows, proximity channel contracts, and R8 release builds are verified via automated tests and emulator/build checks; real-hardware execution across physical Android (API 29–35, OLED & LCD) and iOS devices is tracked in the ready-to-execute [Physical Device Verification Matrix](device-verification-matrix.md).
- **Accessibility & typography:** Primary screens (`StealthTriggerScreen`, `CountdownScreen`, `IncomingCallScreen`, `ActiveCallScreen` with and without proximity shield, `CallEndedScreen`) are verified overflow-free at `320×568` up to `2.0×` text scale in `en`/`tl`/`ceb` with localized call-screen `Semantics`; real-device TalkBack/VoiceOver audits and native `tl`/`ceb` linguistic review remain recommended before store release.
- **Background execution:** Foreground Dart timers stop when the app is backgrounded or locked (`FLAG_KEEP_SCREEN_ON` / `isIdleTimerDisabled` keeps the screen active during Stealth Blackout / countdown / ringing); optional native background `AlarmManager` scheduling is planned for v2.4.
- **Optional companion backend:** As of v2.0, the Flutter mobile UI makes **zero** network requests (local offline trilingual script templates and zero-telemetry call completion). `backend-server/` and `GhostBusterApiClient` remain in the repository strictly as an optional companion module unused by default.

---

## 4. Prioritized v2 Roadmap & Backlog

| Milestone | Status & Items |
| :--- | :--- |
| **v2.0 — Clean Baseline** | **Completed:** Strict offline-first & zero-telemetry mobile flow (removed silent HTTP calls from setup script generation and `CallEndedScreen`, keeping `backend-server/` optional/unused by default); persisted setup choices (`personaId`, `ringtoneId`, `delaySeconds`, `scriptLanguage`, `localeOverride`) via `SetupPreferencesStore`; ringtone preview on setup via `AudioService.playPreviewAsset`; actionable missing-voice onboarding banner linking to Voice Script Manager; mascot asset & root README branding (`docs/assets/ghostbuster-mascot.jpg`).<br>**Deferred (pending team sign-off):** Replace default Flutter Android/iOS launcher icons with the GhostBuster mascot icon. |
| **v2.1 — Stealth & Audio Realism** | **Completed:** Stealth Blackout Mode (`StealthBlackoutScreen` pure `#000000` OLED full-screen + `SystemUiMode.immersiveSticky` + covert double-tap arm & long-press cancel/exit + haptic confirmation + `FLAG_KEEP_SCREEN_ON` + localized `Semantics` & keyboard accessibility); earpiece-by-default vs. loudspeaker audio routing (`AudioService.setSpeakerEnabled`, `setVoiceMuted`) with transient audio-focus contexts (`AndroidAudioFocus.gainTransient`); synced ring vibration cadence (`RingVibrationController` / `HapticRingVibrationController`); configurable automatic ringing timeout (`ringingTimeoutSeconds`); optional auto-end on natural voice completion (`onVoiceComplete` + `autoEndOnVoiceComplete`); persisted v2.1 preferences via `SetupPreferencesStore` with full v1 JSON backwards compatibility. |
| **v2.2 — Customization & Fun** | **Completed:** Custom caller CRUD persisted locally via `CallerPersonaStore` (`ghostbuster.custom_callers.v1`, max 20 custom callers, curated WCAG-AA avatar color palette & initials/badges, protected built-in/Easter Egg IDs); selectable OS-style call skins (`CallScreenSkin`: `ghostbuster`, `android`, `ios`) across `IncomingCallScreen` and `ActiveCallScreen`; pure-Dart ITU-T Q.23 dial-pad DTMF tone synthesis (`DtmfSynthesizer`) via isolated `_dtmfPlayer` (`AudioService.playDtmfTone` / `CallProvider.playDtmfDigit`); **Hacktoberfest Cebu 2026 Easter Egg Pack** (5-tap logo unlock + persisted toggle + 3 fictional trilingual comedy callers & scripts); localized call-screen `Semantics` across `en`/`tl`/`ceb` (178 ARB keys at 100% parity); and `320×568 @ 2.0×` text-scale overflow fixes across primary screens. |
| **v2.3 — Hardware & Release Readiness** | **Completed (code & release automation + real-phone hardening):** Native Android (`Sensor.TYPE_PROXIMITY` + `EventChannel("ghostbuster/proximity")` + `0.01f`/`BRIGHTNESS_OVERRIDE_NONE` + `ghostbuster/audio` call routing & `Vibrator` cadence in `MainActivity.kt`) & iOS (`UIDevice` proximity + `isIdleTimerDisabled` in `AppDelegate.swift`) bridges; Flutter `ProximitySensorController` / `PlatformProximitySensorController`, `CallProvider.isProximityNear` (active earpiece calls only), and `ActiveCallScreen` touch-absorbing `#000000` cheek-guard shield with `semanticsProximityScreenDimmed` across `en`/`tl`/`ceb` (190 ARB keys at 100% parity); GhostBuster mascot Android legacy & adaptive icons (`#0B0D12`), dark launch splash (`launch_mascot.png`), and `2.3.0+1` version bump; signed R8/ProGuard Android build (`key.properties` / `GHOSTBUSTER_KEYSTORE_*`, `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` strict guard, `check_repo_hygiene.py` `key.properties` block) and tag-driven `.github/workflows/android-release.yml` pipeline (universal APK, ABI-split APKs, AAB, `SHA256SUMS.txt`, draft GitHub Release); plus [Physical Device Verification Matrix](device-verification-matrix.md) and [Android Release & Signing Runbook](release-and-signing.md) ready for hardware QA sign-off. |
| **v2.5 — Quiet Utility UI/UX Redesign** | **Completed:** Matte Obsidian (dark) & Crisp Paper (light) `GhostPalette` redesign; streamlined Setup screen (compact header with flat 5-tap `GhostLogo`, App Language & Theme pickers, inset Caller hero row, Delay strip, unified Audio group with Ringtone + on-device Voice Recording active clip name & Clear, Call Behavior, and pinned bottom Arm + Stealth Blackout dock; removing non-audible text/AI script editor, Situation/Event, Script Language, and manual Call Screen Style picker); unified platform-adaptive realistic dark `IncomingCallScreen` (dual-circle Decline/Answer) & `ActiveCallScreen` (clean caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout bar + backspace on DTMF keypad, red End Call button, zero `EmergencyScriptCard`, `#000000` proximity cheek-guard); Quiet Utility / studio `CountdownScreen`, `CallEndedScreen`, & `VoiceScriptManagerScreen` (no `'Bell MT'`, deterministic 11-bar amplitude visualizer, active clip rename sync); and 192 ARB keys at 100% parity across `en`/`tl`/`ceb` verified in `test/v25_ui_redesign_test.dart`. |
| **v2.4 — Optional Background Escape Trigger** | **Planned:** Optional native Android background trigger (`AlarmManager` + full-screen intent) so armed countdowns can fire even after screen-off/backgrounding, gated on an explicit Google Play `USE_FULL_SCREEN_INTENT` policy & permission review. |
