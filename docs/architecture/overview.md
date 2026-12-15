# GhostBuster Architecture & State Machine

This document describes the repository layout, layered Flutter client design, call state-machine contract, audio sequencing pipeline, and platform lifecycle policies.

---

## 1. Repository Layout

```text
GhostBuster/
├── .github/workflows/flutter-ci.yml   # CI: Flutter format, analyze, test, Android APK & Python checks
├── docs/                              # Categorized documentation hub
│   ├── README.md                      # Documentation index
│   ├── assets/                        # Official mascot & documentation artwork
│   ├── architecture/                  # System architecture, state machine & lifecycle specs
│   ├── features/                      # Feature-specific designs & privacy specs
│   └── engineering/                   # Testing, CI, platform limitations & v2 backlog
├── frontend-client/                   # Primary Flutter client (Android, iOS, Web)
├── backend-tools/                     # Local Python dev CLI for offline TTS, validation & staging
├── backend-server/                    # Optional FastAPI + SQLite companion service (unused by default offline app)
├── CONTRIBUTING.md                    # Branching, commit & PR workflow
├── LICENSE                            # MIT License
└── README.md                          # Project overview & quickstart
```

---

## 2. Layered Frontend Architecture (`frontend-client/lib/`)

| Layer | Directory / Files | Responsibility |
| :--- | :--- | :--- |
| **Entry & Theme** | `main.dart`, `theme/app_theme.dart` | App bootstrap, startup setup preference hydration, `GhostPalette` light/dark theme extension, locale delegates. |
| **Models** | `models/call_state.dart`, `models/voice_scenario.dart`, `models/api_models.dart` | `CallLifecycleState` (`CallState`), `CallerPersona` (built-in presets, custom caller fields, WCAG-AA `avatarColorPalette`, and Hacktoberfest Cebu 2026 `easterEggPersonas`), `CallScreenSkin` (`ghostbuster`, `android`, `ios`), `RingtoneOption`, `CallSession` (including `callSkinId`, `ringingTimeoutSeconds` & `autoEndOnVoiceComplete`), `VoiceScenario`. |
| **State Controllers** | `providers/call_provider.dart`, `providers/voice_script_manager_controller.dart` | Single-owner call state machine, Stealth Blackout state, persisted setup & custom caller CRUD, call skin selection, active-call DTMF playback (`playDtmfDigit`), Easter Egg unlock/toggle state, countdown/ringing-timeout/active timers, wake-lock & vibration toggles, recording/preview controller. |
| **Services** | `services/audio_service.dart`, `services/dtmf_synthesizer.dart`, `services/caller_persona_store.dart`, `services/setup_preferences_store.dart`, `services/device_services.dart`, `services/voice_recorder.dart`, `services/voice_scenario_store.dart`, `services/api_client.dart` | Isolated ringtone/voice/preview/DTMF (`_dtmfPlayer`) audio sequencing (`playPreviewFile`, `playPreviewAsset`, `playDtmfTone`), pure-Dart ITU-T Q.23 PCM WAV `DtmfSynthesizer`, native `PlatformCallAudioRouteController` earpiece/speakerphone routing & live mute (`setSpeakerEnabled`, `setVoiceMuted`), generation-guarded `onVoiceComplete` / `onPreviewComplete`, corruption-tolerant `CallerPersonaStore` (`ghostbuster.custom_callers.v1`, max 20 custom callers), validated `SetupPreferencesStore` (`shared_preferences`), Android `ghostbuster/screen` + `ghostbuster/proximity` + `ghostbuster/audio` channels (`PlatformRingVibrationController`), asset & file probes, AAC recording, local voice store, and optional companion API client (unused by default). |
| **Screens** | `screens/screen_preview_host.dart`, `screens/stealth_trigger.dart`, `screens/stealth_blackout_screen.dart`, `screens/countdown_screen.dart`, `screens/incoming_call_ui.dart`, `screens/active_call_ui.dart`, `screens/call_ended_screen.dart`, `screens/voice_script_manager_screen.dart` | Presentation and user intent forwarding—including Quiet Utility Setup (compact header with flat 5-tap `GhostLogo`, App Language & Theme pickers, inset Caller hero row, Delay strip, unified Audio group with Ringtone + on-device Voice Recording active clip name & Clear, Call Behavior, and pinned bottom Arm + Stealth Blackout dock), unified platform-adaptive realistic dark Incoming & Active Call screens (dual-circle Decline/Answer; clean caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout + backspace on DTMF keypad, red End Call button, zero `EmergencyScriptCard`, `#000000` proximity cheek-guard), Quiet Utility / studio `CountdownScreen`, `CallEndedScreen`, & `VoiceScriptManagerScreen` (no `'Bell MT'`, deterministic 11-bar amplitude visualizer, active clip rename sync), pitch-black OLED Stealth Blackout Mode, localized call-screen `Semantics`, and `2.0×` text-scale accessibility support (no independent call timers and zero background network calls in mobile screens). |
| **Widgets** | `widgets/slide_button.dart`, `widgets/dial_pad_button.dart`, `widgets/call_screen_components.dart`, `widgets/ghost_logo.dart` | Reusable call UI primitives, accessible slide-to-answer control, DTMF-wired `DialPadButton` with localized `Semantics`, and flat `GhostLogo` (5-tap Easter Egg trigger). |
| **Localization** | `l10n/app_{en,tl,ceb}.arb` + generated `app_localizations*.dart` | English (`en`), Tagalog (`tl`), and Cebuano/Bisaya (`ceb`) resources (192 keys at 100% parity) via `flutter gen-l10n`. |

