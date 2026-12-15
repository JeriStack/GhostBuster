# GhostBuster - Frontend Client (Flutter)

The frontend client for **GhostBuster** is an offline-first Flutter application that simulates incoming and active phone calls for tactical social escapes.

---

## Architecture Overview

```text
lib/
├── main.dart                                   # Entry point, theme, localization & Provider root
├── l10n/                                       # ARB translation sources (en, tl, ceb — 192 keys) & generated Dart
├── models/
│   ├── call_state.dart                         # CallLifecycleState, CallerPersona, CallScreenSkin, RingtoneOption, CallSession
│   ├── voice_scenario.dart                     # User-recorded voice scenario metadata model
│   └── api_models.dart                         # Optional companion API DTOs
├── providers/
│   ├── call_provider.dart                      # Single-owner call state machine, custom callers, call skins, DTMF, Easter Egg, Stealth Blackout & timers
│   └── voice_script_manager_controller.dart    # On-device recording, preview & CRUD controller
├── services/
│   ├── audio_service.dart                      # Ringtone, earpiece/speaker voice, live mute, onVoiceComplete, isolated preview & DTMF players
│   ├── caller_persona_store.dart               # Corruption-tolerant SharedPreferences store for custom callers (ghostbuster.custom_callers.v1, max 20)
│   ├── dtmf_synthesizer.dart                   # Pure-Dart ITU-T Q.23 16-bit mono PCM WAV DTMF keypad tone synthesizer
│   ├── setup_preferences_store.dart            # Validated SharedPreferences store for caller, ringtone, delay, skin, realism & Easter Egg prefs
│   ├── device_services.dart                    # Android FLAG_KEEP_SCREEN_ON channel, RingVibrationController & AssetProbe
│   ├── voice_recorder.dart                     # Local AAC (.m4a) microphone recorder wrapper
│   ├── voice_scenario_store.dart               # App-private audio file + SharedPreferences metadata store
│   └── api_client.dart                         # Optional companion server client (unused by default offline mobile flow)
├── screens/
│   ├── screen_preview_host.dart                # Lifecycle observer & state-driven screen router (including Stealth Blackout & skins/DTMF wiring)
│   ├── stealth_trigger.dart                    # Quiet Utility Setup screen (compact header with 5-tap GhostLogo, App Language & Theme, Caller hero row, Delay strip, unified Audio group, Call Behavior, pinned Arm + Stealth Blackout dock)
│   ├── stealth_blackout_screen.dart            # Pure #000000 OLED Stealth Blackout Mode (immersiveSticky, double-tap arm, long-press cancel/exit)
│   ├── countdown_screen.dart                   # Quiet Utility live foreground countdown & cancel controls
│   ├── incoming_call_ui.dart                   # Platform-adaptive realistic dark incoming call UI (dual-circle Decline/Answer)
│   ├── active_call_ui.dart                     # Platform-adaptive dark active call UI (caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout + backspace DTMF keypad, red End Call, #000000 proximity cheek-guard)
│   ├── call_ended_screen.dart                  # Quiet Utility zero-telemetry call summary & config-preserving return to setup
│   └── voice_script_manager_screen.dart        # Studio voice-recorder aesthetic in-app recorder (deterministic 11-bar amplitude visualizer, active clip rename sync) & saved scenario manager
├── theme/
│   └── app_theme.dart                          # Light & dark GhostPalette theme extensions + persistence
└── widgets/
    ├── call_screen_components.dart             # Shared dark call-screen UI primitives & localized Semantics
    ├── dial_pad_button.dart                    # Circular DTMF dial-pad button widget with localized Semantics
    ├── ghost_logo.dart                         # Brand header logo widget (5-tap Easter Egg unlock trigger)
    └── slide_button.dart                       # Accessible slide-to-answer control
```

See [`../docs/architecture/overview.md`](../docs/architecture/overview.md) for the full state-machine contract, [`../docs/features/voice-script-manager.md`](../docs/features/voice-script-manager.md) for on-device recording details, and [`../docs/engineering/testing-ci-and-backlog.md`](../docs/engineering/testing-ci-and-backlog.md) for testing, CI, and the v2 backlog.

---

## Localization (English, Tagalog, Cebuano)

Supported locales:
1. **English (`en`)** — default fallback
2. **Tagalog (`tl`)**
3. **Cebuano / Bisaya (`ceb`)**

Translations (192 keys at 100% parity across `en`, `tl`, and `ceb`) are generated from `lib/l10n/app_<locale>.arb` via `flutter gen-l10n` (also run automatically on build via `generate: true` in `pubspec.yaml`).

