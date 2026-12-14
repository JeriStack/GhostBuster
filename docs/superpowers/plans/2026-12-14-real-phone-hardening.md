# GhostBuster Real-Phone Hardening & Full-Audit Fix Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate all 9 High-Risk physical-Android runtime bugs and Medium-Risk UX, localization, theme, and companion-backend gaps identified in the full-system audit so GhostBuster behaves reliably like a real phone call on physical USB Android hardware.

**Architecture:** Introduce a dedicated native Android `ghostbuster/audio` MethodChannel in `MainActivity.kt` (`AudioManager` seamless earpiece/speaker/normal routing + `Vibrator`/`VibrationEffect` ring cadence) paired with injectable Dart controllers in `device_services.dart`, eliminating `audioplayers_android`'s mid-call playback restart and `MODE_IN_COMMUNICATION` leak. Harden `AudioService` and `CallProvider` against async playback races, fix Voice Script Manager permissions/file-leaks/readiness sync, add `PopScope` and responsive 360dp/theme/l10n polish across all screens, and sync the optional `backend-server/` catalog and `.wav` synthesis endpoint.

**Tech Stack:** Flutter `3.47.7` (Dart `>=3.0.0 <4.0.0`), Kotlin (AGP 9 Built-in Kotlin, JVM 17), `audioplayers` `6.8.1`, `record` `7.1.2`, `permission_handler` `11.3.1`, Python `3.11` / FastAPI (`backend-server/`).

**Spec:** [2026-12-14-real-phone-hardening-design.md](../specs/2026-12-14-real-phone-hardening-design.md)

## Global Constraints

- **Offline-first & zero-telemetry:** `frontend-client/android/app/src/main/AndroidManifest.xml` must declare **only** `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `VIBRATE` — never `INTERNET` or `ACCESS_NETWORK_STATE` — and must set `android:allowBackup="false"` on `<application>`. Dev-only `INTERNET` remains strictly in `src/debug/AndroidManifest.xml` and `src/profile/AndroidManifest.xml`.
- **Zero new pub dependencies:** Do not add packages to `frontend-client/pubspec.yaml` (`permission_handler` is already installed).
- **Toolchain floors:** Flutter `3.47.7`, Dart `>=3.0.0 <4.0.0`, Java 17+, AGP 9 Built-in Kotlin (`android.builtInKotlin=true`, no `kotlin-android` plugin).
- **Localization parity:** Every new or updated UI/accessibility string must exist identically in `app_en.arb`, `app_tl.arb`, and `app_ceb.arb`, regenerated via `flutter gen-l10n`.
- **Layout & CI compatibility:** Preserve `320×568 @ 2.0×` text-scale overflow safety across primary screens and preserve all 4 required GitHub Actions CI job names.
- **Brand & award consistency:** Any award reference uses `Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)`.

## Review Focus

1. **Mid-call speaker toggle restarting voice or leaking `MODE_IN_COMMUNICATION`:** Toggling Speaker ON/OFF while voice audio is playing must route through `CallAudioRouteController` without calling `_voicePlayer.setAudioContext(...)` mid-playback, and `stopAll()`/`dispose()`/`MainActivity.onDestroy()` must always restore `CallAudioRoute.normal`. *(Pinned in Task 1 & Task 2 tests.)*
2. **`answerCall()` race stopping newly started recorded voice:** Answering a ringing call with a recorded voice or asset must stop the ringtone before starting voice playback in a single serialized path — never firing an unawaited `stopAll()` concurrently with `playVoiceFile()`. *(Pinned in Task 2 tests.)*
3. **Orphaned `.m4a` files & stale deleted-recording references:** Retaking, cancelling from review, pressing Back while recording, or deleting the currently selected recording must delete unsaved temp files and clear `CallProvider`'s selected recording + refresh the setup audio readiness banner. *(Pinned in Task 3 tests.)*
4. **Accidental Android Back swipe killing active calls & 360dp button wrapping:** Pressing Back on Countdown/Ended must return cleanly to Setup, Back on Incoming/Active must be absorbed (`canPop: false`), and all 4 Active Call buttons (`Mute`, `Keypad`, `Speaker`, `Script`) must render on 1 row at 360dp (`1.0×` scale) without overflowing at `320×568 @ 2.0×`. *(Pinned in Task 4 tests.)*
5. **Sticky Easter Egg script & Light Mode invisible nav bar icons:** Switching off an Easter Egg caller in `tl`/`ceb` must reset the script to the active language's default (not English or comedy text), and exiting `StealthBlackoutScreen` in Light Mode must restore dark navigation-bar icons on a light bar. *(Pinned in Task 4 & Task 5 tests.)*

## File Structure

- **Modify:** `frontend-client/android/app/src/main/AndroidManifest.xml` — Add `MODIFY_AUDIO_SETTINGS`, `VIBRATE`, and `android:allowBackup="false"`.
- **Modify:** `frontend-client/android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt` — Add `MethodChannel("ghostbuster/audio")` (`setCallAudioRoute`, `startRingVibration`, `stopRingVibration`) and `onDestroy()` cleanup.
- **Modify:** `frontend-client/lib/services/device_services.dart` — Add `CallAudioRoute`, `CallAudioRouteController`, `PlatformCallAudioRouteController`, and `PlatformRingVibrationController` (with `HapticRingVibrationController` fallback).
- **Modify:** `frontend-client/lib/services/audio_service.dart` — Inject `CallAudioRouteController`, seamless mid-call `setSpeakerEnabled`, `stopAll()`/`dispose()` route reset, `onPreviewComplete` stream + loudspeaker `_previewPlayer` context, `catch` playing-flag resets, and rapid DTMF guard.
- **Modify:** `frontend-client/lib/providers/call_provider.dart` — Default `PlatformRingVibrationController`, race-free `answerCall()`, `FileExistsProbe` in `refreshAudioReadiness()`, and localized default script reset via `CallSession.defaultScriptForLanguage`.
- **Modify:** `frontend-client/lib/models/call_state.dart` — Add `CallSession.defaultScriptForLanguage(String languageCode)` and `CallSession.isDefaultScript(String text)`.
- **Modify:** `frontend-client/lib/services/voice_recorder.dart` — Wire `permission_handler` for `permanentlyDenied`, `openSettings` helper, and `AndroidRecordConfig(manageBluetooth: false)`.
- **Modify:** `frontend-client/lib/services/voice_scenario_store.dart` — Serialize mutations via async queue and add file-existence check helper.
- **Modify:** `frontend-client/lib/providers/voice_script_manager_controller.dart` — Clean up temp `.m4a` on `retake()`/`cancelRecording()`/`dispose()`, stop preview & guard double-tap on `startRecording()`, `Stopwatch` elapsed duration, verified pause/resume, and `onPreviewComplete` listener.
- **Modify:** `frontend-client/lib/screens/voice_script_manager_screen.dart` — **Open Settings** CTA, `PopScope` recording/review cleanup, scrollable `_RecordingView`/`_ReviewView`, `_ScenarioNameSheet` `StatefulWidget` with disposal & validation, and `CallProvider.clearRecordedVoice()` sync on delete.
- **Modify:** `frontend-client/lib/screens/screen_preview_host.dart` — Theme-aware `AnnotatedRegion<SystemUiOverlayStyle>` for Light/Dark nav & status bars.
- **Modify:** `frontend-client/lib/screens/countdown_screen.dart` — `PopScope` → `onCancel()`, remove dead header icons, wire localized banner.
- **Modify:** `frontend-client/lib/screens/incoming_call_ui.dart` — `PopScope(canPop: false)`.
- **Modify:** `frontend-client/lib/screens/active_call_ui.dart` & `frontend-client/lib/widgets/call_screen_components.dart` — `PopScope(canPop: false)` and responsive 4-column `Row` (`<= 1.35×` scale) / `Wrap` (`> 1.35×` scale).
- **Modify:** `frontend-client/lib/screens/call_ended_screen.dart` — `PopScope` → `onReturnToSetup()`.
- **Modify:** `frontend-client/lib/screens/stealth_blackout_screen.dart` — Restore `SystemUiMode.manual(overlays: SystemUiOverlay.values)` on dispose.
- **Modify:** `frontend-client/lib/screens/stealth_trigger.dart` — Recorded-voice **Clear** button, `onPreviewComplete` listener, auto-close parent caller picker after create, localized default script sync, `_SectionCard` header flex, `_SelectionChip` `minHeight: 48`, localized strings.
- **Modify:** `frontend-client/lib/widgets/slide_button.dart` — Add `onHorizontalDragCancel` snap-back.
- **Modify:** `frontend-client/lib/theme/app_theme.dart` — Align Dark Mode `colorScheme.primary` to `GhostPalette.dark.accent` (`#8BC49A`).
- **Modify:** `frontend-client/lib/l10n/app_{en,tl,ceb}.arb` (+ `flutter gen-l10n`) — Complete localization & `ceb` typo/casing fixes.
- **Modify:** `backend-server/app/services/persona_service.py`, `backend-server/app/services/audio_service.py`, `backend-server/app/routers/audio.py`, `backend-server/tests/test_personas.py`, `backend-server/tests/test_audio.py`, `frontend-client/lib/services/api_client.dart` — Sync 3 default personas (`riley_morgan`, `landlord`, `work_boss`), 5 bundled ringtones, and `.wav` normalization / `400` validation.
- **Modify/Create Tests:** `frontend-client/test/helpers/audio_fakes.dart`, `call_state_machine_test.dart`, `localization_and_assets_test.dart`, `ui_integration_test.dart`, `v22_customization_test.dart`, `v23_release_guards_test.dart`, `api_client_test.dart`, plus new `v24_phone_audio_hardening_test.dart`, `v24_voice_manager_hardening_test.dart`, and `v24_ui_navigation_hardening_test.dart`.