---

## 3. Call State Machine (`CallLifecycleState`)

GhostBuster enforces a strict single-owner state machine inside `CallProvider`:

```text
configuration ──[startCountdown]──▶ countdown ──[timer reaches 0]──▶ ringing
      ▲                                 │                               │
      │                         [cancelCountdown]             [answerCall] / [declineCall]
      │                                 │                               │
      └─────────────────────────────────┘                     ┌─────────┴──────────┐
      ▲                                                       ▼                    ▼
      └──────────────────[returnToSetup]─────────────────── ended ◀──[endCall]── active
```

### Transition Rules

| Current State | Event / Guard | Action | Next State |
| :--- | :--- | :--- | :--- |
| `configuration` | `startCountdown()` with valid delay (`10..180`s) | Store scenario/delay, enable keep-screen-on, start single periodic countdown timer (silent). | `countdown` |
| `configuration` | Invalid delay or duplicate trigger | Safely reject; no timer or audio started. | `configuration` |
| `countdown` | Tick with time remaining | Decrement remaining time; remain silent. | `countdown` |
| `countdown` | Timer reaches `0` | Cancel countdown timer; auto-exit Stealth Blackout; start looping ringtone, `RingVibrationController`, and optional ringing timeout timer (if `ringingTimeoutSeconds > 0`). | `ringing` |
| `countdown` | `cancelCountdown()` | Cancel timer, release keep-screen-on (unless remaining in Stealth Blackout), preserve user setup. | `configuration` |
| `ringing` | `answerCall()` | Stop ringing timeout timer, vibration, and ringtone **before** starting selected recorded voice file (or persona asset) via earpiece-by-default routing; reset speaker/mute state; start simulated duration timer. | `active` |
| `ringing` | `declineCall()` / `handleRingingTimeout()` | Cancel ringing timeout timer, stop vibration & all audio, preserve setup, record `00:00` duration. | `ended` |
| `active` | `endCall()` (manual or optional `onVoiceComplete` auto-end) | Stop voice playback & duration timer, reset speaker/mute audio state, freeze duration. | `ended` |
| `ended` | `returnToSetup()` | Idempotent `stopAll()`, release keep-screen-on, retain setup choices. | `configuration` |
| Any active state | App `paused`/`hidden`/`detached` or `reset()` | Cancel timers, stop vibration & all audio, exit Stealth Blackout, release keep-screen-on, return safely to `configuration`. | `configuration` |

