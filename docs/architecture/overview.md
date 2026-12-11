# GhostBuster Architecture & State Machine

This document describes the repository layout, layered Flutter client design, call state-machine contract, audio sequencing pipeline, and platform lifecycle policies.

---

## 1. Repository Layout

```text
GhostBuster/
├── .github/workflows/flutter-ci.yml   # CI: Flutter format, analyze, test, Android APK & Python checks
├── docs/                              # Categorized documentation hub
│   ├── README.md                      # Documentation index
│   ├── architecture/                  # System architecture, state machine & lifecycle specs
│   ├── features/                      # Feature-specific designs & privacy specs
│   └── engineering/                   # Testing, CI, platform limitations & v2 backlog
├── frontend-client/                   # Primary Flutter client (Android, iOS, Web)
├── backend-tools/                     # Local Python dev CLI for offline TTS, validation & staging
├── backend-server/                    # Optional FastAPI + SQLite companion service (not required offline)
├── CONTRIBUTING.md                    # Branching, commit & PR workflow
├── LICENSE                            # MIT License
└── README.md                          # Project overview & quickstart
```

---

## 2. Layered Frontend Architecture (`frontend-client/lib/`)

| Layer | Directory / Files | Responsibility |
| :--- | :--- | :--- |
| **Entry & Theme** | `main.dart`, `theme/app_theme.dart` | App bootstrap, `GhostPalette` light/dark theme extension, locale delegates. |
| **Models** | `models/call_state.dart`, `models/voice_scenario.dart`, `models/api_models.dart` | `CallLifecycleState` (`CallState`), `CallerPersona`, `RingtoneOption`, `CallSession`, `VoiceScenario`. |
| **State Controllers** | `providers/call_provider.dart`, `providers/voice_script_manager_controller.dart` | Single-owner call state machine, countdown/active timers, wake-lock toggle, recording/preview controller. |
| **Services** | `services/audio_service.dart`, `services/device_services.dart`, `services/voice_recorder.dart`, `services/voice_scenario_store.dart`, `services/api_client.dart` | Dual-player audio sequencing, Android keep-screen-on channel, asset probe, AAC recording, local storage, optional API fallback client. |
| **Screens** | `screens/screen_preview_host.dart`, `screens/stealth_trigger.dart`, `screens/countdown_screen.dart`, `screens/incoming_call_ui.dart`, `screens/active_call_ui.dart`, `screens/call_ended_screen.dart`, `screens/voice_script_manager_screen.dart` | Presentation and user intent forwarding (no independent call timers in screens). |
| **Widgets** | `widgets/slide_button.dart`, `widgets/dial_pad_button.dart`, `widgets/call_screen_components.dart`, `widgets/ghost_logo.dart` | Reusable call UI primitives, accessible slide-to-answer control, brand logo. |
| **Localization** | `l10n/app_{en,tl,ceb}.arb` + generated `app_localizations*.dart` | English (`en`), Tagalog (`tl`), and Cebuano/Bisaya (`ceb`) resources via `flutter gen-l10n`. |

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
| `countdown` | Timer reaches `0` | Cancel countdown timer; start looping ringtone. | `ringing` |
| `countdown` | `cancelCountdown()` | Cancel timer, release keep-screen-on, preserve user setup. | `configuration` |
| `ringing` | `answerCall()` | Stop ringtone **before** starting selected recorded voice file (or persona asset); start simulated duration timer. | `active` |
| `ringing` | `declineCall()` / `handleRingingTimeout()` | Stop all audio, preserve setup, record `00:00` duration. | `ended` |
| `active` | `endCall()` | Stop voice playback & duration timer, freeze duration. | `ended` |
| `ended` | `returnToSetup()` | Idempotent `stopAll()`, release keep-screen-on, retain setup choices. | `configuration` |
| Any active state | App `paused`/`hidden`/`detached` or `reset()` | Cancel timers, stop all audio, release keep-screen-on, return safely to `configuration`. | `configuration` |

### Core Invariants
- Only one simulated call session and timer may run at a time.
- Ringtone loops **only** in `ringing` and is always stopped before voice playback starts.
- If stopping the ringtone throws, voice playback is skipped to prevent audio overlap.
- Generation guards discard stale async audio callbacks after hang-up, reset, or disposal.
- `stopAll()` and `dispose()` are idempotent and contain player errors safely.

---

## 4. Audio Pipeline & Assets

`AudioService` maintains isolated players for looping ringtones, call voice playback, and voice-manager previews:

1. **Ringtones (5 bundled, Pixabay license):** `telephone` (default), `ringing`, `classic`, `modern1`, `modern2` under `frontend-client/assets/audio/`. See [`frontend-client/assets/audio/README.md`](../../frontend-client/assets/audio/README.md) for licensing details.
2. **Voice Audio Precedence on Answer:**
   - First: user-selected on-device recording from the [Voice Script Manager](../features/voice-script-manager.md) (`DeviceFileSource`).
   - Fallback: bundled persona asset (`CallerPersona.audioTrackAsset`), if staged.
   - Missing assets never crash the app; `AudioService` logs and degrades safely, and `AssetProbe` surfaces a non-blocking audio readiness warning on setup.

---

## 5. Lifecycle & Keep-Screen-On Policy

- **Foreground-only countdown:** Dart `Timer.periodic` runs while the app is foregrounded. Leaving the app (`paused`, `hidden`, `detached`) cancels active timers and audio cleanly. Brief `inactive` overlays (e.g., pulling down the notification shade) do not cancel the countdown.
- **Android Keep-Screen-On:** `CallProvider` toggles `FLAG_KEEP_SCREEN_ON` over the `ghostbuster/screen` platform channel (`MainActivity.kt`) during `countdown`, `ringing`, and `active`, and clears it on return/cancel/dispose.
- **Honest simulation:** GhostBuster never places cellular calls, never spoofs carrier telephony, and does not guarantee background/locked-device timer execution.