---

### Task 1: Native Android Audio Route, Ring Vibration & Privacy Manifest

**Files:**
- Modify: `frontend-client/android/app/src/main/AndroidManifest.xml:1-29`
- Modify: `frontend-client/android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt:1-175`
- Modify: `frontend-client/lib/services/device_services.dart:1-116`
- Modify: `frontend-client/test/v23_release_guards_test.dart:28-75`
- Create: `frontend-client/test/v24_phone_audio_hardening_test.dart`

**Interfaces:**
- Produces (MethodChannel `'ghostbuster/audio'`):
  - `'setCallAudioRoute'` (arg: `'normal' | 'earpiece' | 'speaker'`) → `void`
  - `'startRingVibration'` → `bool` (`true` if started/handled on device, `false` if no vibrator)
  - `'stopRingVibration'` → `void`
- Produces (`frontend-client/lib/services/device_services.dart`):
  - `enum CallAudioRoute { normal, earpiece, speaker }`
  - `abstract class CallAudioRouteController { Future<void> setRoute(CallAudioRoute route); }`
  - `class PlatformCallAudioRouteController implements CallAudioRouteController`
  - `class PlatformRingVibrationController implements RingVibrationController` (optional fallback `RingVibrationController? fallback`)

- [ ] **Step 1: Write the failing manifest, native channel, and Dart controller tests**

1. Update `frontend-client/test/v23_release_guards_test.dart` to assert:
   - `src/main/AndroidManifest.xml` declares `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `VIBRATE`, and `android:allowBackup="false"`, and never declares `INTERNET` or `ACCESS_NETWORK_STATE`.
   - `MainActivity.kt` registers `ghostbuster/audio`, handles `setCallAudioRoute`, `startRingVibration`, `stopRingVibration`, references `MODE_IN_COMMUNICATION`, `MODE_NORMAL`, `setCommunicationDevice`, `VibrationEffect.createWaveform`, and restores `normal` + stops vibration in `onDestroy()`.
2. Create `frontend-client/test/v24_phone_audio_hardening_test.dart` testing:
   - `PlatformCallAudioRouteController.setRoute(...)` invokes `'setCallAudioRoute'` on `'ghostbuster/audio'` with `'earpiece'`, `'speaker'`, `'normal'`, and swallows `MissingPluginException` cleanly without throwing.
   - `PlatformRingVibrationController.startRingingVibration()` invokes `'startRingVibration'` on `'ghostbuster/audio'`; `stop()` and `dispose()` invoke `'stopRingVibration'`; when `'ghostbuster/audio'` throws `MissingPluginException` or returns `false`, it falls back automatically to the injected fallback `RingVibrationController` and stops/disposes it cleanly.

- [ ] **Step 2: Run tests to verify they fail**

Run (from `frontend-client/`): `flutter test --no-pub test/v23_release_guards_test.dart test/v24_phone_audio_hardening_test.dart`
Expected: FAIL on missing `MODIFY_AUDIO_SETTINGS`, `VIBRATE`, `allowBackup="false"`, `ghostbuster/audio`, `CallAudioRouteController`, and `PlatformRingVibrationController`.

- [ ] **Step 3: Update `AndroidManifest.xml` and implement `ghostbuster/audio` in `MainActivity.kt`**

- In `frontend-client/android/app/src/main/AndroidManifest.xml`:
  - Add `<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />` and `<uses-permission android:name="android.permission.VIBRATE" />`.
  - Add `android:allowBackup="false"` on `<application>`.
- In `frontend-client/android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt`:
  - Register `MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ghostbuster/audio")`:
    - `"setCallAudioRoute"` → switch on `call.arguments as? String`:
      - `"earpiece"`: `audioManager.mode = AudioManager.MODE_IN_COMMUNICATION`; API 31+ find `TYPE_BUILTIN_EARPIECE` in `availableCommunicationDevices` and call `setCommunicationDevice(device)` (or `clearCommunicationDevice()` if unavailable); API <31 `audioManager.isSpeakerphoneOn = false`.
      - `"speaker"`: `audioManager.mode = AudioManager.MODE_IN_COMMUNICATION`; API 31+ find `TYPE_BUILTIN_SPEAKER` and call `setCommunicationDevice(device)`; API <31 `audioManager.isSpeakerphoneOn = true`.
      - `"normal"`: API 31+ `clearCommunicationDevice()`; API <31 `audioManager.isSpeakerphoneOn = false`; `audioManager.mode = AudioManager.MODE_NORMAL`.
    - `"startRingVibration"` → resolve `Vibrator` (`VibratorManager.defaultVibrator` on API 31+, `VIBRATOR_SERVICE` on API <31); if `hasVibrator()` is false return `false`; if `audioManager.ringerMode == AudioManager.RINGER_MODE_SILENT` cancel and return `true` (respects silent mode without falling back to touch haptics); otherwise run `VibrationEffect.createWaveform(longArrayOf(0L, 500L, 700L), 0)` with `VibrationAttributes.USAGE_RINGTONE` (API 33+) / `AudioAttributes.USAGE_NOTIFICATION_RINGTONE` (API 26–32) and return `true`.
    - `"stopRingVibration"` → `vibrator?.cancel()`.
  - In `override fun onDestroy()`: call `stopRingVibration()` and `applyCallAudioRoute("normal")` alongside existing proximity teardown.