### Core Invariants
- Only one simulated call session and timer may run at a time (including at most one cancelable automatic ringing timeout timer when `ringingTimeoutSeconds > 0`).
- Ringtone loops and ring vibration pulses run **only** in `ringing`; both are always stopped before voice playback starts or on decline/timeout/cancel/lifecycle abort/dispose.
- If stopping the ringtone throws, voice playback is skipped to prevent audio overlap.
- Generation guards discard stale async audio callbacks and stale `onVoiceComplete` events after hang-up, stop, reset, superseded playback, or disposal.
- `stopAll()` and `dispose()` are idempotent and contain player and platform errors safely.

---

## 4. Audio Realism, Routing & Vibration Pipeline

`AudioService` maintains four isolated players—looping ringtone, call voice playback, preview playback, and a lazily initialized isolated DTMF keypad player (`_dtmfPlayer`)—so preview and keypad actions never interfere with active call sequencing:

1. **Ringtones (5 bundled, Pixabay license):** `telephone` (default), `ringing`, `classic`, `modern1`, `modern2` under `frontend-client/assets/audio/`. See [`frontend-client/assets/audio/README.md`](../../frontend-client/assets/audio/README.md) for licensing details.
2. **Isolated Preview Playback (`playPreviewFile` & `playPreviewAsset`):**
   - `playPreviewFile(String path)` previews saved local voice recordings inside the [Voice Script Manager](../features/voice-script-manager.md).
   - `playPreviewAsset(String assetPath)` auditions bundled ringtones directly on the setup screen (`stealth_trigger.dart`). Both preview paths are generation-guarded against stale async callbacks, degrade safely if an asset/file is missing, and are blocked while a simulated call is `ringing` or `active`.
   - Ringtone previews stop automatically when the user switches ringtones, enters Stealth Blackout Mode, navigates to the Voice Script Manager, arms the countdown, or leaves the setup screen.
3. **Earpiece-by-Default vs. Loudspeaker Audio Routing & Live Mute:**
   - **Ringtone audio context:** Routes through the loudspeaker (`isSpeakerphoneOn: true`, `AndroidAudioMode.normal`, `AndroidUsageType.media`, `AndroidContentType.music`, `AndroidAudioFocus.gainTransient`, iOS `AVAudioSessionCategory.playback`) so Android Do Not Disturb / AppOps does not silently mute armed calls and hardware volume buttons control ringtone loudness identically to Setup previews.
   - **Voice audio context (earpiece by default):** Routes peer/recorded speech through the earpiece (`isSpeakerphoneOn: false`, `AndroidAudioMode.inCommunication`, `AndroidUsageType.voiceCommunication`, `AndroidContentType.speech`, `AndroidAudioFocus.gainTransient`, iOS `AVAudioSessionCategory.playAndRecord` without `defaultToSpeaker`).
   - **Live in-call toggles:** `AudioService.setSpeakerEnabled(bool)` switches live between earpiece (`false`) and loudspeaker (`true`) without restarting Android voice playback via `PlatformCallAudioRouteController` over the `ghostbuster/audio` MethodChannel (and updates `AVAudioSessionOptions.defaultToSpeaker` on iOS), while `AudioService.setVoiceMuted(bool)` toggles voice volume (`0.0` / `1.0`). Both are wired from `ActiveCallScreen` through `CallProvider.toggleSpeaker()` / `toggleMute()`, contain platform errors safely, and reset cleanly to `MODE_NORMAL` / non-call playback on answer, end, reset, and `stopAll()`.
