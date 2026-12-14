# GhostBuster Documentation Hub

Central index for all project documentation, organized by category.

---

## Categories

### 1. Architecture (`docs/architecture/`)
- [**System Architecture & State Machine**](architecture/overview.md) — Repository layout, layered Flutter design, `CallLifecycleState` transition table, invariants, `SetupPreferencesStore`, audio preview & sequencing pipeline, zero-telemetry offline policy, and foreground/keep-screen-on policies.

### 2. Features (`docs/features/`)
- [**Voice Script Manager**](features/voice-script-manager.md) — In-app voice recording workflow, local app-private storage, permissions, privacy guarantees, and test coverage.

### 3. Engineering & Operations (`docs/engineering/`)
- [**Testing, CI & Backlog**](engineering/testing-ci-and-backlog.md) — Automated Flutter & Python test suites, GitHub Actions CI & release workflows, known platform limitations, v2.0–v2.3 completed milestones, and v2.4 roadmap.
- [**Physical Device Verification Matrix**](engineering/device-verification-matrix.md) — Structured hardware QA sign-off matrix covering Android (API 29–35, OLED & LCD) and iOS audio routing, proximity sensor dimming, Stealth Blackout Mode, DTMF, Voice Script Manager, TalkBack/VoiceOver, and privacy/artifact checks.
- [**Android Release & Signing Runbook**](engineering/release-and-signing.md) — Keystore generation, `key.properties` / `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` local signing, GitHub Actions secrets, `SHA256SUMS.txt` verification, draft GitHub Releases, and Google Play Console `.aab` promotion.

### 4. Brand Assets (`docs/assets/`)
- **`docs/assets/ghostbuster-mascot.jpg`** — Official GhostBuster mascot artwork showcased in the root [`README.md`](../README.md).

---

## Module & Repository Guides

| Category | Document | Scope |
| :--- | :--- | :--- |
| **Project Overview** | [`README.md`](../README.md) | Overview, quickstart, stack, and Hacktoberfest Cebu 2026 award |
| **Contribution Workflow** | [`CONTRIBUTING.md`](../CONTRIBUTING.md) | Branching, Conventional Commits, PR checks, and docs-as-code |
| **Flutter Client** | [`frontend-client/README.md`](../frontend-client/README.md) | Flutter source structure, localization (`en`/`tl`/`ceb`), and run commands |
| **Audio & Font Assets** | [`frontend-client/assets/audio/README.md`](../frontend-client/assets/audio/README.md) · [`fonts/README.md`](../frontend-client/assets/fonts/README.md) | Bundled Pixabay ringtone licenses, optional persona tracks, and font fallbacks |
| **Local Audio Tooling** | [`backend-tools/README.md`](../backend-tools/README.md) | Offline Python TTS CLI, audio validation, asset staging, and consent rules |
| **Optional Companion API** | [`backend-server/README.md`](../backend-server/README.md) | Optional FastAPI + SQLite service (not required for offline operation) |