- [ ] **Step 4: Implement `CallAudioRouteController` & `PlatformRingVibrationController` in `frontend-client/lib/services/device_services.dart`**

- Add `enum CallAudioRoute { normal, earpiece, speaker }`, `abstract class CallAudioRouteController`, and `class PlatformCallAudioRouteController` (guarding `ServicesBinding` availability like `PlatformProximitySensorController` and catching `PlatformException`/`MissingPluginException`).
- Add `class PlatformRingVibrationController implements RingVibrationController` using `MethodChannel('ghostbuster/audio')`, tracking `_isActive`/`_usingFallback`/`_isDisposed`/`_generation`, falling back to `_fallback` (`HapticRingVibrationController`) only if the native channel is unavailable or returns `false` while still active, and stopping/disposing both cleanly.

- [ ] **Step 5: Verify tests, formatting, and analysis**

Run (from `frontend-client/`):
- `dart format --output=none --set-exit-if-changed lib/services/device_services.dart test/v23_release_guards_test.dart test/v24_phone_audio_hardening_test.dart`
- `flutter analyze --no-pub`
- `flutter test --no-pub test/v23_release_guards_test.dart test/v24_phone_audio_hardening_test.dart`
Expected: PASS (0 format diffs, 0 analyzer issues, all tests green).

- [ ] **Step 6: Commit**

```bash
git add frontend-client/android/app/src/main/AndroidManifest.xml frontend-client/android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt frontend-client/lib/services/device_services.dart frontend-client/test/v23_release_guards_test.dart frontend-client/test/v24_phone_audio_hardening_test.dart
git commit -m "feat(android): add native audio route and ring vibration channel plus allowBackup=false"
```

---

### Task 2: Seamless Mid-Call Speaker Routing, Race-Free `answerCall()`, Preview Completion & DTMF Guards

**Files:**
- Modify: `frontend-client/lib/services/audio_service.dart:1-696`
- Modify: `frontend-client/lib/providers/call_provider.dart:50-76, 995-1155`
- Modify: `frontend-client/test/helpers/audio_fakes.dart`
- Modify: `frontend-client/test/call_state_machine_test.dart`
- Modify: `frontend-client/test/localization_and_assets_test.dart`
- Modify: `frontend-client/test/ui_integration_test.dart`
- Modify: `frontend-client/test/v21_audio_realism_test.dart` (update any assertion expecting `setAudioContext` called mid-playback on Android route switch if needed)
- Modify: `frontend-client/test/v24_phone_audio_hardening_test.dart`

**Interfaces:**
- Consumes: Task 1's `CallAudioRoute`, `CallAudioRouteController`, `PlatformCallAudioRouteController`, `PlatformRingVibrationController`.
- Produces:
  - `AudioServiceBase.onPreviewComplete` (`Stream<void>`)
  - `AudioService.custom({ ..., CallAudioRouteController? routeController })`
  - Race-free `CallProvider.answerCall()` sequencing (`playVoiceFile`/`playPeerAudio` stops ringtone internally without a racing `stopAll()`; `stopAll()` called only when answering with no voice track).

- [ ] **Step 1: Append failing audio-hardening tests to `frontend-client/test/v24_phone_audio_hardening_test.dart`**

Add tests proving:
1. Toggling `AudioService.setSpeakerEnabled(true)` then `setSpeakerEnabled(false)` while `_voicePlayer` is playing invokes `routeController.setRoute(speaker)` and `routeController.setRoute(earpiece)` **without** calling `_voicePlayer.setAudioContext(...)` mid-playback (preventing Android `WrappedPlayer` stop-and-restart from `00:00`).
2. `AudioService.stopAll()` and `dispose()` always invoke `routeController.setRoute(CallAudioRoute.normal)` so `MODE_IN_COMMUNICATION` never leaks after calls end.
3. `AudioService._previewPlayer` sets a loudspeaker media context, emits on `onPreviewComplete` when `_previewPlayer.onPlayerComplete` fires naturally, resets `isPreviewPlaying` to `false`, and never emits on manual `stopPreview()`.
4. When `playPeerAudio` or `playRingtone` throws (e.g. missing `peer_mom.mp3`), `isVoicePlaying` / `isRingtonePlaying` immediately resets to `false`.
5. `CallProvider.answerCall()` with a recorded voice file (or persona audio asset) does **not** dispatch a concurrent `stopAll()` alongside `playVoiceFile()` / `playPeerAudio()`; when neither recorded voice nor asset exists, `answerCall()` still calls `stopAll()`.
6. Rapid consecutive `playDtmfTone('1')` → `playDtmfTone('2')` calls stop the prior tone cleanly and do not drop the second digit when an older completion event fires.