4. **Generation-Guarded `onVoiceComplete` & Optional Auto-End:**
   - `AudioService.onVoiceComplete` emits once when a bundled persona voice or user-recorded voice file finishes naturally.
   - Guarded by operation and active-voice generation tokens so it **never** fires after `stopVoice()`, `stopAll()`, `dispose()`, playback errors, or a superseded playback request.
   - `CallProvider` subscribes to `onVoiceComplete` (cancelled in `dispose()`): when `state == CallLifecycleState.active` and `autoEndOnVoiceComplete` is enabled, it automatically triggers `endCall()`.
5. **Voice Audio Precedence on Answer:**
   - First: user-selected on-device recording from the [Voice Script Manager](../features/voice-script-manager.md) (`DeviceFileSource`).
   - Fallback: bundled persona asset (`CallerPersona.audioTrackAsset`), if staged.
   - Missing assets never crash the app; `AudioService` logs and degrades safely, and `AssetProbe` surfaces a non-blocking, **actionable** audio readiness banner on setup with a direct button to open the Voice Script Manager and record a voice clip.
6. **Synced Ring Vibration & Configurable Automatic Ringing Timeout:**
   - **`RingVibrationController` (`services/device_services.dart`):** Injectable interface with default `PlatformRingVibrationController` invoking Android `Vibrator` (`startRingVibration`/`stopRingVibration` over the `ghostbuster/audio` MethodChannel using `USAGE_MEDIA` so armed calls vibrate even under Do Not Disturb, and cancelled in `onPause`/`onStop`/`onDestroy`) with an automatic `HapticRingVibrationController` fallback on unsupported platforms and full platform-exception containment. Started by `CallProvider` on entering `ringing` and halted immediately on answer, decline, timeout, cancel, end, reset, lifecycle abort, and dispose.
   - **Automatic ringing timeout (`ringingTimeoutSeconds`):** Configurable on setup (`Off / 0`, `20s`, `35s`, `60s`; default `0` = never). When `> 0`, entering `ringing` arms a single cancelable timer that calls `handleRingingTimeout()`, stopping audio and vibration and transitioning cleanly to `ended` (`00:00`).
7. **Live DTMF Keypad Synthesis (`DtmfSynthesizer` & isolated `_dtmfPlayer`):**
   - **`DtmfSynthesizer` (`services/dtmf_synthesizer.dart`):** Pure-Dart ITU-T Q.23 dual-tone multi-frequency synthesizer generating 16-bit signed mono PCM WAV buffers in memory (`8000 Hz`, `140 ms`, `5 ms` linear fade-in/fade-out envelope, cached in memory for default parameters) for all 12 standard keypad keys (`0–9`, `*`, `#`) with zero bundled audio assets or external dependencies.
   - **Isolated `_dtmfPlayer` (`AudioService.playDtmfTone`):** Lazily instantiates (or accepts an injected test player via `AudioService.custom`) a dedicated `_dtmfPlayer` playing synthesized `BytesSource` buffers with `ReleaseMode.stop`, stale-generation guards, conditional stop inside `stopAll()` only when used, and clean disposal. Wired from `ActiveCallScreen` / `DialPadButton` through `CallProvider.playDtmfDigit(digit)` (active calls only) alongside `HapticFeedback.selectionClick()`, never interrupting ringtone or voice playback.

---

## 5. Stealth Blackout Mode (`StealthBlackoutScreen`)

Stealth Blackout Mode (`frontend-client/lib/screens/stealth_blackout_screen.dart`) lets users place their phone face-up looking turned off or locked while keeping the foreground countdown active:

- **Pitch-black OLED & Immersive UI:** Renders a pure `#000000` full-screen surface, enables `SystemUiMode.immersiveSticky` on mount (hiding system status/navigation bars), and restores `SystemUiMode.manual(overlays: SystemUiOverlay.values)` on dispose.
- **Covert Gestures & Haptic Confirmation:**
  - **Double-tap anywhere (while idle):** Arms the simulated call via `CallProvider.startCountdown()` with a subtle haptic confirmation (`HapticFeedback.mediumImpact`). Subsequent double-taps while counting down are ignored to prevent double-triggering.
  - **Long-press anywhere (or system back via `PopScope`):** Cancels any active countdown and exits Stealth Blackout Mode with a haptic pulse (`HapticFeedback.heavyImpact`).
