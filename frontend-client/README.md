# GhostBuster - Frontend Client (Flutter)

The frontend client for **GhostBuster** is an offline-first Flutter application that simulates incoming and active phone calls for tactical social escapes.

---

## Architecture Overview

```text
lib/
├── main.dart                                   # Entry point, theme, localization & Provider root
├── l10n/                                       # ARB translation sources (en, tl, ceb) & generated Dart
├── models/
│   ├── call_state.dart                         # CallLifecycleState, CallerPersona, RingtoneOption, CallSession
│   ├── voice_scenario.dart                     # User-recorded voice scenario metadata model
│   └── api_models.dart                         # Optional companion API DTOs
├── providers/
│   ├── call_provider.dart                      # Single-owner call state machine, timers, wake-lock & audio triggers
│   └── voice_script_manager_controller.dart    # On-device recording, preview & CRUD controller
├── services/
│   ├── audio_service.dart                      # Ringtone, voice & isolated file/asset preview players with race-safe sequencing
│   ├── setup_preferences_store.dart            # Validated SharedPreferences store for caller, ringtone, delay, script language & locale
│   ├── device_services.dart                    # Android FLAG_KEEP_SCREEN_ON channel & AssetProbe
│   ├── voice_recorder.dart                     # Local AAC (.m4a) microphone recorder wrapper
│   ├── voice_scenario_store.dart               # App-private audio file + SharedPreferences metadata store
│   └── api_client.dart                         # Optional companion server client (unused by default offline mobile flow)
├── screens/
│   ├── screen_preview_host.dart                # Lifecycle observer & state-driven screen router
│   ├── stealth_trigger.dart                    # Setup screen (caller, delay, ringtone preview, voice onboarding, local scripts, language, theme)
│   ├── countdown_screen.dart                   # Live foreground countdown & cancel controls
│   ├── incoming_call_ui.dart                   # Simulated incoming call UI (slide or tap to answer)
│   ├── active_call_ui.dart                     # Simulated active call UI, duration timer, script card & dial pad
│   ├── call_ended_screen.dart                  # Zero-telemetry call summary & config-preserving return to setup
│   └── voice_script_manager_screen.dart        # In-app voice recorder & saved scenario manager
├── theme/
│   └── app_theme.dart                          # Light & dark GhostPalette theme extensions + persistence
└── widgets/
    ├── call_screen_components.dart             # Shared dark call-screen UI primitives
    ├── dial_pad_button.dart                    # Circular dial-pad button widget
    ├── ghost_logo.dart                         # Brand header logo widget
    └── slide_button.dart                       # Accessible slide-to-answer control
```

See [`../docs/architecture/overview.md`](../docs/architecture/overview.md) for the full state-machine contract, [`../docs/features/voice-script-manager.md`](../docs/features/voice-script-manager.md) for on-device recording details, and [`../docs/engineering/testing-ci-and-backlog.md`](../docs/engineering/testing-ci-and-backlog.md) for testing, CI, and the v2 backlog.

---

## Localization (English, Tagalog, Cebuano)

Supported locales:
1. **English (`en`)** — default fallback
2. **Tagalog (`tl`)**
3. **Cebuano / Bisaya (`ceb`)**

Translations are generated from `lib/l10n/app_<locale>.arb` via `flutter gen-l10n` (also run automatically on build via `generate: true` in `pubspec.yaml`).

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
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

Run locally:

```bash
flutter run            # Connected Android device or emulator
flutter run -d chrome  # Web preview
```

---

## Assets, Persistence & Safe Fallback

- **Ringtones (`assets/audio/`)**: Five licensed Pixabay MP3 ringtones are bundled out of the box (`telephone`, `ringing`, `classic`, `modern1`, `modern2`) and can be previewed directly on the setup screen via `AudioService.playPreviewAsset`. See [`assets/audio/README.md`](assets/audio/README.md).
- **Voice Audio**: Users can record custom voices directly inside the app via **Voice scripts** (or via the actionable missing-voice banner on setup), or stage optional bundled persona tracks (`peer_mom.mp3`, `peer_landlord.mp3`). Missing tracks degrade gracefully without crashing.
- **Setup Persistence & Offline Guarantees**: Caller persona, ringtone, countdown delay, script language, and UI locale persist locally via `SetupPreferencesStore` (`shared_preferences`). The mobile call flow makes zero network or telemetry requests.
- **Fonts (`assets/fonts/`)**: System typography fallback is used by default. See [`assets/fonts/README.md`](assets/fonts/README.md).
