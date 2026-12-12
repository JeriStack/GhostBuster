<p align="center">
  <img src="docs/assets/ghostbuster-mascot.jpg" alt="GhostBuster Mascot" width="220" />
</p>

<h1 align="center">GhostBuster 👻</h1>

<p align="center">
  <strong>Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)</strong><br />
  <em>Cebu Tech Community · October 26, 2026</em>
</p>

<p align="center">
  An open-source, strictly offline-first, zero-telemetry Flutter application for orchestrating tactical social escapes using realistic simulated incoming calls, custom countdown delays, bundled ringtones, on-device voice script recordings, and trilingual localization.
</p>

---

## 1. Project Overview

**GhostBuster** simulates a controlled incoming phone call sequence locally on-device—no cellular network, no telephony spoofing, no background telemetry, and no cloud backend required. Users configure a caller persona, preview and select a ringtone, set a countdown delay, and optionally record a custom on-device voice script, then arm the countdown, slide (or tap) to answer, play their chosen voice script, and hang up cleanly.

### Key Capabilities (v2.1)
- **Stealth Blackout Mode**: Pitch-black OLED (`#000000`) full-screen mode (`StealthBlackoutScreen`) using `SystemUiMode.immersiveSticky` and `FLAG_KEEP_SCREEN_ON`, covert double-tap to arm, long-press (or back) to cancel/exit with haptic feedback, auto-fading hints, and localized screen-reader & keyboard accessibility.
- **Audio Realism & Call Controls**: Earpiece-by-default voice audio routing with live loudspeaker (`setSpeakerEnabled`) and mute (`setVoiceMuted`) toggles during active calls, transient audio-focus contexts, synced incoming ring vibration (`RingVibrationController`), configurable automatic ringing timeout (`Off` / `20s` / `35s` / `60s`), and optional auto-hang-up on natural voice completion (`onVoiceComplete`).
- **Strictly Offline-First & Zero Telemetry**: Core call simulation, 5 licensed Pixabay ringtones, local trilingual escape script templates (`en`/`tl`/`ceb`), and on-device voice recordings run completely offline with zero silent HTTP requests or session telemetry.
- **Persisted Setup Preferences**: `SetupPreferencesStore` automatically saves and restores your caller persona, ringtone, countdown delay (`10–180s`), ringing timeout, auto-end toggle, script language, and UI locale across app restarts via `shared_preferences`.
- **Ringtone Preview & Actionable Onboarding**: Audition bundled ringtones directly on the setup screen before arming (auto-stopped on ringtone change, Stealth Blackout entry, navigation, or countdown start), paired with an actionable missing-voice readiness banner that opens the Voice Script Manager in one tap.
- **Centralized State Machine**: Single-owner `CallProvider` managing `configuration → countdown → ringing → active → ended` transitions, timers, wake-lock (`FLAG_KEEP_SCREEN_ON` on Android), vibration, and race-safe audio sequencing.
- **In-App Voice Script Manager**: Record, preview, save, rename, delete, and assign custom voice scripts stored in app-private storage.
- **Trilingual Localization & Themes**: Native **English (`en`)**, **Tagalog (`tl`)**, and **Cebuano / Bisaya (`ceb`)** UI with in-app language switching and built-in light/dark `GhostPalette` themes alongside an authentic dark call-screen UI.

---

## 2. Repository Structure

