# GhostBuster Real-Phone Hardening & Full-Audit Fix Design

**Date:** 2026-12-14  
**Scope:** Full-system functional hardening ahead of physical USB Android testing and v2.3 release  
**Target Platform Focus:** Physical Android devices (API 29–35, 360dp–424dp viewports, OPPO/ColorOS & stock Android), preserving iOS & Web graceful degradation

---

## 1. Intent & Why

Our full-system functional audit (cross-checked against the installed `audioplayers_android 5.3.0` and `record_android 2.2.0` plugin internals and a live USB debug run on an OPPO `CPH2591`) uncovered 9 High-Risk physical-phone bugs and a set of Medium-Risk UX, localization, theme, and companion-tool gaps. Most notably, answering a recorded call on real hardware raced `stopAll()` against `playVoiceFile()`, toggling Speaker restarted playback from `00:00` and leaked Android `MODE_IN_COMMUNICATION`, incoming calls produced weak or silent vibration in Vibrate mode, accidental Android Back gestures terminated active calls, and Voice Script Manager leaked orphaned `.m4a` files while leaving `"No voice recording"` warnings stuck on screen.

The goal of this design is to make every core GhostBuster escape-call flow feel indistinguishable from a real phone call on physical Android hardware, while keeping the app 100% offline-first, privacy-hardened, accessible, and clean across `en`/`tl`/`ceb`.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- Seamless earpiece ↔ loudspeaker switching mid-call with **zero playback restart** and automatic restoration of Android `AudioManager.MODE_NORMAL` when calls end or abort.
- Reliable phone-ring vibration cadence in Normal and Vibrate modes using native Android `Vibrator` / `VibrationEffect`.
- Race-free `answerCall()` audio sequencing, auto-resetting preview Play/Stop controls, and rapid-tap-safe DTMF playback.
- Privacy-safe local storage (`android:allowBackup="false"`), real `permanentlyDenied` microphone UX with an **Open Settings** CTA, zero orphaned `.m4a` files, and complete recorded-voice readiness/clear/delete synchronization.
- Accidental-Back protection (`PopScope`) across all simulation screens and clean 4-button dialer layout on 360dp–375dp Android phones (while preserving `320×568 @ 2.0×` overflow safety).
- Complete trilingual localization (`en`/`tl`/`ceb` 100% key parity), Light/Dark theme & navigation-bar contrast accuracy, and synced `backend-server/` metadata & `.wav` synthesis invocation.

### Non-Goals
- Bundling spoken voice MP3/WAV tracks in the APK (user explicitly chose Option A: zero bundled voices, polished Voice Script Manager).
- Native Android background `AlarmManager` / `USE_FULL_SCREEN_INTENT` triggers (deferred to v2.4).
- Implementing AI voice cloning in `backend-tools/scripts/clone_peer.py` (remains a documented stub).
- Adding `INTERNET` permission to `src/main/AndroidManifest.xml` (release builds remain 100% offline; dev-only `INTERNET` lives strictly in `src/debug/` and `src/profile/`).

### Anti-Goals
- Never add runtime permission popups beyond the existing microphone prompt.
- Never add new third-party packages to `pubspec.yaml` (`permission_handler` is already installed).
- Never break existing `320×568 @ 2.0×` text-scale overflow guarantees or existing CI ruleset checks.

---

## 3. Global Constraints

