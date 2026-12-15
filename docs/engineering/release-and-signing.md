# Android Release & Signing Runbook

Maintainer procedures for signing, verifying, and releasing **GhostBuster** (`com.ghostbuster.app`, `2.3.0+1`) locally and through GitHub Actions.

> [!CAUTION]
> Never commit `.jks` / `.keystore` files or `frontend-client/android/key.properties` to Git. Both root `.gitignore` and [`.github/scripts/check_repo_hygiene.py`](../../.github/scripts/check_repo_hygiene.py) explicitly block them from tracked commits.

---

## 1. Prerequisites

- **Java 17** (`keytool` available on `PATH`)
- **Flutter `3.47.7`** (pinned in [`.github/workflows/android-release.yml`](../../.github/workflows/android-release.yml))
- **Android SDK Build-Tools** (`aapt2` / `apksigner` for local artifact verification)
- **GitHub CLI (`gh`)** or repository **Settings → Secrets and variables → Actions** access

---

## 2. Generate an Upload Keystore (One-Time Setup)

Store the generated upload keystore securely **outside** the repository (e.g., encrypted password manager + offline backup drive). Losing the upload keystore prevents future updates to the same Google Play / sideload package signature unless Play App Signing key reset is configured.

```bash
mkdir -p ~/.keystores/ghostbuster

keytool -genkeypair -v \
  -keystore ~/.keystores/ghostbuster/ghostbuster-upload.jks \
  -storetype PKCS12 \
  -keyalg RSA \
  -keysize 4096 \
  -validity 10000 \
  -alias ghostbuster-upload
```

Record the **keystore password**, **key alias** (`ghostbuster-upload`), and **key password** in your team's password vault.

---

## 3. Local Signed Build Configuration

[`frontend-client/android/app/build.gradle`](../../frontend-client/android/app/build.gradle) resolves signing credentials in the following precedence order:

1. `frontend-client/android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`)
2. Environment variables (`GHOSTBUSTER_KEYSTORE_PATH`, `GHOSTBUSTER_KEYSTORE_PASSWORD`, `GHOSTBUSTER_KEY_ALIAS`, `GHOSTBUSTER_KEY_PASSWORD`)

If neither is present, release builds fall back to debug signing **unless** `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` is set, which aborts the Gradle build immediately with a `GradleException`.

### Option A: Local `frontend-client/android/key.properties` Template

Create `frontend-client/android/key.properties` (gitignored and hygiene-blocked):

```properties
storePassword=REPLACE_WITH_KEYSTORE_PASSWORD
keyPassword=REPLACE_WITH_KEY_PASSWORD
keyAlias=ghostbuster-upload
storeFile=/absolute/path/to/ghostbuster-upload.jks
```

### Option B: Environment Variables + Strict Local Signing Guard

Use `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` to guarantee a release build never silently falls back to debug keys:

**Bash (macOS / Linux):**

```bash
cd frontend-client
export GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true
export GHOSTBUSTER_KEYSTORE_PATH="$HOME/.keystores/ghostbuster/ghostbuster-upload.jks"
export GHOSTBUSTER_KEYSTORE_PASSWORD="REPLACE_WITH_KEYSTORE_PASSWORD"
export GHOSTBUSTER_KEY_ALIAS="ghostbuster-upload"
export GHOSTBUSTER_KEY_PASSWORD="REPLACE_WITH_KEY_PASSWORD"

flutter build apk --release
flutter build appbundle --release
```

**PowerShell (Windows):**

```powershell
Set-Location frontend-client
$env:GHOSTBUSTER_REQUIRE_RELEASE_SIGNING = "true"
$env:GHOSTBUSTER_KEYSTORE_PATH = "$HOME\.keystores\ghostbuster\ghostbuster-upload.jks"
$env:GHOSTBUSTER_KEYSTORE_PASSWORD = "REPLACE_WITH_KEYSTORE_PASSWORD"
$env:GHOSTBUSTER_KEY_ALIAS = "ghostbuster-upload"
$env:GHOSTBUSTER_KEY_PASSWORD = "REPLACE_WITH_KEY_PASSWORD"

flutter build apk --release
flutter build appbundle --release
```

R8 code shrinking (`minifyEnabled true`), resource shrinking (`shrinkResources true`), and [`proguard-rules.pro`](../../frontend-client/android/app/proguard-rules.pro) are enabled automatically on all `release` builds.

---

## 4. GitHub Actions Repository Secrets

[`.github/workflows/android-release.yml`](../../.github/workflows/android-release.yml) requires four repository secrets under **Settings → Secrets and variables → Actions**:

| Secret Name | Value | Notes |
| :--- | :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Single-line Base64 encoding of `.jks` | Decoded to `${RUNNER_TEMP}/ghostbuster-release.jks` and deleted in an `if: always()` cleanup step |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password | Passed as `GHOSTBUSTER_KEYSTORE_PASSWORD` |
| `ANDROID_KEY_ALIAS` | Key alias (e.g., `ghostbuster-upload`) | Passed as `GHOSTBUSTER_KEY_ALIAS` |
| `ANDROID_KEY_PASSWORD` | Key password | Passed as `GHOSTBUSTER_KEY_PASSWORD` |

### Safely Encode the Keystore to Base64

Avoid line-wrapping artifacts so the workflow's `tr -d '\r\n' | base64 --decode` step reconstructs an exact byte-for-byte keystore:

**macOS / Linux:**

```bash
base64 -w 0 ~/.keystores/ghostbuster/ghostbuster-upload.jks > ghostbuster-keystore.b64
# On macOS (BSD base64 has no -w flag):
base64 -i ~/.keystores/ghostbuster/ghostbuster-upload.jks | tr -d '\n' > ghostbuster-keystore.b64
```

**Windows (PowerShell):**

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\.keystores\ghostbuster\ghostbuster-upload.jks")) |
  Set-Content -NoNewline ghostbuster-keystore.b64
```

Copy the contents of `ghostbuster-keystore.b64` into `ANDROID_KEYSTORE_BASE64`, then delete `ghostbuster-keystore.b64` immediately.

---

## 5. Tag-Driven Release & Verification Workflow

### Step 1: Pre-Release Local Gate

Ensure all tests, formatting, analyzer checks, and `check_repo_hygiene.py` pass on `main` (see [Testing, CI & Backlog](testing-ci-and-backlog.md)). Verify `version:` in `frontend-client/pubspec.yaml` matches the target release tag (e.g., `2.3.0+1` for `v2.3.0`).

### Step 2: Trigger the Release Pipeline

Push an annotated semantic version tag matching `v*.*.*`:

```bash
git tag -a v2.3.0 -m "Release GhostBuster v2.3.0"
git push origin v2.3.0
```

> [!TIP]
> You can also run a dry-run build from the **Actions** tab using `workflow_dispatch` on **GhostBuster Android Release** (`publish_draft_release: false` for workflow artifacts only, or `true` to create a manual draft release). Tag pushes (`refs/tags/v*`) automatically enforce `GHOSTBUSTER_REQUIRE_RELEASE_SIGNING=true` and fail fast if secrets are missing.

The workflow executes:
1. **`verify` job:** Flutter `pub get`, `dart format --output=none --set-exit-if-changed lib test tool`, `flutter analyze --no-pub`, `dart tool/fast_test.dart --shards=4 --reporter=compact` (or `flutter test --reporter expanded` on release workflow), Python `compileall` + `unittest`, and `python .github/scripts/check_repo_hygiene.py`.
2. **`build-release` job:** Builds universal `app-release.apk`, ABI-split APKs (`--split-per-abi`), and Play Store `app-release.aab`, generates `SHA256SUMS.txt`, cleans up the temporary keystore (`if: always()`), and uploads `ghostbuster-android-release`.
3. **`release-android` job:** Creates a **draft** GitHub Release with all `.apk`, `.aab`, and `SHA256SUMS.txt` files attached.

### Step 3: Verify Checksums, Signature & Zero-`INTERNET` Permissions

Download the draft release assets locally and verify checksums before testing or publishing:

```bash
sha256sum -c SHA256SUMS.txt
```

Inspect the signed APK signature and confirm `android.permission.INTERNET` is absent:

```bash
apksigner verify --print-certs app-release.apk
aapt2 dump permissions app-release.apk
```

Expected `aapt2 dump permissions` output contains only `android.permission.RECORD_AUDIO`, `android.permission.MODIFY_AUDIO_SETTINGS`, and `android.permission.VIBRATE`, with **zero** `INTERNET` or `ACCESS_NETWORK_STATE` entries (`android:allowBackup="false"`). (Dev-only `src/debug/` and `src/profile/` manifests add `INTERNET` solely for local Flutter hot reload/DevTools and are never merged into release artifacts.)

### Step 4: Physical Device Smoke Test & Publish

1. Install `app-release.apk` (or the device-matching ABI APK) on physical Android hardware via `adb install app-release.apk`.
2. Complete the sign-off checks in [Physical Device Verification Matrix](device-verification-matrix.md).
3. Review the auto-generated release notes on the **draft** GitHub Release, attach QA notes if applicable, and click **Publish release**.
4. Upload `app-release.aab` to **Google Play Console**:
   - Start with **Internal testing** track and install via Play Store internal link to verify Play App Signing + R8 behavior.
   - Promote the verified build from **Internal testing** → **Closed / Open testing** (optional) → **Production** once all matrix checks pass.