- [ ] **Step 2: Run test to verify it fails**

Run (from `frontend-client/`): `flutter test --no-pub test/v24_phone_audio_hardening_test.dart`
Expected: FAIL on missing `routeController`, `onPreviewComplete`, mid-playback `setAudioContext`, `answerCall()` concurrent `stopAll()`, and error-flag reset.

- [ ] **Step 3: Implement audio hardening in `frontend-client/lib/services/audio_service.dart`**

- Add `Stream<void> get onPreviewComplete;` to `AudioServiceBase` and implement it via `StreamController<void>.broadcast()` + `_previewCompleteSub` attached to `_previewPlayer!.onPlayerComplete` (guarded by `_previewGeneration` & `_isPreviewPlaying`).
- Accept `CallAudioRouteController? routeController` in `AudioService._internal` / `AudioService.custom` (defaulting to `const PlatformCallAudioRouteController()`).
- In `playPeerAudio` / `playVoiceFile`: set `_voicePlayer` context once (`_voiceCommunicationContext(speaker: _isSpeakerEnabled)`), invoke `_setCallRoute(_isSpeakerEnabled ? CallAudioRoute.speaker : CallAudioRoute.earpiece)`, and in `catch (e)` reset `_isVoicePlaying = false` and `_activeVoiceGeneration = 0`. Same `_isRingtonePlaying = false` reset in `playRingtone` `catch (e)`.
- In `setSpeakerEnabled(bool enabled)`: update `_isSpeakerEnabled = enabled`, call `_setCallRoute(enabled ? CallAudioRoute.speaker : CallAudioRoute.earpiece)`, and **do NOT call `_voicePlayer.setAudioContext(...)` while `_isVoicePlaying` is `true`** (only update `_dtmfPlayer` context lazily on next `playDtmfTone`).
- In `stopAll()` and `dispose()`: always call `_setCallRoute(CallAudioRoute.normal)` (swallowing platform errors cleanly) and close `_previewCompleteController` / cancel `_previewCompleteSub` in `dispose()`.
- In `playPreviewAsset` / `playPreviewFile`: apply a loudspeaker media `AudioContext` (`AndroidUsageType.media`, `AndroidContentType.music`, `AndroidAudioMode.normal`, `isSpeakerphoneOn: true`, `AndroidAudioFocus.gainTransientMayDuck`), and reset `_isPreviewPlaying = false` on `catch`.
- In `playDtmfTone(String digit)`: capture `final dtmfGen = ++_dtmfGeneration;`, stop previous `_dtmfPlayer` playback safely before calling `play(BytesSource(wavBytes))`, and bail if `dtmfGen != _dtmfGeneration`.

- [ ] **Step 4: Update `CallProvider` and test fakes implementing `AudioServiceBase`**

- In `frontend-client/lib/providers/call_provider.dart`:
  - Default `_vibrationController` to `PlatformRingVibrationController()` when `vibrationController` is omitted.
  - In `answerCall()`: compute `recordedPath` and `audioTrack` up front; when a voice source exists, invoke `_runAudio('playVoiceFile'/'playPeerAudio', ...)` directly (which stops ringtone sequentially before playing voice — zero concurrent `stopAll()` race!); only invoke `_runAudio('stopAll', _audioService.stopAll)` when no voice source exists. Also call `_resetVoiceAudioControls()` only if muted/speaker was somehow non-default (never mid-race with `playVoiceFile`).
- Add `Stream<void> get onPreviewComplete => const Stream<void>.empty();` (or controllable stream on `RecordingAudioService`) to:
  - `frontend-client/test/helpers/audio_fakes.dart`
  - `frontend-client/test/call_state_machine_test.dart`
  - `frontend-client/test/localization_and_assets_test.dart`
  - `frontend-client/test/ui_integration_test.dart`
- Update any existing test in `frontend-client/test/v21_audio_realism_test.dart` or `call_flow_widget_test.dart` that asserted the old duplicate `stopAll` before `playPeerAudio` or mid-playback `setAudioContext` call to verify the new clean behavior (`playRingtone` → `playPeerAudio` / `routeController.setRoute`).

- [ ] **Step 5: Run tests, formatter, and analyzer**