- **Offline-first & zero-telemetry:** `frontend-client/android/app/src/main/AndroidManifest.xml` must declare **only** `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `VIBRATE` — never `INTERNET` or `ACCESS_NETWORK_STATE` — and must set `android:allowBackup="false"` on `<application>`.
- **Zero new pub dependencies:** Reuse existing Flutter SDK, `permission_handler`, `record`, `audioplayers`, and native Android/iOS APIs.
- **Toolchain floors:** Flutter `3.47.7`, Dart `>=3.0.0 <4.0.0`, Java 17+, AGP 9 Built-in Kotlin (`android.builtInKotlin=true`).
- **Localization parity:** Every new or updated UI/accessibility string must exist identically in `app_en.arb`, `app_tl.arb`, and `app_ceb.arb`, regenerated via `flutter gen-l10n`.
- **Brand & award consistency:** Any award reference uses `Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)`.

---

## 4. Approaches Considered

1. **Approach 1 — Single Cohesive Hardening Plan with Native `ghostbuster/audio` Bridge (Selected):**
   - Adds a focused `ghostbuster/audio` MethodChannel in `MainActivity.kt` backed by Android `AudioManager` and `Vibrator` (`MODIFY_AUDIO_SETTINGS` + `VIBRATE`), paired with injectable Dart controllers (`CallAudioRouteController` + `PlatformRingVibrationController`).
   - Lands all High- and Medium-Risk fixes across native audio, Flutter audio/lifecycle, Voice Script Manager, UI/l10n/theme, and `backend-server/` in one unified spec & implementation plan so a single physical USB test pass verifies the complete system.
2. **Approach 2 — Two-Pass Split (USB Blockers First, Polish & Companion Second):**
   - Uses the same technical architecture split across two sequential plans/PRs. Rejected because the Medium-Risk items touch the same screens (`StealthTriggerScreen`, `CountdownScreen`, `ActiveCallScreen`, `VoiceScriptManagerScreen`) and splitting would force double USB re-testing and extra branch overhead.
3. **Pure-Flutter Workaround (Dropped):**
   - Seeking/resuming `audioplayers` on speaker toggle and keeping `HapticFeedback.heavyImpact()` fails to eliminate audio stutter, leaks `MODE_IN_COMMUNICATION`, and fails in Vibrate mode — contradicting the user's Option A decision.

---

## 5. Detailed Design by Subsystem

### Subsystem A — Native Android Audio Routing, Ring Vibration & Privacy Manifest
**Files:** `AndroidManifest.xml`, `MainActivity.kt`, `device_services.dart`, `audio_service.dart`, `call_provider.dart`

1. **Manifest (`frontend-client/android/app/src/main/AndroidManifest.xml`):**
   - Add `<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />` and `<uses-permission android:name="android.permission.VIBRATE" />` (normal permissions; zero runtime dialogs).
   - Set `android:allowBackup="false"` on `<application>` so Android Auto Backup never uploads private `voice_scenarios/*.m4a` recordings or saved caller data.
2. **Native Android `MethodChannel("ghostbuster/audio")` (`MainActivity.kt`):**
   - `setCallAudioRoute(route: String)`:
     - `'earpiece'`: sets `AudioManager.mode = MODE_IN_COMMUNICATION`; on API 31+ selects `AudioDeviceInfo.TYPE_BUILTIN_EARPIECE` via `setCommunicationDevice(...)` (clearing any speaker device); on API <31 sets `isSpeakerphoneOn = false`.
     - `'speaker'`: sets `AudioManager.mode = MODE_IN_COMMUNICATION`; on API 31+ selects `AudioDeviceInfo.TYPE_BUILTIN_SPEAKER` via `setCommunicationDevice(...)`; on API <31 sets `isSpeakerphoneOn = true`.
     - `'normal'`: on API 31+ calls `clearCommunicationDevice()`; on API <31 sets `isSpeakerphoneOn = false`; sets `AudioManager.mode = MODE_NORMAL`.
   - `startRingVibration()` / `stopRingVibration()`:
     - Uses `VibratorManager` (API 31+) or `Context.VIBRATOR_SERVICE` (API <31) to run a repeating phone-ring waveform `longArrayOf(0L, 500L, 700L)` (repeat index `0`) with ringtone vibration attributes (`VibrationAttributes.USAGE_RINGTONE` on API 33+, `AudioAttributes.USAGE_NOTIFICATION_RINGTONE` on API 26–32), only when `AudioManager.ringerMode != RINGER_MODE_SILENT` (respects Silent/DND while working in Normal and Vibrate modes).
     - `stopRingVibration()` cancels vibration immediately.
   - Lifecycle cleanup: `onDestroy()` always calls `stopRingVibration()` and `setCallAudioRoute("normal")` so global `AudioManager` state never leaks if the activity is killed.
3. **Dart Device Controllers (`device_services.dart`):**
   - `enum CallAudioRoute { normal, earpiece, speaker }`
   - `abstract class CallAudioRouteController { Future<void> setRoute(CallAudioRoute route); }`
   - `PlatformCallAudioRouteController` invokes `ghostbuster/audio` `setCallAudioRoute` best-effort (guarding `ServicesBinding` and swallowing `MissingPluginException` / `PlatformException`).
   - `PlatformRingVibrationController implements RingVibrationController`: invokes `ghostbuster/audio` `startRingVibration` / `stopRingVibration`; if the platform returns `MissingPluginException` (e.g., iOS, web, desktop, or tests without channel mocks), falls back cleanly to `HapticRingVibrationController`. *(Design call: `CallProvider` defaults to `PlatformRingVibrationController` in production while keeping `HapticRingVibrationController` injectable for unit tests.)*
4. **Audio Sequencing, Speaker Switching, Previews & DTMF (`audio_service.dart`, `call_provider.dart`):**
   - **No-restart mid-call speaker switching:** `AudioService` accepts an optional `CallAudioRouteController? routeController` (defaulting to `PlatformCallAudioRouteController()`). When `playPeerAudio` / `playVoiceFile` starts, it configures `_voicePlayer`'s `AudioContext` once (`voiceCommunication` / `inCommunication`) and calls `routeController.setRoute(isSpeakerOn ? speaker : earpiece)`. When `setSpeakerEnabled(enabled)` is called mid-call, `AudioService` updates `_isSpeakerOn` and calls `routeController.setRoute(enabled ? speaker : earpiece)` (and updates `_dtmfPlayer` context only when idle) **without calling `_voicePlayer.setAudioContext(...)` while playing**, eliminating the `WrappedPlayer` stop-and-restart-from-`00:00` bug. On non-Android platforms (iOS), `_voicePlayer.setAudioContext(...)` fallback remains supported only when the platform lacks the Android route channel.
   - **Global audio reset:** `AudioService.stopAll()` and `dispose()` always call `routeController.setRoute(CallAudioRoute.normal)` so hardware volume buttons immediately control Media/Ring volume again.
   - **Eliminate `answerCall()` race:** `CallProvider.answerCall()` no longer fires an unawaited `stopAll()` in parallel with `playVoiceFile()` / `playPeerAudio()`. Because `AudioService.playVoiceFile()` and `playPeerAudio()` already stop the ringtone internally before starting voice playback, `answerCall()` calls **only** `playVoiceFile()` / `playPeerAudio()` when a voice source exists, and calls `stopAll()` only when answering silently (no voice source). Additionally, `AudioService` serializes voice/ringtone stop-and-start transitions via its generation token so stale stops can never cancel newer playback.
   - **Error flag cleanup:** Reset `_isRingtonePlaying = false` / `_isVoicePlaying = false` inside `catch` blocks whenever `play(...)` throws (e.g., unbundled `peer_mom.mp3`).
   - **Preview completion & loudspeaker context:** `_previewPlayer` configures a clean loudspeaker `media` `AudioContext`, listens to `_previewPlayer.onPlayerComplete`, resets `_isPreviewPlaying = false`, and emits on a new `Stream<void> get onPreviewComplete` on `AudioServiceBase` so both Setup ringtone previews and Voice Manager clip previews automatically revert from Stop → Play when playback ends naturally.
   - **DTMF rapid-tap safety:** Add a `_dtmfGeneration` guard in `playDtmfTone()` and call `await _dtmfPlayer.stop()` safely before `play(BytesSource(...))` so overlapping `onPlayerComplete` events from a prior 140 ms tone cannot drop the next tapped digit.

---

### Subsystem B — Voice Script Manager, Permissions & Recorded-Voice State
**Files:** `voice_recorder.dart`, `voice_scenario_store.dart`, `voice_script_manager_controller.dart`, `voice_script_manager_screen.dart`, `call_provider.dart`, `stealth_trigger.dart`

1. **Real `permanentlyDenied` Mic Permission (`voice_recorder.dart`, `voice_script_manager_screen.dart`):**
   - Inject an optional permission callback in `VoiceRecorder` whose default uses `package:permission_handler` (`Permission.microphone.status` / `.request()`), mapping `isGranted`/`isLimited` → `granted`, `isPermanentlyDenied`/`isRestricted` → `permanentlyDenied`, else `denied`.
   - When `VoiceScriptManagerController` hits `permanentlyDenied`, display the localized `voiceMicDeniedForever` banner with an **Open Settings** button calling `openAppSettings()` (injectable callback for tests).
2. **Disable Bluetooth SCO Hijack (`voice_recorder.dart`):**
   - Set `androidConfig: AndroidRecordConfig(manageBluetooth: false)` in `VoiceRecorder._config` so connected Bluetooth headsets do not trigger HFP SCO negotiation delays or low-rate mic capture.
3. **Zero Orphaned `.m4a` Files & Accurate Duration (`voice_script_manager_controller.dart`):**
   - Delete `_pendingFilePath` from disk on `retake()`, on `cancelRecording()` when in `ManagerPhase.review`, and in `dispose()` (calling `_recorder.cancel()` if still recording, or deleting `_pendingFilePath` if unsaved in review).
   - Stop active preview (`_audio.stopPreview()` + clear `_previewingId`) before starting a recording, and guard `startRecording()` with an in-flight `_isStartingRecording` flag so double-taps cannot leak native recorder sessions or `_ampSub`.
   - Track elapsed recording time with a `Stopwatch` (paused/resumed in sync with verified `_recorder.pause()` / `_recorder.resume()` return success) so sub-second clips do not save as `00:00`.
   - Subscribe to `_audio.onPreviewComplete` to automatically clear `_previewingId` and notify listeners.
4. **Serialized `VoiceScenarioStore` (`voice_scenario_store.dart`):**
   - Serialize `upsert`, `rename`, and `delete` through an internal Future tail queue (same pattern as `CallerPersonaStore`), and expose a helper (or filter/flag) so missing backing `.m4a` files are detected cleanly.
5. **Recorded-Voice Readiness, Clear & Delete Sync (`call_provider.dart`, `stealth_trigger.dart`, `voice_script_manager_screen.dart`):**
   - `CallProvider.refreshAudioReadiness()` accepts an injectable `FileExistsProbe` (defaulting to `(path) => File(path).exists()`): when `usesRecordedVoice` is true and the recorded file exists, `voiceAvailable = true` (clearing the `"No voice recording for this caller"` banner immediately). If the file no longer exists on disk, `refreshAudioReadiness()` clears the stale recorded-voice selection and falls back to probing the persona asset.
   - `StealthTriggerScreen` displays a one-tap **Clear** button on the selected recorded-voice pill calling `CallProvider.clearRecordedVoice()` (followed by `refreshAudioReadiness()`).
   - When a scenario is deleted inside `VoiceScriptManagerScreen` whose `id == CallProvider.selectedVoiceScenarioId`, `VoiceScriptManagerScreen` (or `_openVoiceManager` on return) immediately calls `CallProvider.clearRecordedVoice()`.
6. **Voice Script Manager Layout & Controller Hygiene (`voice_script_manager_screen.dart`):**
   - Wrap `_RecordingView` and `_ReviewView` bodies in `SingleChildScrollView` so landscape and `2.0×` font scales never overflow.
   - Convert `_showNameSheet` into a proper `StatefulWidget` (`_ScenarioNameSheet`) that owns and disposes its `TextEditingController`s, wraps content in `SafeArea` + `SingleChildScrollView`, and validates that the scenario name is non-empty (showing localized inline validation instead of silently saving `'Untitled'`).

---

### Subsystem C — Call Screen Navigation (`PopScope`), Layout, Theme & Localization
**Files:** `screen_preview_host.dart`, `countdown_screen.dart`, `incoming_call_ui.dart`, `active_call_ui.dart`, `call_ended_screen.dart`, `stealth_trigger.dart`, `stealth_blackout_screen.dart`, `slide_button.dart`, `app_theme.dart`, `l10n/app_{en,tl,ceb}.arb`

1. **Android Back Button (`PopScope`) Protection:**
   - `CountdownScreen`: `PopScope(canPop: false)` calls `onCancel()` (returns to Setup cleanly instead of exiting app).
   - `IncomingCallScreen`: `PopScope(canPop: false)` absorbs Back while ringing so accidental edge swipes cannot kill or decline the call.
   - `ActiveCallScreen`: `PopScope(canPop: false)` absorbs Back while active so cheek/edge swipes while dimmed cannot drop the simulated call.
   - `CallEndedScreen`: `PopScope(canPop: false)` calls `onReturnToSetup()` instead of exiting app.
   - `VoiceScriptManagerScreen`: `PopScope` intercepts Back during `recording`/`review`, cleans up the unsaved recording/temp file, and returns to the list/pops cleanly.
2. **Active Call 4-Button Row on 360dp–375dp Phones (`active_call_ui.dart`, `call_screen_components.dart`):**
   - When `MediaQuery.textScalerOf(context).scale(1.0) <= 1.35`, lay out the 4 primary call controls (`Mute`, `Keypad`, `Speaker`, `Script`) in a single even 4-column `Row` (`Expanded` tiles) so all 4 buttons fit cleanly on one dialer row across 360dp–375dp phones; above `1.35×` text scale, fall back to `Wrap` so `320×568 @ 2.0×` remains overflow-free.
3. **Countdown Header, `SlideButton` & Setup Ergonomics:**
   - Remove the two non-interactive `Icons.menu_rounded` and `Icons.more_horiz_rounded` icons from `_CountdownHeader` (`countdown_screen.dart`) and center the localized stealth status header cleanly.
   - Add `onHorizontalDragCancel` to `SlideButton` (`slide_button.dart`) so interrupted drags reset the thumb smoothly to `0.0`.
   - Subscribe `StealthTriggerScreen` to `AudioService.onPreviewComplete` so the ringtone preview Stop button resets automatically when a ringtone clip finishes.
   - In `StealthTriggerScreen` & `CallProvider`:
     - Auto-dismiss the parent `Choose caller` sheet right after creating a new custom caller.
     - *(Design call)* Centralize the default localized escape scripts (`en`, `tl`, `ceb`) on `CallSession.defaultScriptForLanguage(languageCode)` so switching away from an Easter Egg persona, disabling the Easter Egg pack, deleting a custom caller with a preset script, or changing script language while still on a default/preset script resets both `_scriptController` and `CallProvider.voiceScriptText` to the **active `languageCode`'s default script** (updating `test/v22_customization_test.dart` where disabling the pack in `'tl'` previously asserted English fallback).
     - Widen `_SectionCard` title flex and enforce `minHeight: 48` on `_SelectionChip` for WCAG tap targets.
4. **Theme & System Navigation Bar Contrast (`app_theme.dart`, `stealth_blackout_screen.dart`, `screen_preview_host.dart`):**
   - Update `GhostTheme.dark()` `colorScheme.primary` from `#3B82F6` to `GhostPalette.dark.accent` (`#8BC49A`).
   - On `StealthBlackoutScreen.dispose()`, restore `SystemUiMode.manual(overlays: SystemUiOverlay.values)` instead of mutating the app into `SystemUiMode.edgeToEdge`.
   - Wrap non-call screens in `ScreenPreviewHost` with a theme-aware `AnnotatedRegion<SystemUiOverlayStyle>` (`Brightness.dark` icons on Light Mode `#F3F6F3` nav/status bars; `Brightness.light` icons on Dark Mode `#0B0D12` bars) so Light Mode never ends up with invisible white navigation icons.
5. **Localization Completeness (`app_en.arb`, `app_tl.arb`, `app_ceb.arb`):**
   - Add/wire localized keys for:
     - Countdown header (`countdownBannerBrand` / `countdownBannerStealth` replacing `'PHANTOM EXIT · '` / `'STEALTH ACTIVE'`)
     - Custom caller save failure (`customCallerSaveFailed`)
     - Short duration units (`unitSecondsShort`, `unitMinutesShort` — e.g. `sec`/`min` in `en`, `seg`/`min` in `tl`/`ceb`)
     - Built-in persona display names using existing `personaLandlord` / `personaOffice` keys + Easter Egg relationship tags
     - Voice Manager **Open Settings** CTA (`voiceOpenSettings`), empty-name validation (`voiceNameRequired`), and Setup **Clear** recording action (`setupClearRecordedVoice`)
   - Fix `app_ceb.arb` `setupDelayCustom` from `"Pasahon"` → `"Pinasahi"` and normalize button label capitalization in `tl`/`ceb`.

---

### Subsystem D — Optional Companion Backend Sync
**Files:** `backend-server/app/services/persona_service.py`, `backend-server/app/services/audio_service.py`, `backend-server/app/routers/audio.py`, `backend-server/tests/test_personas.py`, `backend-server/tests/test_audio.py`, `frontend-client/lib/services/api_client.dart`

- Sync `DEFAULT_PERSONAS` in `backend-server/app/services/persona_service.py` and `_localDefaultPersonas()` in `frontend-client/lib/services/api_client.dart` to Flutter's exact 3 built-in persona IDs (`'riley_morgan'`, `'landlord'`, `'work_boss'` — keeping `'work_boss'` so persisted `SetupPreferences` and existing tests stay 100% compatible) with current bundled ringtone IDs (`telephone`, `classic`, `modern1`), updating `backend-server/tests/test_personas.py` accordingly.
- *(Design call)* Fix `backend-server/app/services/audio_service.py` and `backend-server/app/routers/audio.py`:
  - Default output filename extension to `.wav`, normalize safe `.mp3` / extensionless basenames to `.wav` (preserving HTTP `200` compatibility for existing `.mp3` callers while satisfying `backend-tools/scripts/text_to_speech.py`'s `.wav`-only check), and reject invalid/traversal filenames with HTTP `400` via a distinct exception class (keeping HTTP `403` strictly for missing `authorized_voice` consent).
  - Replace obsolete virtual ringtone entries (`ringtone_ios.mp3`, `ringtone_android.mp3`) with the 5 bundled ringtones (`ringtone_telephone.mp3`, `ringtone_ringing.mp3`, `ringtone_classic.mp3`, `ringtone_modern1.mp3`, `ringtone_modern2.mp3`), and update `backend-server/tests/test_audio.py`.
- Keep `backend-tools/scripts/clone_peer.py` untouched as a documented stub.

---

## 6. What Is Left to the Builder

- Exact Flutter ARB key naming conventions (matching existing `camelCase` prefixes in `app_en.arb`).
- Exact helper decomposition inside `MainActivity.kt` (e.g., extracting an `AudioRouteManager` / `RingVibrationHelper` or clean private methods in `MainActivity.kt`).
- Exact widget/unit test file organization (extending existing `v21`/`v22`/`v23` tests or adding focused `v24_phone_hardening_*_test.dart` suites).
