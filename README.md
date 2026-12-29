<div align="center">

<img src="docs/assets/ghostbuster-mascot.jpg" alt="GhostBuster Mascot" width="210" />

# GhostBuster 👻

**Offline-first simulated tactical escape calls for Flutter — discreet, realistic, and unapologetically petty.**

[![CI](https://github.com/JeriStack/GhostBuster/actions/workflows/flutter-ci.yml/badge.svg)](https://github.com/JeriStack/GhostBuster/actions/workflows/flutter-ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.47.7-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13.5-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/Target-Android%20%7C%20Web-3DDC84?logo=android&logoColor=white)
![Languages](https://img.shields.io/badge/Languages-EN%20%7C%20TL%20%7C%20CEB-8BC49A)
![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline%20%E2%80%A2%20Zero%20Telemetry-1B261F)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

🏆 **Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)**  
*Cebu Tech Community · October 26, 2026*

[Overview](#project-overview) • [Architecture](#architecture--repository-structure) • [Workflows & UML](#role-workflows--uml-diagrams) • [Quickstart](#quickstart) • [Docs](#documentation-hub) • [Maintainers](#maintainers--community)

</div>

---

## Project Overview

**GhostBuster** simulates a realistic incoming and active phone call sequence locally on-device—no cellular network, no telephony spoofing, no background telemetry, and no cloud backend required. Configure a caller persona, preview and pick a ringtone, record a custom voice script on-device, drop into **Stealth Blackout Mode**, double-tap under the table to arm, answer on earpiece, and step out cleanly.

### Key Capabilities (v2.3)

| Capability | Highlights |
| :--- | :--- |
| 👤 **My Contact, Dialer & Easter Egg** | Manage up to 20 local contacts in **MY CONTACT** (`CallerPersonaStore`) with persistent local caller photos (`image_picker`), auto-assigned WCAG-AA avatar colors & initials, and 11-digit phone number validation; unified platform-adaptive realistic dark dialer (dual-circle Decline/Answer on incoming; Mute/Keypad/Speaker row, live dialed-digits readout + backspace on DTMF keypad using pure-Dart ITU-T Q.23 PCM WAV `DtmfSynthesizer` on isolated `_dtmfPlayer`, `#000000` proximity cheek-guard); and tap the flat `GhostLogo` 5× to unlock the **Hacktoberfest Cebu 2026 Easter Egg Pack** (persisted toggle + 3 fictional trilingual comedy callers). |
| 🕶️ **Stealth Blackout Mode** | Pitch-black `#000000` OLED immersive screen (`SystemUiMode.immersiveSticky` with clean `SystemUiMode.manual` restore + Android `FLAG_KEEP_SCREEN_ON`), auto-fading hint, covert **double-tap to arm**, **long-press / back to cancel & exit**, haptic feedback, and full TalkBack/VoiceOver & keyboard accessibility. |
| 🎙️ **Studio Voice Script Manager** | Record, pause/resume, preview (with deterministic 11-bar amplitude visualizer), rename (with active clip name sync), delete, and assign custom AAC (`.m4a`) voice recordings stored strictly in app-private local storage—zero cloud uploads. |
| 🔊 **Audio, Proximity & Call Realism** | 5 bundled Pixabay ringtones with setup preview and DND-safe loudspeaker playback (`AndroidUsageType.media`), **earpiece-by-default** voice routing with seamless no-restart mid-call **Speaker** (`PlatformCallAudioRouteController`) and **Mute** (`setVoiceMuted`), native Android `Vibrator` ring cadence (`USAGE_MEDIA`, cancelled on `onPause`/`onStop`/`onDestroy`), native Android/iOS proximity sensor `#000000` cheek-guard (`ghostbuster/proximity`), configurable ringing timeout (`Never`/`20s`/`35s`/`60s`), and optional auto-hang-up when the voice finishes. |
| 💾 **Quiet Utility Setup & Persisted Prefs** | Streamlined "Quiet Utility" setup (compact header with flat 5-tap `GhostLogo`, App Language & 3-option Theme pickers, inset **MY CONTACT** hero row, Delay strip, unified Audio group with Ringtone + on-device Voice Recording active clip name & Clear, Call Behavior, and pinned bottom Arm + Stealth Blackout dock); `SetupPreferencesStore` & `CallerPersonaStore` persist contacts, photos, ringtone, delay (`10–180s`), ringing timeout, auto-end toggle, Easter Egg state, and UI locale across restarts with zero HTTP calls. |
| 🌍 **Trilingual & Accessible UX** | Native **English (`en`)**, **Tagalog (`tl`)**, and **Cebuano / Bisaya (`ceb`)** UI (203 keys at 100% parity), localized call-screen `Semantics`, `>= 48dp` touch targets, `2.0×` text-scale accessibility, and Light (Crisp Paper) & Dark (Matte Obsidian) `GhostPalette` themes. |

---

## Architecture & Repository Structure

GhostBuster follows a strict **offline-first layered architecture** where presentation screens forward user intents to single-owner `ChangeNotifier` controllers, and all media, storage, and hardware calls live behind injectable, testable service boundaries.

```mermaid
flowchart TB
    subgraph Client["Flutter Client (frontend-client/) — 100% Offline Runtime"]
        UI["Presentation Screens & Widgets\nSetup · StealthBlackout · Countdown · Incoming · Active · Ended · VoiceManager"]
        CP["CallProvider\nState Machine · Timers · Blackout · WakeLock"]
        VC["VoiceScriptManagerController\nRecord · Preview · CRUD"]
        AS["AudioService & DtmfSynthesizer\nRingtone · Voice (Earpiece/Speaker) · Preview · DTMF"]
        DS["DeviceServices\nScreenWake · Proximity · AudioRoute · RingVibration · AssetProbe"]
        PS["SetupPreferencesStore & CallerPersonaStore\nSharedPreferences (v1/v2 JSON · max 20 callers)"]
        VR["VoiceRecorder & VoiceScenarioStore\nAAC (.m4a) + App-Private Storage"]
        ASSETS["Bundled Assets\n5 Pixabay Ringtones · Optional Persona Clips"]

        UI --> CP
        UI --> VC
        CP --> AS
        CP --> DS
        CP --> PS
        VC --> VR
        VC --> AS
        AS --> ASSETS
        AS --> VR
    end

    subgraph DevTools["Developer Asset CLI (backend-tools/)"]
        CLI["text_to_speech.py · audio_validation.py · stage_asset.py"]
    end

    subgraph OptionalAPI["Optional Companion (backend-server/)"]
        API["FastAPI + SQLite (Unused by default offline app)"]
    end

    CLI -. "Human-approved staging only" .-> ASSETS
```

### Repository Structure

```text
GhostBuster/
├── .github/
│   ├── ISSUE_TEMPLATE/                 # Structured YAML forms (bug, feature, l10n) & routing config
│   ├── scripts/
│   │   └── check_repo_hygiene.py       # Docs links, secrets & conflict-marker CI guard
│   ├── workflows/
│   │   ├── flutter-ci.yml              # 4-job Node 24 CI: Flutter, Android APK, Python & hygiene
│   │   ├── android-release.yml         # Tag/manual signed R8 APK + AAB + SHA256SUMS release pipeline
│   │   └── web-demo.yml                # GitHub Pages live Flutter web preview deployment
│   ├── CODEOWNERS                      # Automatic maintainer review routing for sensitive paths
│   ├── dependabot.yml                  # Weekly grouped Actions, Flutter pub & Gradle updates (targets develop)
│   ├── pull_request_template.md        # PR verification & privacy checklist
│   └── release.yml                     # Categorized auto-generated GitHub release notes
├── docs/                               # Categorized living documentation hub
│   ├── README.md                       # Documentation index
│   ├── assets/
│   │   ├── ghostbuster-mascot.jpg      # Official GhostBuster mascot artwork
│   │   └── social-preview.png          # 1280×640 GitHub Open Graph social banner
│   ├── architecture/
│   │   └── overview.md                 # Architecture, state machine, persistence & lifecycle
│   ├── features/
│   │   └── voice-script-manager.md     # On-device voice recording & privacy specification
│   └── engineering/
│       ├── testing-ci-and-backlog.md   # Tests, CI pipeline, limitations & v2 roadmap
│       ├── device-verification-matrix.md # Physical Android/iOS hardware QA sign-off matrix
│       └── release-and-signing.md      # Upload keystore, strict R8 signing & Play release runbook
├── frontend-client/                    # Primary Flutter application (Android, iOS, Web)
│   ├── android/                        # Android project (AGP 9 Built-in Kotlin, proximity/audio/screen channels, R8, mascot icons)
│   ├── ios/                            # iOS runner (proximity/idle timer bridge, mic & photo usage strings)
│   ├── web/                            # Web entrypoint & manifest
│   ├── assets/
│   │   ├── audio/                      # 5 bundled Pixabay ringtones + licensing guide
│   │   └── fonts/                      # Optional typography guide (system font fallback)
│   ├── lib/
│   │   ├── main.dart                   # Entrypoint, persisted setup hydration & Provider root
│   │   ├── l10n/                       # ARB sources (en, tl, ceb — 203 keys) & generated Dart
│   │   ├── models/                     # CallLifecycleState, CallerPersona, CallScreenSkin, RingtoneOption, VoiceScenario
│   │   ├── providers/                  # CallProvider & VoiceScriptManagerController
│   │   ├── screens/                    # Setup, StealthBlackout, Countdown, Incoming, Active, Ended, VoiceManager
│   │   ├── services/                   # AudioService, caller_persona_store.dart, dtmf_synthesizer.dart, DeviceServices, SetupPreferencesStore, VoiceRecorder, VoiceScenarioStore
│   │   ├── theme/                      # Light (Crisp Paper) & dark (Matte Obsidian) GhostPalette themes
│   │   └── widgets/                    # DialPadButton, GhostLogo, SlideButton & call UI components
│   ├── tool/
│   │   └── fast_test.dart              # Balanced 4-shard Flutter test runner
│   ├── test/                           # 550+ unit, widget, audio, proximity, hardening & 2.0× a11y tests
│   └── README.md                       # Flutter client guide
├── backend-tools/                      # Local Python dev CLI (offline TTS, validation & staging)
│   ├── scripts/                        # text_to_speech.py, audio_validation.py, stage_asset.py, clone_peer.py
│   ├── tests/                          # 43 offline CLI & validation unit tests
│   ├── voice_samples/                  # Private authorized input samples (git-ignored)
│   ├── output_assets/                  # Unreviewed local outputs (git-ignored)
│   └── README.md                       # Audio tooling & consent guide
├── backend-server/                     # Optional FastAPI + SQLite companion (not required offline)
├── CHANGELOG.md                        # Versioned release history (Keep a Changelog)
├── CODE_OF_CONDUCT.md                  # Community standards & enforcement contacts
├── CONTRIBUTING.md                     # Branching, Conventional Commits & PR checklist
├── LICENSE                             # MIT License
├── README.md                           # Root project documentation
├── SECURITY.md                         # Private vulnerability reporting & privacy guarantees
└── SUPPORT.md                          # Help channels, Discussions & issue routing
```

---

## Role Workflows & UML Diagrams

### Role Workflows

| Role | Primary Workflow | Key Safeguards |
| :--- | :--- | :--- |
| **End User (Escapee)** | Add or select a contact in **MY CONTACT** (with optional local photo and 11-digit number validation), pick a ringtone (with live preview), optionally record/assign a local voice clip (shown with active clip name & Clear), and set delay & call-behavior options → arm from the pinned dock or enter **Stealth Blackout Mode** → double-tap to start silent countdown → answer incoming call (dual-circle Decline/Answer) on earpiece → toggle Mute/Speaker or dial DTMF tones (with live dialed-digits readout & backspace) → hang up and return with preferences preserved. | Zero network permissions in release `AndroidManifest.xml`, `allowBackup="false"`, app-private voice & photo storage, `FLAG_KEEP_SCREEN_ON`, `#000000` proximity cheek-guard, localized `Semantics`, `2.0×` text scaling, and keyboard exits. |
| **Contributor / Asset Maintainer** | Branch off `develop` (`feature/*` or `fix/*`) → prepare any licensed audio offline in `backend-tools/` (`text_to_speech.py` → `audio_validation.py` → human listen → `stage_asset.py`) → keep `en`/`tl`/`ceb` ARB parity → run local format/analyze/test/hygiene checks → open PR. | `stage_asset.py` refuses unreviewed/raw samples; `.gitignore` & `check_repo_hygiene.py` block `.env`, `key.properties`, keystores, and unapproved media; 203-key ARB parity test. |
| **CI & Release Maintainer** | Automated 4-job GitHub Actions CI gates every PR into `develop` and `main` → Dependabot keeps Actions updated on `develop` → merge `develop → main` via merge commit and push `v*.*.*` tags to trigger signed R8 APK/AAB draft releases. | Least-privilege `contents: read`, branch rulesets, Secret Scanning + Push Protection, Gradle caching, strict `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` on tags, and `SHA256SUMS.txt`. |

---

### 1. UML State Machine Diagram (`CallLifecycleState`)

```mermaid
stateDiagram-v2
    [*] --> configuration

    state configuration {
        [*] --> SetupScreen
        SetupScreen --> StealthBlackout: enterStealthBlackout()
        StealthBlackout --> SetupScreen: long-press / exitStealthBlackout()
    }

    configuration --> countdown: startCountdown(valid delay 10..180s)
    countdown --> configuration: cancelCountdown() / app paused
    countdown --> ringing: timer reaches 0 (auto-exits blackout)

    ringing --> active: answerCall() [stop ringtone & vibration -> play voice]
    ringing --> ended: declineCall() / ringing timeout
    ringing --> configuration: app paused / reset()

    active --> ended: endCall() / onVoiceComplete [if autoEnd enabled]
    active --> configuration: app paused / reset()

    ended --> configuration: returnToSetup() [preserves setup]
```

---

### 2. UML Sequence Diagram (Stealth Trigger → Answer → Clean Hang-Up)

```mermaid
sequenceDiagram
    actor User
    participant Blackout as StealthBlackoutScreen
    participant Provider as CallProvider
    participant Device as DeviceServices
    participant Audio as AudioService

    User->>Blackout: Tap Stealth Blackout
    Provider->>Device: setKeepScreenOn(true)
    User->>Blackout: Double-tap surface
    Blackout->>Provider: startCountdown()
    Note over Provider: Silent foreground Timer.periodic (10s–180s)

    Provider-->>Provider: Countdown reaches 0
    Provider->>Audio: playRingtone(assetPath) [loudspeaker loop]
    Provider->>Device: startRingingVibration()
    Note over Provider: Optional ringing timeout timer starts

    User->>Provider: answerCall() (dual-circle Answer)
    Provider->>Device: stop() [vibration]
    Provider->>Audio: playVoiceFile(path) / playPeerAudio(asset) [stops ringtone first, routes to earpiece]
    Note over Provider: Simulated active duration timer starts

    opt User toggles Speaker or Mute
        User->>Provider: toggleSpeaker() / toggleMute()
        Provider->>Audio: setSpeakerEnabled() / setVoiceMuted()
    end

    User->>Provider: endCall()
    Provider->>Audio: stopAll()
    Provider->>Device: setKeepScreenOn(false)
    Provider-->>User: CallEndedScreen -> returnToSetup() (config preserved)
```

---

### 3. UML Class Diagram (Core Frontend Domain & Services)

```mermaid
classDiagram
    class CallProvider {
        +CallSession session
        +bool isStealthBlackout
        +loadPreferences() Future~void~
        +saveCustomPersona(persona) Future~bool~
        +setCallSkin(skinId) void
        +unlockEasterEgg() bool
        +enterStealthBlackout() void
        +exitStealthBlackout() void
        +startCountdown() bool
        +cancelCountdown() void
        +answerCall() void
        +declineCall() void
        +endCall() void
        +playDtmfDigit(digit) void
        +toggleMute() void
        +toggleSpeaker() void
        +returnToSetup() void
    }

    class CallSession {
        +CallLifecycleState state
        +CallerPersona persona
        +String callSkinId
        +String ringtoneId
        +int countdownSeconds
        +int ringingTimeoutSeconds
        +bool autoEndOnVoiceComplete
        +String languageCode
        +String? selectedVoiceFilePath
        +bool isMuted
        +bool isSpeakerOn
    }

    class CallerPersona {
        +String id
        +String name
        +String number
        +String? audioTrackAsset
        +bool isCustom
        +bool isEasterEgg
    }

    class AudioServiceBase {
        <<interface>>
        +Stream~void~ onVoiceComplete
        +playRingtone(assetPath) Future~void~
        +playPeerAudio(assetPath) Future~void~
        +playVoiceFile(filePath) Future~void~
        +playPreviewAsset(assetPath) Future~void~
        +playDtmfTone(digit) Future~void~
        +setSpeakerEnabled(enabled) Future~void~
        +setVoiceMuted(muted) Future~void~
        +stopAll() Future~void~
    }

    class SetupPreferencesStore {
        +load() Future~SetupPreferences~
        +save(prefs) Future~void~
    }

    class CallerPersonaStore {
        +load() Future~List~
        +upsert(persona) Future~List~
        +delete(id) Future~List~
    }

    class RingVibrationController {
        <<interface>>
        +startRingingVibration() void
        +stop() void
        +dispose() void
    }

    class VoiceScriptManagerController {
        +List~VoiceScenario~ scenarios
        +startRecording() Future~void~
        +stopRecording() Future~void~
        +saveRecording(title) Future~void~
        +deleteScenario(id) Future~void~
    }

    CallProvider *-- CallSession
    CallSession *-- CallerPersona
    CallProvider --> AudioServiceBase
    CallProvider --> SetupPreferencesStore
    CallProvider --> CallerPersonaStore
    CallProvider --> RingVibrationController
    VoiceScriptManagerController --> AudioServiceBase
```

---

## Technology Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile / Web Client** | Flutter `3.47.7`, Dart `3.13.5`, Material 3, `provider`, `audioplayers`, `record`, `image_picker`, `path_provider`, `shared_preferences`, `permission_handler` |
| **Android Build** | AGP `9.1.0`, Gradle `9.3.1`, Built-in Kotlin, Java 17 (Temurin) |
| **Localization** | `flutter_localizations`, `intl`, ARB (`en`, `tl`, `ceb`) via `flutter gen-l10n` |
| **Dev Audio Tooling** | Python `3.10+` standard library (`argparse`, `unittest`, Windows SAPI5 TTS) |
| **Optional Companion** | Python FastAPI + SQLite (`backend-server/`, unused by default offline runtime) |
| **CI & Security** | GitHub Actions (Node 24 actions, Gradle cache), Dependabot, Secret Scanning & Push Protection |

---

## Quickstart

### 1. Flutter Client (`frontend-client/`)

```bash
cd frontend-client
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
dart tool/fast_test.dart --shards=4 --reporter=compact
flutter run
```

> **Android permissions & direct-install note:** The release manifest (`android/app/src/main/AndroidManifest.xml`) declares only `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `VIBRATE` (with `android:allowBackup="false"` and zero `INTERNET` / `ACCESS_NETWORK_STATE`). Dev-only manifests (`src/debug/` and `src/profile/`) add `INTERNET` strictly so `flutter run` hot reload and DevTools work over USB without leaking `INTERNET` into release APKs/AABs. You can also build and install directly:
> ```bash
> flutter build apk --debug --no-pub
> adb install -r build/app/outputs/flutter-apk/app-debug.apk
> ```

For a fast UI preview in Chrome:

```bash
flutter run -d chrome
```

### 2. Local Python Audio Tools (`backend-tools/`) & Repo Hygiene

```powershell
# From backend-tools/
python -m compileall scripts tests
python -m unittest discover -s tests -v

# From repository root
python .github/scripts/check_repo_hygiene.py
```

---

## Documentation Hub

- [**GitHub Wiki**](https://github.com/JeriStack/GhostBuster/wiki) — Full user guide, architecture overview, and FAQ.
- [`docs/README.md`](docs/README.md) — Categorized in-repo documentation index.
- [`docs/architecture/overview.md`](docs/architecture/overview.md) — State machine contract, audio routing, persistence, and platform policies.
- [`docs/features/voice-script-manager.md`](docs/features/voice-script-manager.md) — On-device voice recording workflow, storage, and privacy spec.
- [`docs/engineering/testing-ci-and-backlog.md`](docs/engineering/testing-ci-and-backlog.md) — Automated Flutter & Python test suites, CI pipeline, limitations, and v2 roadmap.
- [`docs/engineering/device-verification-matrix.md`](docs/engineering/device-verification-matrix.md) — Physical Android & iOS hardware QA sign-off matrix.
- [`docs/engineering/release-and-signing.md`](docs/engineering/release-and-signing.md) — Upload keystore setup, strict R8 signing, CI secrets, and Play Console runbook.
- [`frontend-client/README.md`](frontend-client/README.md) — Flutter client guide and localization workflow.
- [`frontend-client/assets/audio/README.md`](frontend-client/assets/audio/README.md) — Bundled Pixabay ringtone licenses and audio rules.
- [`backend-tools/README.md`](backend-tools/README.md) — Offline Python voice-asset CLI and consent guidelines.
- [`CHANGELOG.md`](CHANGELOG.md) — Versioned release history and highlights.
- [`SUPPORT.md`](SUPPORT.md) — Where to ask questions, browse docs, and report issues.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) · [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) · [`SECURITY.md`](SECURITY.md) — Governance, community standards, and vulnerability reporting.

---

## Maintainers & Community

- **Repository:** <https://github.com/donaldycottonacao/GhostBuster>
- **Lead Maintainer:** Jeril Mark Estinsu
- **Core Maintainer:** Kevin Quijano
- **Contact / Security:** [jerilpalin@gmail.com](mailto:jerilpalin@gmail.com)
- **Community & Help:** [GitHub Discussions](https://github.com/JeriStack/GhostBuster/discussions) · [Contributors](https://github.com/JeriStack/GhostBuster/graphs/contributors)

### Contributors

Thanks to everyone who has helped build and improve GhostBuster:

<a href="https://github.com/JeriStack/GhostBuster/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=JeriStack/GhostBuster" alt="GhostBuster Contributors" />
</a>

---

## Legal & Ethical Policy

GhostBuster is strictly a **local simulated call generator** for benign personal boundary management. It does **not**:
- Place real cellular calls or spoof caller ID on carrier networks.
- Impersonate emergency services, public officials, or real organizations.
- Permit unauthorized voice cloning or non-consensual voice redistribution.

---

## License

Licensed under the [MIT License](LICENSE).
