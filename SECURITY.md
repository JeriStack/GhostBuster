# Security Policy

## Project & Security Contacts

- **Repository:** <https://github.com/donaldycottonacao/GhostBuster>
- **Lead Maintainer:** Jeril Mark Estinsu
- **Core Maintainer:** Kevin Quijano
- **Security Contact:** [jerilpalin@gmail.com](mailto:jerilpalin@gmail.com)

---

## Supported Versions

Security updates are applied to the active release line and integration branches:

| Version / Branch | Supported |
| :--- | :--- |
| `v2.3.x` (`main` / `develop`) | Yes |
| `v2.0.x` – `v2.2.x` | Security backports as needed |
| `< 2.0` | No |

---

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues, pull requests, or discussions.**

Instead, report vulnerabilities privately using either of the following channels:

1. **GitHub Private Vulnerability Reporting** *(Preferred)* — Open the **Security** tab on the repository and select **Report a vulnerability**.
2. **Email** — Send details directly to **[jerilpalin@gmail.com](mailto:jerilpalin@gmail.com)** with the subject line `[GhostBuster Security] <brief summary>`.

Please include:
- A clear description of the vulnerability and its potential impact
- Steps to reproduce or a minimal proof of concept
- Affected files, branch/commit hash, and platform (Android, iOS, Web, or Python tooling)
- Any suggested mitigation or patch (optional)

### What to Expect
- **Acknowledgment:** Within **48 hours** of your report.
- **Triage & Assessment:** Within **5 business days**, we will confirm severity and share an estimated remediation timeline.
- **Coordinated Disclosure:** We ask that you give us reasonable time to release a fix before disclosing details publicly. Credit will be given to reporters unless anonymity is requested.

---

## Security & Privacy Guarantees

GhostBuster is built as a **100% offline-first, zero-telemetry** simulated call application:

- **No Network Permissions on Android:** The release manifest (`frontend-client/android/app/src/main/AndroidManifest.xml`) declares only `android.permission.RECORD_AUDIO` (requested on demand for in-app voice recording), `android.permission.MODIFY_AUDIO_SETTINGS` (for smooth earpiece/speaker routing), and `android.permission.VIBRATE` (for realistic ringing vibration), sets `android:allowBackup="false"`, and intentionally omits `INTERNET` and `ACCESS_NETWORK_STATE`. Dev-only manifests (`src/debug/` and `src/profile/`) declare `INTERNET` strictly for Flutter hot reload and DevTools during local development and are excluded from release APKs/AABs.
- **On-Device Voice & Contact Photo Privacy:** Recordings created in the Voice Script Manager (`voice_scenarios/`) and contact photos selected via the OS photo picker (`NSPhotoLibraryUsageDescription` on iOS, system Photo Picker on Android) are stored strictly in app-private local storage, never uploaded to any server, and permanently removed when deleted. File paths and transcripts are never logged.
- **No Secrets in Version Control:** `.env` files, `frontend-client/android/key.properties`, signing keys (`*.keystore`, `*.jks`, `*.pem`, `*.key`), private voice samples (`backend-tools/voice_samples/`), and model weights are excluded by `.gitignore` and enforced by CI (`.github/scripts/check_repo_hygiene.py`) alongside GitHub Secret Scanning and Push Protection.
- **Ethical & Legal Boundaries:** GhostBuster simulates calls locally inside the app and must never be used to spoof real carrier calls, impersonate emergency services/public officials, or process/redistribute recognizable voices without explicit informed consent.