```text
GhostBuster/
├── .github/
│   ├── scripts/
│   │   └── check_repo_hygiene.py   # Docs links, secrets & conflict-marker CI guard
│   ├── workflows/
│   │   └── flutter-ci.yml          # CI: Flutter, Android debug APK, Python tools & repo hygiene
│   ├── dependabot.yml              # Weekly grouped GitHub Actions updates
│   └── pull_request_template.md    # PR verification & privacy checklist
├── docs/                           # Categorized documentation hub
│   ├── README.md                   # Documentation index
│   ├── assets/
│   │   └── ghostbuster-mascot.jpg  # Official GhostBuster mascot artwork
│   ├── architecture/
│   │   └── overview.md             # System layout, state machine, persistence, audio & lifecycle policies
│   ├── features/
│   │   └── voice-script-manager.md # On-device voice recording architecture & privacy spec
│   └── engineering/
│       └── testing-ci-and-backlog.md # Automated tests, CI, platform limitations & v2 backlog
├── frontend-client/                # Primary Flutter application (Android, iOS, Web)
│   ├── android/                    # Android project & keep-screen-on platform channel
│   ├── ios/                        # iOS runner configuration
│   ├── web/                        # Web entrypoint & manifest
│   ├── assets/
│   │   ├── audio/                  # 5 bundled Pixabay ringtones + audio asset licensing guide
│   │   └── fonts/                  # Optional custom typography guide (system font fallback)
│   ├── lib/
│   │   ├── main.dart               # App entrypoint, theme, persisted setup bootstrap & provider root
│   │   ├── l10n/                   # ARB localization sources (en, tl, ceb) & generated delegates
│   │   ├── models/                 # CallLifecycleState, CallerPersona, RingtoneOption, VoiceScenario
│   │   ├── providers/              # CallProvider & VoiceScriptManagerController
│   │   ├── screens/                # Setup, stealth_blackout_screen.dart, countdown, incoming, active, ended & voice manager screens
│   │   ├── services/               # AudioService (routing/mute/onVoiceComplete), SetupPreferencesStore, RingVibrationController, device services, recorder, voice store, optional API client
│   │   ├── theme/                  # Light & dark GhostPalette themes
│   │   └── widgets/                # SlideButton, DialPadButton, GhostLogo & call components
│   ├── test/                       # Unit, widget, timing, persistence, audio-ordering & layout tests
│   └── README.md                   # Flutter client guide
├── backend-tools/                  # Local Python dev CLI (offline TTS, audio validation & staging)
│   ├── scripts/                    # text_to_speech.py, audio_validation.py, stage_asset.py, clone_peer.py
│   ├── tests/                      # Offline unit & CLI tests
│   ├── voice_samples/              # Private authorized input samples (git-ignored)
│   ├── output_assets/              # Unreviewed local outputs (git-ignored)
│   └── README.md                   # Audio tooling & consent guide
├── backend-server/                 # Optional FastAPI + SQLite companion service (unused by default offline app)
│   ├── app/                        # Routers, services, SQLAlchemy models & schemas
│   ├── tests/                      # FastAPI test suite
│   └── README.md                   # Companion API server guide
├── CODE_OF_CONDUCT.md              # Community standards & enforcement contacts
├── CONTRIBUTING.md                 # Branching, commit conventions & PR checklist
├── LICENSE                         # MIT License
├── README.md                       # Root documentation
└── SECURITY.md                     # Vulnerability reporting & security guarantees
```

---

## 3. Technology Stack

- **Frontend**: Flutter `3.47.7` (Dart `>=3.0.0 <4.0.0`), Material 3, `provider`, `audioplayers`, `record`, `path_provider`, `shared_preferences`, `permission_handler`.
- **Localization**: `flutter_localizations`, `intl`, ARB files (`en`, `tl`, `ceb`) generated via `flutter gen-l10n`.
- **Dev Audio Tooling**: Python `3.10+` standard library (`argparse`, `unittest`, Windows SAPI5 TTS via PowerShell).
- **Optional Companion API**: Python FastAPI + SQLite (`backend-server/`).
- **CI**: GitHub Actions (`.github/workflows/flutter-ci.yml`).

---

## 4. Quickstart

### A. Flutter Frontend (`frontend-client/`)

```bash
cd frontend-client
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter run
```

To build an Android debug APK:

```bash
flutter build apk --debug
```

### B. Local Python Audio Tools (`backend-tools/`)

```powershell
cd backend-tools
python -m compileall scripts tests
python -m unittest discover -s tests -v
```

See [`backend-tools/README.md`](backend-tools/README.md) for offline TTS generation, validation, and asset staging instructions.

### C. Optional Companion Server (`backend-server/`)

The Flutter app runs completely offline without `backend-server/`. If you want to run or test the optional FastAPI service locally, see [`backend-server/README.md`](backend-server/README.md).

---

## 5. Documentation Hub

- [`docs/README.md`](docs/README.md) — Categorized documentation index.
- [`docs/architecture/overview.md`](docs/architecture/overview.md) — System architecture, state machine contract, audio lifecycle, and platform policies.
- [`docs/features/voice-script-manager.md`](docs/features/voice-script-manager.md) — On-device voice recording workflow, storage, permissions, and privacy guarantees.
- [`docs/engineering/testing-ci-and-backlog.md`](docs/engineering/testing-ci-and-backlog.md) — Automated tests, CI pipeline, known limitations, and prioritized v2 backlog.
- [`frontend-client/README.md`](frontend-client/README.md) — Flutter client structure, localization, and platform notes.
- [`frontend-client/assets/audio/README.md`](frontend-client/assets/audio/README.md) — Bundled ringtone licenses and optional voice asset rules.
- [`backend-tools/README.md`](backend-tools/README.md) — Local Python voice-asset CLI and consent guidelines.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — Contribution workflow and required checks.
- [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) — Community standards and enforcement contacts.
- [`SECURITY.md`](SECURITY.md) — Private vulnerability reporting and offline privacy guarantees.

---

## 6. Maintainers & Community

- **Repository:** <https://github.com/donaldycottonacao/GhostBuster>
- **Lead Maintainer:** Jeril Mark Estinsu
- **Core Maintainer:** Kevin Quijano
- **Contact / Security:** [jerilpalin@gmail.com](mailto:jerilpalin@gmail.com)

---

## 7. Legal & Ethical Policy

GhostBuster is strictly a **local simulated call generator** for benign personal boundary management. It does **not**:
- Place real cellular calls or spoof caller ID on carrier networks.
- Impersonate emergency services, public officials, or real organizations.
- Permit unauthorized voice cloning or non-consensual voice redistribution.

---

## 8. License

Licensed under the [MIT License](LICENSE).