### Adding a New Language
1. Create `lib/l10n/app_<locale>.arb` matching all keys in `lib/l10n/app_en.arb`.
2. Run `flutter gen-l10n`.
3. Verify parity and layout tests with `flutter test test/localization_and_assets_test.dart`.

---

## Setup & Verification

From `frontend-client/`:

```bash
flutter pub get
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
dart tool/fast_test.dart --shards=4 --reporter=compact
flutter build apk --debug --no-pub
```

Run locally:

```bash
flutter run            # Connected Android device or emulator
flutter run -d chrome  # Web preview
```

---

## Assets, Persistence & Safe Fallback

- **Quiet Utility UI/UX, Custom Callers, DTMF & Easter Egg**: Create, edit, and delete up to 20 custom callers locally via `CallerPersonaStore` (`ghostbuster.custom_callers.v1`) with WCAG-AA avatar colors and initials/badges. The Setup screen uses the streamlined "Quiet Utility" layout (compact header with flat 5-tap `GhostLogo` & App Language/Theme pickers, inset Caller hero row, Delay strip, unified Audio group with Ringtone + on-device Voice Recording active clip name & Clear, Call Behavior, and pinned bottom Arm + Stealth Blackout dock, removing non-audible text/AI script editor, Situation/Event, Script Language, and manual Call Screen Style picker). `IncomingCallScreen` and `ActiveCallScreen` use a unified platform-adaptive realistic dark dialer (dual-circle Decline/Answer on incoming; clean caller + live tabular timer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout bar + backspace on the DTMF keypad playing pure-Dart ITU-T Q.23 tones via `DtmfSynthesizer` on isolated `_dtmfPlayer`, red End Call button, zero `EmergencyScriptCard`, and `#000000` proximity cheek-guard). `CountdownScreen`, `CallEndedScreen`, and `VoiceScriptManagerScreen` use the Quiet Utility / studio voice-recorder aesthetic (no `'Bell MT'`, deterministic 11-bar amplitude visualizer, active clip rename sync). Tap the flat `GhostLogo` 5 times to unlock the **Hacktoberfest Cebu 2026 Easter Egg Pack** (persisted toggle + 3 fictional trilingual comedy callers); enjoy localized call-screen `Semantics` and `320×568 @ 2.0×` text-scale accessibility across `en`/`tl`/`ceb`.
- **Stealth Blackout Mode (`stealth_blackout_screen.dart`)**: Pitch-black `#000000` OLED surface with `SystemUiMode.immersiveSticky` and `FLAG_KEEP_SCREEN_ON`, covert double-tap to arm, long-press (or system back) to cancel and exit with haptic confirmation, auto-fading hints, and localized `Semantics` / keyboard shortcuts (`Enter`/`Space`, `Escape`).
- **Audio Realism & Call Controls (v2.1)**: Voice playback defaults to earpiece routing (`AudioService.setSpeakerEnabled`) with live speakerphone and mute (`setVoiceMuted`) toggles on `ActiveCallScreen`, synced ring vibration pulses (`RingVibrationController`), configurable automatic ringing timeout (`Off` / `20s` / `35s` / `60s`), and optional auto-end on natural voice completion (`onVoiceComplete`).
- **Ringtones (`assets/audio/`)**: Five licensed Pixabay MP3 ringtones are bundled out of the box (`telephone`, `ringing`, `classic`, `modern1`, `modern2`) and can be previewed directly on the setup screen via `AudioService.playPreviewAsset`. See [`assets/audio/README.md`](assets/audio/README.md).
- **Voice Audio**: Users can record custom voices directly inside the app via **Voice scripts** (shown inside the unified Audio group on Setup with the active clip name and Clear button, or via the actionable missing-voice banner), or stage optional bundled persona tracks (`peer_mom.mp3`, `peer_landlord.mp3`). Missing tracks degrade gracefully without crashing.
- **Setup Persistence & Offline Guarantees**: Caller persona, custom callers (`CallerPersonaStore`), ringtone, countdown delay, ringing timeout, auto-end on voice completion, Easter Egg unlock/toggle state, and UI locale persist locally via `shared_preferences` (`SetupPreferencesStore`), while saved voice recordings persist locally via `VoiceScenarioStore`. The mobile call flow makes zero network or telemetry requests.
- **Fonts (`assets/fonts/`)**: System typography fallback is used by default. See [`assets/fonts/README.md`](assets/fonts/README.md).