Run (from `frontend-client/`):
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze --no-pub`
- `dart tool/fast_test.dart --shards=4 --reporter=compact`
Expected: PASS (all tests green, 0 issues).

- [ ] **Step 6: Commit**

```bash
git add frontend-client/lib/services/audio_service.dart frontend-client/lib/providers/call_provider.dart frontend-client/test/
git commit -m "fix(audio): route speaker seamlessly via AudioManager, fix answerCall race, and add preview completion"
```

---

### Task 3: Voice Script Manager Hardening & Recorded-Voice State Sync

**Files:**
- Modify: `frontend-client/lib/services/voice_recorder.dart:1-164`
- Modify: `frontend-client/lib/services/voice_scenario_store.dart:1-165`
- Modify: `frontend-client/lib/providers/voice_script_manager_controller.dart:1-347`
- Modify: `frontend-client/lib/screens/voice_script_manager_screen.dart:1-700`
- Modify: `frontend-client/lib/providers/call_provider.dart:13-76, 360-405, 745-780`
- Modify: `frontend-client/lib/screens/stealth_trigger.dart:675-710, 1590-1630, 2030-2085`
- Create: `frontend-client/test/v24_voice_manager_hardening_test.dart`

**Interfaces:**
- Consumes: Task 2's `AudioServiceBase.onPreviewComplete`.
- Produces:
  - `VoiceRecorder({ AudioRecorder? recorder, Future<MicPermissionStatus> Function()? requestPermission })` using `package:permission_handler` by default and `AndroidRecordConfig(manageBluetooth: false)`.
  - `VoiceRecorder.openPermissionSettings()` (defaulting to `permission_handler.openAppSettings()`).
  - `CallProvider({ ..., FileExistsProbe? fileExistsProbe })` (`typedef FileExistsProbe = Future<bool> Function(String filePath);`) updating `refreshAudioReadiness()` to verify `selectedVoiceFilePath` and auto-clear missing files.
  - `VoiceScriptManagerScreen({ ..., Future<bool> Function()? onOpenSettings })` with **Open Settings** CTA, `PopScope` cleanup, `_ScenarioNameSheet` `StatefulWidget`, and `CallProvider.clearRecordedVoice()` sync on deleting the selected scenario.
  - Setup screen one-tap **Clear** button (`Key('clear_recorded_voice_button')`) on the active recorded-voice indicator.

- [ ] **Step 1: Write failing unit & widget tests in `frontend-client/test/v24_voice_manager_hardening_test.dart`**

Cover every Review Focus & spec item:
1. `VoiceRecorder` uses `requestPermission` callback returning `MicPermissionStatus.permanentlyDenied`, and `VoiceScriptManagerScreen` renders an **Open Settings** button that invokes `onOpenSettings` when `permanentlyDenied`.
2. `VoiceScriptManagerController`:
   - `retake()`, `cancelRecording()` from `ManagerPhase.review`, and `dispose()` while recording or in `review` delete the temporary `.m4a` file on disk (zero orphaned files).
   - `startRecording()` stops active preview and ignores concurrent double-taps while permission/start is in flight.
   - Elapsed recording duration uses `Stopwatch` so a `350ms` clip saves with `durationMs > 0` (never `0`).
   - Failed `pause()` / `resume()` does not desync `isPaused`.
   - Emitting on `audio.onPreviewComplete` clears `previewingId` automatically.
3. `VoiceScenarioStore`: concurrent `upsert` + `rename` / `delete` calls execute sequentially without losing updates.
4. `CallProvider.refreshAudioReadiness()`:
   - When `usesRecordedVoice` is `true` and `fileExistsProbe(path)` returns `true`, `voiceMissing` is `false` even when the persona's bundled asset is missing.
   - When `fileExistsProbe(path)` returns `false` (deleted file), `selectedVoiceScenarioId` and `selectedVoiceFilePath` are cleared and readiness falls back to probing the persona asset.
5. Widget tests (`VoiceScriptManagerScreen` & `StealthTriggerScreen`):
   - Deleting the currently selected scenario in `VoiceScriptManagerScreen` clears `CallProvider.selectedVoiceScenarioId` / `selectedVoiceFilePath`.
   - Pressing Back (`PopScope`) during recording/review cleans up temp recording cleanly.
   - `_RecordingView` and `_ReviewView` render without `RenderFlex` overflow on a compact landscape `568×320` viewport at `1.5×` text scale.
   - `_ScenarioNameSheet` blocks saving an empty name (shows validation error) and disposes cleanly when dismissed.
   - Tapping `Key('clear_recorded_voice_button')` on `StealthTriggerScreen` calls `CallProvider.clearRecordedVoice()`.

- [ ] **Step 2: Run test to verify it fails**

Run (from `frontend-client/`): `flutter test --no-pub test/v24_voice_manager_hardening_test.dart`
Expected: FAIL on missing `requestPermission`, `fileExistsProbe`, `clear_recorded_voice_button`, orphaned temp files, and empty-name validation.

- [ ] **Step 3: Harden `VoiceRecorder` and `VoiceScenarioStore`**

- In `frontend-client/lib/services/voice_recorder.dart`:
  - Import `package:permission_handler/permission_handler.dart` as `ph`.
  - Update `_config` with `androidConfig: AndroidRecordConfig(manageBluetooth: false)`.
  - Implement default `_requestMicPermission()` checking `await ph.Permission.microphone.status`, requesting if not granted, and mapping `isGranted`/`isLimited` → `granted`, `isPermanentlyDenied`/`isRestricted` → `permanentlyDenied`, else `denied`.
  - Add `static Future<bool> openPermissionSettings() => ph.openAppSettings();`.
  - Change `pause()` / `resume()` to return `Future<bool>` (or let controller inspect `await _recorder.isPaused()`) so failures never silently desync `_isPaused`.
- In `frontend-client/lib/services/voice_scenario_store.dart`:
  - Add `_enqueueMutation<T>(Future<T> Function() action)` tail queue wrapping `upsert`, `rename`, and `delete`.

- [ ] **Step 4: Harden `VoiceScriptManagerController` and `VoiceScriptManagerScreen`**

- In `frontend-client/lib/providers/voice_script_manager_controller.dart`:
  - Add `_previewCompleteSub = _audio.onPreviewComplete.listen(...)` clearing `_previewingId` and notifying.
  - Add `_isStartingRecording` in-flight guard and `await stopPreview()` at top of `startRecording()`.
  - Replace ticker-only seconds counting with `final Stopwatch _stopwatch = Stopwatch();` (polling every 250ms for UI updates; recording `_pendingDurationMs = _stopwatch.elapsedMilliseconds.clamp(1, ...)` on `stopRecording()`).
  - Verify `await _recorder.isPaused()` after `pause()`/`resume()` before updating `_isPaused`.
  - Delete `_pendingFilePath` via a defensive `_deleteFileIfExists(String? path)` helper in `retake()`, `cancelRecording()` (when in `review`), and `dispose()` (calling `unawaited(_recorder.cancel())` if in `recording`, or deleting `_pendingFilePath` if in `review`).
  - Reject blank names in `save()` (return `null` / keep validation cleanly in sheet).
- In `frontend-client/lib/screens/voice_script_manager_screen.dart`:
  - Add optional `Future<bool> Function()? onOpenSettings` (defaulting to `VoiceRecorder.openPermissionSettings`).
  - Render an **Open Settings** button inside the error banner when `controller.error == RecordingError.permissionPermanentlyDenied`.
  - Wrap the screen in `PopScope(canPop: controller.phase != ManagerPhase.recording && controller.phase != ManagerPhase.review, onPopInvokedWithResult: ...)` that cancels/cleans up active recording/review before returning to list.
  - Wrap `_RecordingView` and `_ReviewView` in `SingleChildScrollView`.
  - Extract `_ScenarioNameSheet` as a `StatefulWidget` owning & disposing its `TextEditingController`s, wrapped in `SafeArea` + `SingleChildScrollView`, validating non-empty name inline.
  - On scenario delete, if `callProvider.selectedVoiceScenarioId == scenario.id`, call `callProvider.clearRecordedVoice()`.

- [ ] **Step 5: Wire recorded-voice readiness & one-tap Clear in `CallProvider` and `StealthTriggerScreen`**

- In `frontend-client/lib/providers/call_provider.dart`:
  - Add `typedef FileExistsProbe = Future<bool> Function(String filePath);` and optional `FileExistsProbe? fileExistsProbe` constructor arg (defaulting to `(path) => File(path).exists()`).
  - In `refreshAudioReadiness()`: if `usesRecordedVoice`, probe `fileExistsProbe(selectedPath!)`: if `true`, set `voiceOk = true`; if `false`, clear stale recorded-voice fields and probe `_session.persona.audioTrackAsset`.
  - Call `unawaited(refreshAudioReadiness())` at the end of `selectRecordedVoice(...)` and `clearRecordedVoice()`.
- In `frontend-client/lib/screens/stealth_trigger.dart`:
  - Add a compact **Clear** button (`key: const ValueKey<String>('clear_recorded_voice_button')`, `>= 48dp` target) on the selected recorded-voice pill calling `provider.clearRecordedVoice()`.

- [ ] **Step 6: Verify tests, formatting, and analysis**

Run (from `frontend-client/`):
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze --no-pub`
- `dart tool/fast_test.dart --shards=4 --reporter=compact`
Expected: PASS (all tests green, 0 issues).

