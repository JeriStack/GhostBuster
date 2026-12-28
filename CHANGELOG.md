# Changelog

All notable changes to **GhostBuster** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Added
- Structured GitHub YAML Issue Forms (`bug_report.yml`, `feature_request.yml`, `localization.yml`, `config.yml`), `.github/CODEOWNERS`, `.github/release.yml`, `SUPPORT.md`, and `CHANGELOG.md`.
- Expanded `.github/dependabot.yml` to cover `pub` (`frontend-client/`) and `gradle` (`frontend-client/android/`) alongside `github-actions`, all targeting `develop`.
- GitHub Pages Web Demo deployment workflow (`.github/workflows/web-demo.yml`) and repository social preview banner (`docs/assets/social-preview.png`).

### Changed
- Upgraded GitHub Actions workflows to Node 24-ready versions (`actions/checkout@v7`, `subosito/flutter-action@v2.24.0`, `actions/setup-python@v7`, `actions/setup-java@v6`, `gradle/actions/setup-gradle@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`).

---

## [2.3.0] — Hardware, Quiet Utility Redesign & Release Readiness

### Added
- **Quiet Utility UI/UX Redesign:** Matte Obsidian dark and Crisp Paper light `GhostPalette` themes, flat `GhostLogo`, streamlined setup flow with pinned **Arm + Stealth Blackout** bottom dock, realistic unified platform-adaptive Incoming and Active Call screens (dual-circle Decline/Answer, 3-control Mute/Keypad/Speaker row, live dialed-digits readout with backspace), calm Countdown, dark Call Ended screen, and studio Voice Script Manager with 11-bar amplitude visualizer.
- **MY CONTACT & Local Photos:** Replaced static built-in defaults with user-managed local contacts (`CallerPersonaStore`, up to 20 entries), persistent local contact photos via `image_picker`, 11-digit phone number validation, and auto-assigned WCAG-AA avatar colors.
- **Native Hardware Bridges:**
  - Android & iOS proximity sensor `#000000` cheek-guard (`ghostbuster/proximity` + `ghostbuster/screen`).
  - Android native `AudioManager` earpiece/speaker mid-call switching (`ghostbuster/audio`) and `Vibrator` ring cadence (`USAGE_MEDIA`), cleanly cancelled on `onPause`, `onStop`, and `onDestroy`.
- **Android Release Pipeline & Branding:** Adaptive mascot launcher icons (`mipmap-*`), dark launch splash screen (eliminating white flash), R8 minification & resource shrinking (`proguard-rules.pro`), strict tag-gated signed APK/AAB + `SHA256SUMS.txt` GitHub Actions release workflow (`.github/workflows/android-release.yml`), and `docs/engineering/device-verification-matrix.md` + `docs/engineering/release-and-signing.md`.
- **Faster Parallel CI:** Balanced 4-shard Flutter test runner (`frontend-client/tool/fast_test.dart`), parallel Android debug build with Gradle caching, and 550+ automated Flutter tests plus 43 Python tests.

### Fixed
- DND-safe loudspeaker ringtone playback (`AndroidUsageType.media`) so armed calls ring reliably even when Do Not Disturb suppresses standard ringtone streams.
- iOS DTMF `mimeType: 'audio/wav'` playback and `AVAudioSession` reset on `stopAll()`.
- Web console 404 elimination for optional voice assets via `AssetManifest.loadFromAssetBundle(rootBundle)` and added `<meta name="mobile-web-app-capable" content="yes">`.
- Voice Script Manager race guards when saving, renaming, or deleting actively previewed/selected recordings.

### Security & Privacy
- Verified release `AndroidManifest.xml` declares only `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `VIBRATE` with `android:allowBackup="false"` and zero `INTERNET` / `ACCESS_NETWORK_STATE` permissions (dev-only `INTERNET` isolated to `src/debug/` and `src/profile/`).

---

## [2.2.0] — Customization & Fun

### Added
- Custom Caller Persona CRUD (`CallerPersonaStore`) with permission-free initials/color avatars and persistence across restarts.
- Pure-Dart ITU-T Q.23 PCM WAV DTMF tone synthesizer (`DtmfSynthesizer`) playing on an isolated `_dtmfPlayer` during active calls.
- **Hacktoberfest Cebu 2026 Easter Egg Pack:** Tap the GhostBuster logo 5× to unlock 3 fictional trilingual comedy callers with persisted unlock state.
- Full repository governance suite (`CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, modern `README.md` with Mermaid architecture & UML diagrams).

---

## [2.1.0] — Stealth & Audio Realism

### Added
- **Stealth Blackout Mode:** Pitch-black `#000000` OLED immersive screen (`SystemUiMode.immersiveSticky`) with covert double-tap to arm, long-press / back to cancel, haptics, and TalkBack/VoiceOver + keyboard accessibility.
- **5 Bundled Pixabay Ringtones** with live setup preview and proper licensing attribution (`frontend-client/assets/audio/README.md`).
- **Earpiece-by-default** call voice routing, configurable ringing timeout (`Never`/`20s`/`35s`/`60s`), and optional auto-hang-up when the voice clip completes.
- **Setup Persistence (`SetupPreferencesStore`)** preserving ringtone, delay (`10–180s`), call behavior, theme, and locale locally via `SharedPreferences`.

---

## [2.0.0] — Clean Baseline & Offline Hardening

### Added
- **On-Device Voice Script Manager:** Record, pause/resume, preview, rename, delete, and assign local AAC (`.m4a`) voice clips stored exclusively in app-private storage.
- **Trilingual Localization:** Native English (`en`), Tagalog (`tl`), and Cebuano / Bisaya (`ceb`) UI via Flutter ARB files with automated 100% key parity tests.
- **Accessibility & Testing Foundation:** `>= 48dp` touch targets, `2.0×` text-scale safety, localized `Semantics`, offline Python audio tooling (`backend-tools/`), and automated CI repo hygiene checks (`.github/scripts/check_repo_hygiene.py`).

---

## [1.0.0] — Hacktoberfest Cebu 2026 Release

> 🏆 **Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)**  
> *Cebu Tech Community · October 26, 2026*

### Added
- Initial offline-first Flutter simulated escape-call prototype with configurable countdown timer, simulated incoming and active call screens, and basic local audio playback.
