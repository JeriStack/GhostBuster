# Contributing to GhostBuster

Thanks for helping improve GhostBuster. This guide outlines how the repository
is organized and the checks required before merging changes.

## Project at a glance

GhostBuster is an offline-first Flutter app that simulates an incoming phone
call so a user can step away from an awkward situation. It does **not** place a
real call. The repository has three modules:

| Path | What it is |
| :--- | :--- |
| `frontend-client/` | The Flutter app (primary product). |
| `backend-tools/` | Local Python developer CLI for preparing and validating audio. Not a server. |
| `backend-server/` | Optional FastAPI + SQLite companion service. The app runs fully without it. |

See [`README.md`](README.md) and the [`docs/`](docs/README.md) hub for details.

## Development setup

From `frontend-client/`:

```bash
flutter pub get
flutter run        # on an Android emulator or device
```

## Branching workflow

Keep `main` release-ready and integrate work into `develop` using short-lived branches for each focused change:

- `feature/<short-name>` for new features (e.g. `feature/stealth-blackout`)
- `fix/<short-name>` for bug fixes (e.g. `fix/ringtone-overlap`)
- `docs/<short-name>`, `ci/<short-name>`, `test/<short-name>`, `refactor/<short-name>`

Branch off `develop`, target `develop` with PRs, and merge `develop` → `main` for releases. Keep each branch to one logical change.

## Commit messages (Conventional Commits)

Use `type(scope): summary`. Valid scopes mirror the project structure: `mobile`,
`audio`, `recording`, `assets`, `state`, `l10n`, `docs`, `ci`, `test`,
`security`, `deps`, `repo`.

Examples:

- `feat(mobile): add local voice recording`
- `fix(audio): stop ringtone before voice playback`
- `docs(readme): update directory structure and setup`
- `test(state): cover countdown cancellation`
- `ci(github): verify Flutter tests and build`

## Required checks before a pull request

Run these from `frontend-client/` and confirm they pass:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
dart tool/fast_test.dart --shards=4 --reporter=compact   # or `flutter test <file>` for targeted runs
flutter build apk --debug --no-pub                       # when touching native/Android or dependencies
```

When touching `backend-tools/`, also run from `backend-tools/`:

```bash
python -m compileall scripts tests
python -m unittest discover -s tests -v
```

And from the repository root:

```bash
python .github/scripts/check_repo_hygiene.py
```

Do not weaken checks to make them pass (no `--no-fatal-infos`, no disabling lint
rules, no deleting failing tests). If you change behavior, add or update tests.

## Pull requests

1. Push your branch and open a pull request with a clear summary and test results.
2. Wait for CI (format, analyze, test, Android build, Python checks) to pass.
3. Review `git diff` for accidental changes to shared UI, localization ARBs (`en`/`tl`/`ceb` must stay at 100% key parity),
   assets, or platform config (keep `INTERNET` out of `android/app/src/main/AndroidManifest.xml`).
4. Resolve merge conflicts deliberately, file by file—never blanket-accept one side.
5. Never commit `.env` files, `android/key.properties`, `*.keystore`/`*.jks` signing keys, secrets, raw voice samples, model weights, or build logs.

## Documentation-as-code

Update relevant documentation in the same change set:

| Change | Documentation to update |
| :--- | :--- |
| Project features, setup, or layout | [`README.md`](README.md), [`frontend-client/README.md`](frontend-client/README.md) |
| State transitions, audio, or lifecycle | [`docs/architecture/overview.md`](docs/architecture/overview.md) |
| In-app voice recording or local scenarios | [`docs/features/voice-script-manager.md`](docs/features/voice-script-manager.md) |
| Tests, CI, limitations, or roadmap | [`docs/engineering/testing-ci-and-backlog.md`](docs/engineering/testing-ci-and-backlog.md) |
| Physical hardware QA or Android signing/release | [`docs/engineering/device-verification-matrix.md`](docs/engineering/device-verification-matrix.md), [`docs/engineering/release-and-signing.md`](docs/engineering/release-and-signing.md) |
| Bundled audio or font assets | [`frontend-client/assets/audio/README.md`](frontend-client/assets/audio/README.md), [`frontend-client/assets/fonts/README.md`](frontend-client/assets/fonts/README.md) |
| Python voice-asset CLI | [`backend-tools/README.md`](backend-tools/README.md) |
| Optional FastAPI companion service | [`backend-server/README.md`](backend-server/README.md) |
| Community standards or security policy | [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md), [`SECURITY.md`](SECURITY.md) |

## Maintainers, Code of Conduct & Security

- **Repository:** <https://github.com/donaldycottonacao/GhostBuster>
- **Lead Maintainer:** Jeril Mark Estinsu
- **Core Maintainer:** Kevin Quijano
- **Contact:** [jerilpalin@gmail.com](mailto:jerilpalin@gmail.com)

By contributing to GhostBuster, you agree to abide by the [`Code of Conduct`](CODE_OF_CONDUCT.md). Please report security vulnerabilities privately following [`SECURITY.md`](SECURITY.md)—never open a public issue for a vulnerability.