- [ ] **Step 7: Commit**

```bash
git add frontend-client/lib/services/voice_recorder.dart frontend-client/lib/services/voice_scenario_store.dart frontend-client/lib/providers/voice_script_manager_controller.dart frontend-client/lib/screens/voice_script_manager_screen.dart frontend-client/lib/providers/call_provider.dart frontend-client/lib/screens/stealth_trigger.dart frontend-client/test/v24_voice_manager_hardening_test.dart
git commit -m "fix(voice): wire permission_handler, stop m4a leaks, and sync recorded-voice readiness and clear controls"
```

---

### Task 4: `PopScope` Guards, 360dp Active Call Row, Theme, System Bars & Gesture/Script Polish

**Files:**
- Modify: `frontend-client/lib/models/call_state.dart`
- Modify: `frontend-client/lib/providers/call_provider.dart`
- Modify: `frontend-client/lib/screens/countdown_screen.dart`
- Modify: `frontend-client/lib/screens/incoming_call_ui.dart`
- Modify: `frontend-client/lib/screens/active_call_ui.dart`
- Modify: `frontend-client/lib/widgets/call_screen_components.dart`
- Modify: `frontend-client/lib/screens/call_ended_screen.dart`
- Modify: `frontend-client/lib/screens/stealth_blackout_screen.dart`
- Modify: `frontend-client/lib/screens/screen_preview_host.dart`
- Modify: `frontend-client/lib/screens/stealth_trigger.dart`
- Modify: `frontend-client/lib/widgets/slide_button.dart`
- Modify: `frontend-client/lib/theme/app_theme.dart`
- Modify: `frontend-client/test/v22_customization_test.dart:555-575`
- Create: `frontend-client/test/v24_ui_navigation_hardening_test.dart`

**Interfaces:**
- Consumes: Task 2's `AudioServiceBase.onPreviewComplete`.
- Produces:
  - `CallSession.defaultScriptForLanguage(String languageCode)` and `CallSession.isDefaultScript(String text)` (single source of truth for `en`/`tl`/`ceb` default scripts).
  - `PopScope` guards on `CountdownScreen`, `IncomingCallScreen`, `ActiveCallScreen`, `CallEndedScreen`.
  - Single-row 4-button Active Call layout (`<= 1.35×` scale) on 360dp–375dp viewports with `Wrap` fallback (`> 1.35×`).
  - Theme-aware `AnnotatedRegion<SystemUiOverlayStyle>` in `ScreenPreviewHost` and `#8BC49A` Dark Mode `colorScheme.primary`.

- [ ] **Step 1: Write failing widget & unit tests in `frontend-client/test/v24_ui_navigation_hardening_test.dart`**

Assert:
1. `PopScope` behavior across screens:
   - `CountdownScreen`: Back invokes `onCancel` (returns to Setup, does not pop root).
   - `IncomingCallScreen` & `ActiveCallScreen`: `PopScope(canPop: false)` absorbs Back without ending/popping.
   - `CallEndedScreen`: Back invokes `onReturnToSetup`.
2. `ActiveCallScreen` at `360×800` (`1.0×` scale): all 4 control buttons (`Mute`, `Keypad`, `Speaker`, `Script`) share the exact same `dy` center (1 single row, zero wrap); at `320×568 @ 2.0×`, renders with zero overflow.
3. `CountdownScreen`: contains zero `Icons.menu_rounded` and zero `Icons.more_horiz_rounded`.
4. `SlideButton`: `onHorizontalDragCancel` resets the thumb back to start without firing `onSlideComplete`.
5. `StealthTriggerScreen`:
   - When `audio.onPreviewComplete` emits, the ringtone preview icon resets from Stop back to Play.
   - Creating a new custom caller closes both `_CustomCallerFormSheet` and the parent `Choose caller` modal sheet automatically.
   - Switching from an Easter Egg persona back to Riley Morgan (in `tl` or `ceb`) resets `voiceScriptText` and `_scriptController.text` to `CallSession.defaultScriptForLanguage(languageCode)` instead of keeping the comedy script or English text.
   - `_SelectionChip` maintains `>= 48dp` minimum height.
6. `GhostTheme.dark().colorScheme.primary == GhostPalette.dark.accent` (`Color(0xFF8BC49A)`).
7. `ScreenPreviewHost` in Light Mode renders `AnnotatedRegion<SystemUiOverlayStyle>` with `systemNavigationBarIconBrightness == Brightness.dark` on Setup, and `Brightness.light` on call screens; `StealthBlackoutScreen` exit calls `SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values)`.

- [ ] **Step 2: Run test to verify it fails**

Run (from `frontend-client/`): `flutter test --no-pub test/v24_ui_navigation_hardening_test.dart`
Expected: FAIL on missing `PopScope`, 2-row 360dp button wrap, dead Countdown icons, `#3B82F6` dark primary, and sticky Easter Egg script.

- [ ] **Step 3: Implement `CallSession.defaultScriptForLanguage`, `PopScope` guards, and 360dp Active Call layout**

- In `frontend-client/lib/models/call_state.dart`:
  - Add `static const Map<String, String> defaultScriptsByLanguage = {'en': ..., 'tl': ..., 'ceb': ...};`, `static String defaultScriptForLanguage(String languageCode)`, and `static bool isDefaultScript(String text)`.
- In `frontend-client/lib/providers/call_provider.dart`:
  - When `setPersona(...)` switches away from a persona with a preset script (or `setEasterEggEnabled(false)` / `deleteCustomPersona(...)` removes the active preset caller) while `voiceScriptText` still matches that preset, reset `voiceScriptText` to `CallSession.defaultScriptForLanguage(_session.languageCode)`.
  - When `setScriptLanguage(code)` runs while `voiceScriptText` matches either a preset script or `CallSession.isDefaultScript(voiceScriptText)`, update `voiceScriptText` to the new language's preset or `defaultScriptForLanguage(code)`.
  - Also add `_canEditConfiguration` guard on `setScriptLanguage` and validate `10..180` in `setDelaySeconds`.
