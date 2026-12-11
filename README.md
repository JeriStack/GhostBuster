# GhostBuster 👻

> **Hacktoberfest Cebu 2026 Winner — Most Funny / Easter Egg · VC Devs (Team VCDev's)** *(Cebu Tech Community · October 26, 2026)*

An open-source, offline-first Flutter application for orchestrating tactical social escapes using realistic simulated incoming calls, custom countdown delays, bundled ringtones, on-device voice script recordings, and trilingual localization.

---

## 1. Project Overview

**GhostBuster** simulates a controlled incoming phone call sequence locally on-device—no cellular network, no telephony spoofing, and no mandatory cloud backend. Users configure a caller persona, ringtone, delay, and optional on-device voice recording, then arm the countdown, slide (or tap) to answer, play their chosen voice script, and hang up cleanly.

### Key Capabilities
- **Offline-First & Private**: Core call simulation, 5 licensed Pixabay ringtones, and on-device voice recordings work completely offline.
- **Centralized State Machine**: Single-owner `CallProvider` managing `configuration → countdown → ringing → active → ended` transitions, timers, wake-lock (`FLAG_KEEP_SCREEN_ON` on Android), and audio sequencing.
- **In-App Voice Script Manager**: Record, preview, save, rename, delete, and assign custom voice scripts stored in app-private storage.
- **Trilingual Localization**: Native **English (`en`)**, **Tagalog (`tl`)**, and **Cebuano / Bisaya (`ceb`)** UI with in-app language switching.
- **Light & Dark Themes**: Built-in `GhostPalette` theme switcher alongside an authentic dark call-screen theme.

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
│   ├── architecture/
│   │   └── overview.md             # System layout, state machine, audio & lifecycle policies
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
│   │   ├── main.dart               # App entrypoint, theme & provider root
│   │   ├── l10n/                   # ARB localization sources (en, tl, ceb) & generated delegates
│   │   ├── models/                 # CallLifecycleState, CallerPersona, RingtoneOption, VoiceScenario
│   │   ├── providers/              # CallProvider & VoiceScriptManagerController
│   │   ├── screens/                # Setup, countdown, incoming, active, ended & voice manager screens
│   │   ├── services/               # AudioService, device services, recorder, local store, API client
│   │   ├── theme/                  # Light & dark GhostPalette themes
│   │   └── widgets/                # SlideButton, DialPadButton, GhostLogo & call components
│   ├── test/                       # Unit, widget, timing, audio-ordering & layout tests
│   └── README.md                   # Flutter client guide
├── backend-tools/                  # Local Python dev CLI (offline TTS, audio validation & staging)
│   ├── scripts/                    # text_to_speech.py, audio_validation.py, stage_asset.py, clone_peer.py
│   ├── tests/                      # Offline unit & CLI tests
│   ├── voice_samples/              # Private authorized input samples (git-ignored)
│   ├── output_assets/              # Unreviewed local outputs (git-ignored)
│   └── README.md                   # Audio tooling & consent guide
├── backend-server/                 # Optional FastAPI + SQLite companion service (not required offline)
│   ├── app/                        # Routers, services, SQLAlchemy models & schemas
│   ├── tests/                      # FastAPI test suite
│   └── README.md                   # Companion API server guide
├── CONTRIBUTING.md                 # Branching, commit conventions & PR checklist
├── LICENSE                         # MIT License
└── README.md                       # Root documentation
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

---

## 6. Legal & Ethical Policy

GhostBuster is strictly a **local simulated call generator** for benign personal boundary management. It does **not**:
- Place real cellular calls or spoof caller ID on carrier networks.
- Impersonate emergency services, public officials, or real organizations.
- Permit unauthorized voice cloning or non-consensual voice redistribution.

---

## 7. License

Licensed under the [MIT License](LICENSE).