- **Auto-Fading Hint & Accessibility:** Displays an ultra-low-contrast hint (`#38FFFFFF`) that fades to opacity `0.0` after 3 seconds (re-shown briefly on arm, never re-shown on countdown ticks). Exposes localized `Semantics` action nodes and keyboard shortcuts (`Enter`/`Space` to arm, `Escape` to exit) so screen-reader and keyboard users are never trapped.
- **State Ownership & Auto-Exit:** `StealthBlackoutScreen` owns zero countdown timers. `CallProvider` owns `isStealthBlackout`, permits entry (`enterStealthBlackout()`) only in `configuration` or `countdown`, holds `FLAG_KEEP_SCREEN_ON` for the entire blackout session, and automatically exits blackout upon entering `ringing`, `ended`, `reset()`, or foreground lifecycle abort.

---

## 6. Quiet Utility UI, Custom Callers, Easter Egg Pack & Accessibility

- **Custom Caller Personas (`CallerPersonaStore`):**
  - `CallerPersonaStore` (`frontend-client/lib/services/caller_persona_store.dart`) persists user-created `CallerPersona` entries as a JSON array in `shared_preferences` under `ghostbuster.custom_callers.v1` with an injectable `CallerPersonaBackend` for deterministic unit testing.
  - Enforces a cap of **20 custom callers** (`CallerPersonaStore.maxCustomCallers`), generates collision-safe `custom_<timestamp>` IDs, trims/clamps fields (name, number, relationship, avatar badge, and curated 8-color WCAG-AA `CallerPersona.avatarColorPalette`), forces `isCustom: true` / `isEasterEgg: false`, refuses overwriting or deleting protected built-in or Easter Egg IDs, and skips malformed entries without throwing.
  - Managed via `CallProvider.saveCustomPersona` and `CallProvider.deleteCustomPersona`; deleting the currently selected custom caller safely falls back to `CallerPersona.defaultPersona` and persists the change.
- **Quiet Utility Setup & Studio Voice Recorder:**
  - `StealthTriggerScreen` uses the streamlined "Quiet Utility" layout: a compact header (flat 5-tap `GhostLogo`, App Language & Theme pickers), inset Caller hero row, Delay strip, unified Audio group (Ringtone + on-device Voice Recording with active clip name & Clear), Call Behavior, and pinned bottom Arm + Stealth Blackout dock—removing the non-audible text/AI script editor, Situation/Event, Script Language, and manual Call Screen Style picker from Setup.
  - `CountdownScreen`, `CallEndedScreen`, and `VoiceScriptManagerScreen` adopt the Quiet Utility / studio voice-recorder aesthetic (no `'Bell MT'` serif font, deterministic 11-bar amplitude visualizer, and active clip rename sync with `CallProvider`).
- **Unified Platform-Adaptive Realistic Call Screens:**
  - `IncomingCallScreen` and `ActiveCallScreen` render a unified platform-adaptive realistic dark dialer layout (adapting subtly between Android Material 3 dark and iOS CallKit matte charcoal): dual-circle Decline/Answer controls on incoming; clean caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout bar + backspace on the DTMF keypad, red End Call button, zero `EmergencyScriptCard`, and the opaque `#000000` proximity cheek-guard on active earpiece calls. `CallScreenSkin` / `SetupPreferences.callSkinId` remain in models and persistence for backward compatibility.