- Update `test/v22_customization_test.dart:559-566` so disabling the Easter Egg pack while `languageCode == 'tl'` asserts `CallSession.defaultScriptForLanguage('tl')`.
- Add `PopScope` wrappers to `countdown_screen.dart`, `incoming_call_ui.dart`, `active_call_ui.dart`, and `call_ended_screen.dart`.
- In `active_call_ui.dart` & `call_screen_components.dart`: render a 4-column `Row` (`Expanded` tiles) when `MediaQuery.textScalerOf(context).scale(1.0) <= 1.35`, and fall back to `Wrap` above `1.35×`.

- [ ] **Step 4: Implement Countdown header cleanup, `SlideButton` drag-cancel, Theme/SystemUI, and Setup ergonomics**

- Remove `Icons.menu_rounded` and `Icons.more_horiz_rounded` from `_CountdownHeader` (`countdown_screen.dart`).
- Add `onHorizontalDragCancel` in `slide_button.dart`.
- Update `GhostTheme.dark()` in `app_theme.dart` (`primary: GhostPalette.dark.accent`), `StealthBlackoutScreen.dispose()` (`SystemUiMode.manual(overlays: SystemUiOverlay.values)`), and `ScreenPreviewHost` (theme-aware `AnnotatedRegion<SystemUiOverlayStyle>` for non-call screens).
- In `stealth_trigger.dart`:
  - Subscribe to `AudioService.onPreviewComplete` (cancelling in `dispose()`) to auto-reset `_isPreviewingRingtone`.
  - Sync `_scriptController` when `provider.voiceScriptText` resets from an Easter Egg/preset caller or language switch.
  - Pop the parent `Choose caller` sheet automatically when `_CustomCallerFormSheet` creates a new caller.
  - Give `_SectionCard` title `flex: 4` / trailing `flex: 3` and set `_SelectionChip` `minHeight: 48`.

- [ ] **Step 5: Verify tests, formatting, and analysis**

Run (from `frontend-client/`):
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze --no-pub`
- `dart tool/fast_test.dart --shards=4 --reporter=compact`
Expected: PASS (all tests green, 0 issues).

- [ ] **Step 6: Commit**

```bash
git add frontend-client/lib/models/call_state.dart frontend-client/lib/providers/call_provider.dart frontend-client/lib/screens/ frontend-client/lib/widgets/ frontend-client/lib/theme/app_theme.dart frontend-client/test/v22_customization_test.dart frontend-client/test/v24_ui_navigation_hardening_test.dart
git commit -m "fix(ui): add PopScope call guards, 360dp single-row controls, theme bar contrast, and script sync"
```

---

### Task 5: Full Trilingual Localization Completeness (`en` / `tl` / `ceb`)

**Files:**
- Modify: `frontend-client/lib/l10n/app_en.arb`
- Modify: `frontend-client/lib/l10n/app_tl.arb`
- Modify: `frontend-client/lib/l10n/app_ceb.arb`
- Regenerate: `frontend-client/lib/l10n/app_localizations*.dart`
- Modify: `frontend-client/lib/screens/countdown_screen.dart`
- Modify: `frontend-client/lib/screens/stealth_trigger.dart`
- Modify: `frontend-client/lib/screens/voice_script_manager_screen.dart`
- Modify: `frontend-client/test/localization_and_assets_test.dart`

**Interfaces:**
- Consumes: Task 3's Open Settings / Clear / empty-name validation UI and Task 4's Countdown header & Setup controls.
- Produces: 100% key parity across `app_en.arb`, `app_tl.arb`, `app_ceb.arb` with zero hardcoded user-facing English strings left in Countdown, Setup, or Voice Script Manager.

- [ ] **Step 1: Add failing localization completeness tests to `frontend-client/test/localization_and_assets_test.dart`**

Assert:
- `countdown_screen.dart` does not hardcode `'PHANTOM EXIT'` or `'STEALTH ACTIVE'` without `AppLocalizations`.
- `stealth_trigger.dart` does not hardcode `'Could not save caller. Please try again.'`.
- `app_ceb.arb` `setupDelayCustom` is `'Pinasahi'` (not `'Pasahon'`), and `app_tl.arb` / `app_ceb.arb` capitalize `keypad` and `speaker` labels consistently.
- New keys (`countdownBannerBrand`, `countdownBannerStealth`, `customCallerSaveFailed`, `unitSecondsShort`, `unitMinutesShort`, `voiceOpenSettings`, `voiceNameRequired`, `setupClearRecordedVoice`, `easterEggRelMarites`, `easterEggRelLechon`, `easterEggRelTraffic`) exist in all 3 ARBs and render cleanly in `en`, `tl`, and `ceb`.

- [ ] **Step 2: Run test to verify it fails**

Run (from `frontend-client/`): `flutter test --no-pub test/localization_and_assets_test.dart`
Expected: FAIL on missing new ARB keys, `'Pasahon'`, and hardcoded strings.

- [ ] **Step 3: Update `app_en.arb`, `app_tl.arb`, `app_ceb.arb`, run `flutter gen-l10n`, and wire screens**

- Add identical keys across all 3 ARBs:
  - `countdownBannerBrand`: `PHANTOM EXIT` (`en`/`tl`/`ceb` brand mark)
  - `countdownBannerStealth`: `STEALTH ACTIVE` (`en`), `AKTIBO ANG STEALTH` (`tl`), `AKTIBO ANG STEALTH` (`ceb`)
  - `customCallerSaveFailed`: `Could not save caller. Please try again.` (`en`), `Hindi ma-save ang tumatawag. Pakisubukang muli.` (`tl`), `Dili ma-save ang manawag. Palihug sulayi pag-usab.` (`ceb`)
  - `unitSecondsShort`: `sec` (`en`), `seg` (`tl`), `seg` (`ceb`)
  - `unitMinutesShort`: `min` (`en`), `min` (`tl`), `min` (`ceb`)
  - `voiceOpenSettings`: `Open Settings` (`en`), `Buksan ang Settings` (`tl`), `Ablihi ang Settings` (`ceb`)
  - `voiceNameRequired`: `Please enter a name for this recording.` (`en`), `Maglagay ng pangalan para sa recording na ito.` (`tl`), `Palihug isulat ang ngalan niini nga recording.` (`ceb`)
  - `setupClearRecordedVoice`: `Clear` (`en`), `Alisin` (`tl`), `Tangtanga` (`ceb`)
  - `easterEggRelMarites`: `Neighborhood Intel` (`en`), `Balitang Barangay` (`tl`), `Balita sa Silong` (`ceb`)
  - `easterEggRelLechon`: `Cebu Priority` (`en`), `Prayoridad sa Cebu` (`tl`), `Prayoridad sa Sugbo` (`ceb`)
  - `easterEggRelTraffic`: `Banilad Gridlock` (`en`), `Trapiko sa Banilad` (`tl`), `Trapiko sa Banilad` (`ceb`)
- Fix `app_ceb.arb` `"setupDelayCustom": "Pinasahi"` and capitalize `"keypad"` → `"Keypad"` and `"speaker"` → `"Speaker"` in `app_tl.arb` / `app_ceb.arb`.
- Run `flutter gen-l10n` (from `frontend-client/`).
- Wire localized labels into `countdown_screen.dart`, `stealth_trigger.dart` (including built-in persona display labels `l10n.personaLandlord` / `l10n.personaOffice` and localized Easter Egg relationship subtitles), and `voice_script_manager_screen.dart`.

- [ ] **Step 4: Verify tests, `2.0×` overflow checks, formatting, and analysis**

Run (from `frontend-client/`):
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze --no-pub`
- `dart tool/fast_test.dart --shards=4 --reporter=compact`
Expected: PASS (100% ARB key parity across all 3 locales, 0 overflow at `320×568 @ 2.0×`, all tests green).