- **Hacktoberfest Cebu 2026 Easter Egg Pack:**
  - Tapping the flat `GhostLogo` in the compact Setup header **5 times within 2.5 seconds** triggers `HapticFeedback.heavyImpact()`, unlocks the pack via `CallProvider.unlockEasterEgg()`, shows a localized unlock toast, and surfaces a persistent **Cebu Comedy Pack** toggle (`easterEggUnlocked` / `easterEggEnabled` in `SetupPreferences`).
  - When enabled, appends three clearly fictional, non-impersonating Cebu comedy callers (`tita_marites`, `lechon_express`, `sinulog_rescue`, using reserved `555` subscriber numbers) with built-in trilingual (`en`/`tl`/`ceb`) escape scripts (`CallerPersona.presetScriptFor`). Disabling the pack while an Easter Egg caller is selected safely falls back to `CallerPersona.defaultPersona`.
- **Localized Call-Screen `Semantics` & `2.0×` Text-Scale Accessibility:**
  - All incoming and active call controls—decline, answer, end call, mute, keypad, speaker, hide keypad, dialed-digits backspace, and individual keypad digits (`semanticsDialDigit`)—expose localized `Semantics` labels across English (`en`), Tagalog (`tl`), and Cebuano (`ceb`) (192 ARB keys at 100% parity).
  - Setup, countdown, incoming, active, and call-ended screens use responsive scrolling, wrapping, and flexible constraints verified overflow-free at `320×568` at **`2.0×` text scale** in `en`, `tl`, and `ceb`.

---

## 7. Setup Persistence & Zero-Telemetry Offline Policy

- **`SetupPreferencesStore` (`frontend-client/lib/services/setup_preferences_store.dart`):** Persists user setup choices—caller `personaId`, `ringtoneId`, `delaySeconds` (`10..180`), `scriptLanguage`, `localeOverride` (or device default when `null`), `ringingTimeoutSeconds` (`0` or `15..120`, fallback `0`), `autoEndOnVoiceComplete` (`bool`, fallback `false`), `callSkinId` (retained for backward compatibility, fallback `ghostbuster`), `easterEggUnlocked` (`bool`, fallback `false`), and `easterEggEnabled` (`bool`, fallback `false`)—using `shared_preferences` with an injectable storage backend for deterministic unit testing.
  - Hydrated once at app startup (`main.dart` → `CallProvider.loadPreferences()`), loading custom callers from `CallerPersonaStore` first so saved custom or Easter Egg caller IDs restore accurately, and auto-persisted on setup updates (`setPersona`, `setRingtone`, `setDelaySeconds`, `setScriptLanguage`, `setLocale`, `useSystemLocale`, `setRingingTimeoutSeconds`, `setAutoEndOnVoiceComplete`, `setCallSkin`, `unlockEasterEgg`, `setEasterEggEnabled`, `saveCustomPersona`, `deleteCustomPersona`).
  - Loaded values are validated against allowed bounds and catalogs; missing, corrupt, or out-of-range entries safely fall back to defaults without throwing, preserving full backwards compatibility with v1 and v2.1 JSON payloads that omit newer keys.
- **Strictly Offline-First & Zero-Telemetry Mobile Flow:** The Flutter mobile call flow makes **zero** network requests at runtime, and `CallEndedScreen` does not transmit session telemetry. `backend-server/` and `services/api_client.dart` remain in the repository strictly as an optional companion module unused by default.

---

## 8. Lifecycle & Keep-Screen-On Policy

- **Foreground-only countdown:** Dart `Timer.periodic` runs while the app is foregrounded. Leaving the app (`paused`, `hidden`, `detached`) cancels active timers, vibration, Stealth Blackout, and audio cleanly. Brief `inactive` overlays (e.g., pulling down the notification shade) do not cancel the countdown.
- **Android Keep-Screen-On:** `CallProvider` toggles `FLAG_KEEP_SCREEN_ON` over the `ghostbuster/screen` platform channel (`MainActivity.kt`) whenever `isStealthBlackout` is true or the call state is `countdown`, `ringing`, or `active`, and clears it on return/cancel/exit/dispose.
- **Honest simulation:** GhostBuster never places cellular calls, never spoofs carrier telephony, and does not guarantee background/locked-device timer execution.