- [ ] **Step 5: Commit**

```bash
git add frontend-client/lib/l10n/ frontend-client/lib/screens/ frontend-client/test/localization_and_assets_test.dart
git commit -m "fix(l10n): localize remaining strings across en/tl/ceb and fix Cebuano wording"
```

---

### Task 6: Optional Companion Backend Sync (`backend-server/` + `api_client.dart`) & Full Verification

**Files:**
- Modify: `backend-server/app/services/persona_service.py:11-53`
- Modify: `backend-server/app/services/audio_service.py:13-87`
- Modify: `backend-server/app/routers/audio.py:1-27`
- Modify: `backend-server/tests/test_personas.py`
- Modify: `backend-server/tests/test_audio.py`
- Modify: `frontend-client/lib/services/api_client.dart:145-192`
- Modify: `frontend-client/test/api_client_test.dart`

**Interfaces:**
- Consumes: Flutter's canonical 3 default persona IDs (`riley_morgan`, `landlord`, `work_boss`) and 5 bundled ringtones (`telephone`, `ringing`, `classic`, `modern1`, `modern2`).
- Produces:
  - `InvalidAudioFilenameError(ValueError)` in `backend-server/app/services/audio_service.py`, mapped to HTTP `400` in `backend-server/app/routers/audio.py` (keeping HTTP `403` strictly for consent denial).
  - Normalized `.wav` output filenames passed to `backend-tools/scripts/text_to_speech.py`.
  - Synced `DEFAULT_PERSONAS`, `list_available_tracks()`, and `GhostBusterApiClient._localDefaultPersonas()`.

- [ ] **Step 1: Update `backend-server/tests/` and `frontend-client/test/api_client_test.dart` for failing assertions**

- In `backend-server/tests/test_personas.py`: assert the 3 synced default personas (`riley_morgan`, `landlord`, `work_boss`) and current ringtone IDs (`telephone`, `classic`, `modern1`) rather than legacy 4-persona `'mom'` / `'containment'`.
- In `backend-server/tests/test_audio.py`:
  - Keep `test_audio_synthesize_rejects_without_authorization` (`403`).
  - Verify `output_filename: "test_peer_landlord.mp3"` normalizes to `.wav` and returns `200` with `.wav` in `audio_url`.
  - Add `test_audio_synthesize_rejects_invalid_filename` (e.g., `"../escape.exe"` → HTTP `400`).
  - Update `test_list_audio_tracks` to assert the 5 bundled ringtones (`ringtone_telephone.mp3`, `ringtone_ringing.mp3`, `ringtone_classic.mp3`, `ringtone_modern1.mp3`, `ringtone_modern2.mp3`) instead of obsolete `ringtone_ios.mp3`.
- In `frontend-client/test/api_client_test.dart`: assert `_localDefaultPersonas()` matches the 3 Flutter personas (`riley_morgan`, `landlord`, `work_boss`) and valid ringtone IDs.

- [ ] **Step 2: Implement synced `persona_service.py`, `audio_service.py`, `routers/audio.py`, and `api_client.dart`**

- In `backend-server/app/services/persona_service.py`: sync `DEFAULT_PERSONAS` to `riley_morgan` (`telephone`), `landlord` (`classic`), `work_boss` (`modern1`).
- In `backend-server/app/services/audio_service.py`:
  - Define `class InvalidAudioFilenameError(ValueError): pass` and `class ConsentRequiredError(ValueError): pass`.
  - Validate basename (no `/` or `\` or `..`; only alphanumeric/`_`/`-`/`.` with extension in `{"", ".wav", ".mp3"}`), normalizing `""` or `".mp3"` to `".wav"`, raising `InvalidAudioFilenameError` otherwise.
  - Update `list_available_tracks()` defaults to the 5 actual bundled ringtones (`ringtone_telephone.mp3`, `ringtone_ringing.mp3`, `ringtone_classic.mp3`, `ringtone_modern1.mp3`, `ringtone_modern2.mp3`).
- In `backend-server/app/routers/audio.py`: map `InvalidAudioFilenameError` → HTTP `400`, `ConsentRequiredError` → HTTP `403`, other exceptions → HTTP `500`.
- In `frontend-client/lib/services/api_client.dart`: sync `_localDefaultPersonas()` to the exact 3 Flutter personas and valid ringtone IDs (`telephone`, `classic`, `modern1`).

- [ ] **Step 3: Run complete end-to-end verification suite**

Run and confirm every check passes with exit `0`:
1. (from `frontend-client/`): `flutter gen-l10n`
2. (from `frontend-client/`): `dart format --output=none --set-exit-if-changed lib test tool`
3. (from `frontend-client/`): `flutter analyze --no-pub`
4. (from `frontend-client/`): `dart tool/fast_test.dart --shards=4 --reporter=compact`
5. (from `frontend-client/`): `flutter build apk --debug --no-pub`
6. (from `frontend-client/`): `flutter build apk --release --no-pub` (and confirm merged release manifest has **zero** `INTERNET` permission!)
7. (from `backend-tools/`): `python -m compileall scripts tests` and `python -m unittest discover -s tests -v`
8. (from `backend-server/`): `python -m compileall app tests` (and `pytest` if FastAPI/pytest is installed locally)
9. (from repo root): `python .github/scripts/check_repo_hygiene.py`

- [ ] **Step 4: Commit**

```bash
git add backend-server/ frontend-client/lib/services/api_client.dart frontend-client/test/api_client_test.dart
git commit -m "fix(backend-server): sync default personas, bundled ringtones, and wav synthesis validation"
```
