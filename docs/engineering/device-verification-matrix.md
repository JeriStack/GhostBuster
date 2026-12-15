# Physical Device Verification Matrix (v2.3)

Release sign-off checklist for GhostBuster **v2.3.0+1** (`com.ghostbuster.app`) on real Android and iOS hardware. Automated unit, widget, and contract tests run in [GitHub Actions CI](../../.github/workflows/flutter-ci.yml); this matrix covers physical sensors, OEM audio routing, accessibility services, and signed release artifacts before public distribution.

---

## 1. Target Hardware Coverage

Record each physical test device before executing the scenarios below.

| Slot | Platform | Device Model | OS / API Level | Display Type | Tester | Date | Build Tag / SHA |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **A1** | Android (Modern OLED) | _e.g., Pixel 8 / Galaxy S24_ | Android 14–15 (API 34–35) | OLED | | | |
| **A2** | Android (Mid-range / LCD) | _e.g., Moto G / Redmi_ | Android 10–13 (API 29–33) | LCD | | | |
| **I1** | iOS (Face ID OLED) | _e.g., iPhone 13 / 15_ | iOS 17–18 | OLED | | | |

---

## 2. Sign-Off Scenarios

Mark each row `PASS`, `FAIL`, or `N/A` (with reason in Notes) for every tested slot.

### 2.1 Audio Routing & Interruption

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **AUD-01** | **Loudspeaker Ringtone → Earpiece Voice:** Start a countdown and let the call ring. Ringtone plays through the loudspeaker; tapping **Answer** immediately stops the ringtone and routes the peer/recorded voice through the **earpiece** (`setSpeakerEnabled(false)`). | | | | |
| **AUD-02** | **Live Speaker Toggle:** During an active call, tap **Speaker** on and off. Audio switches cleanly between earpiece and loudspeaker without restarting or dropping voice playback. | | | | |
| **AUD-03** | **Mute Toggle:** During an active call, tap **Mute** on and off. Voice track volume drops to silent (`setVoiceMuted(true)`) and resumes at full volume on unmute (`setVoiceMuted(false)`), while call duration keeps ticking. | | | | |
| **AUD-04** | **Real Incoming GSM/VoIP Call Interruption (`AUDIOFOCUS_LOSS`):** Trigger a real incoming carrier or VoIP call while GhostBuster is ringing or active. GhostBuster yields audio focus without crashing or leaving stuck audio/ringtone loops after the real call ends. | | | | |
| **AUD-05** | **Haptic Ring Cadence:** While ringing in normal or vibrate mode, verify haptic ring pulses stay synchronized with the ringtone and stop immediately on **Answer**, **Decline**, or timeout. | | | | |

### 2.2 Proximity Sensor Dimming & Cheek-Guard

Verified implementation: [`MainActivity.kt`](../../frontend-client/android/app/src/main/kotlin/com/ghostbuster/app/MainActivity.kt), [`AppDelegate.swift`](../../frontend-client/ios/Runner/AppDelegate.swift), and `ActiveCallScreen`.

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **PRX-01** | **Ear-to-Phone Blackout:** During an active **earpiece** call, cover the proximity sensor / raise the phone to your ear. Screen dims (`screenBrightness = 0.01f` on Android) and displays the opaque `#000000` cheek-guard overlay (`isProximityNear == true`). | | | | |
| **PRX-02** | **Cheek-Tap Rejection:** While the proximity shield is active, tap over the locations of **End Call**, **Mute**, **Speaker**, and **Keypad**. All taps are absorbed; zero call controls fire accidentally. | | | | |
| **PRX-03** | **Speakerphone Bypass:** Toggle **Speaker** ON while near, or bring a finger near the sensor with Speaker ON. Proximity monitoring disables (`setProximityMonitoringEnabled(false)`), the shield stays dismissed, and screen brightness remains normal. | | | | |
| **PRX-04** | **Brightness & Sensor Cleanup on Hang-Up / Background:** End the call or press Home / power button while near. Proximity monitoring unregisters (`onPause` / `applicationWillResignActive`), `BRIGHTNESS_OVERRIDE_NONE` restores system brightness, and the shield clears. | | | | |
| **PRX-05** | **Non-Active States Unaffected:** Verify proximity sensor does **not** dim or black out the screen during Setup, Countdown, Ringing, or Call Ended states. | | | | |

### 2.3 Stealth Blackout Mode

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **STL-01** | **OLED `#000000` & Immersive Sticky:** Enter **Stealth Blackout Mode**. Status and navigation bars hide (`SystemUiMode.immersiveSticky`), and the display renders pure `#000000` (zero backlight glow on OLED; minimal luminance on LCD). | | | | |
| **STL-02** | **Covert Double-Tap Arm + Haptic Confirmation:** Double-tap anywhere on the blackout screen. Subtle haptic pulse confirms the countdown armed without lighting up the screen or exposing UI chrome. | | | | |
| **STL-03** | **Long-Press / Back Cancel:** Long-press the blackout screen (or use system Back gesture/button). Armed countdown cancels cleanly, audio/wake flags clear, and app returns to Setup. | | | | |
| **STL-04** | **`FLAG_KEEP_SCREEN_ON` / `isIdleTimerDisabled`:** Set a 60s–180s delay in Stealth Blackout Mode and leave the phone untouched on a table. Screen does not auto-lock before the incoming call triggers, and normal screen timeout resumes after the call ends. | | | | |

### 2.4 Customization, DTMF & Hacktoberfest Easter Egg

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **CUS-01** | **Custom Caller CRUD Across App Restart:** Create, edit, and delete a custom caller persona (name, subtitle/number, avatar color, initials). Force-close and relaunch GhostBuster; saved custom callers and selected setup preferences persist cleanly. | | | | |
| **CUS-02** | **Platform-Adaptive Call Screens (Android / iOS):** Trigger incoming and active call screens and verify the unified platform-adaptive realistic dark dialer layout (dual-circle Decline/Answer on incoming; clean caller + live tabular timer, 3-control Mute/Keypad/Speaker row, red End Call button, zero `EmergencyScriptCard`, `#000000` proximity cheek-guard). | | | | |
| **CUS-03** | **DTMF Keypad Clarity & Dialed-Digits Readout Over Voice Playback:** During an active call with voice playing, open **Keypad** and press `0–9`, `*`, `#` and backspace. Verify the live dialed-digits readout bar updates cleanly and synthesized ITU-T Q.23 tones play clearly without cutting off or interrupting the active voice track. | | | | |
| **CUS-04** | **5-Tap Hacktoberfest Cebu 2026 Easter Egg Unlock:** Tap the flat `GhostLogo` in the compact Quiet Utility setup header 5 times. Easter Egg Pack unlocks, persists across restart, exposes the 3 fictional trilingual comedy callers, and can be toggled off/on. | | | | |

### 2.5 Voice Script Manager

Detailed feature specification: [Voice Script Manager](../features/voice-script-manager.md).

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **VSM-01** | **Mic Permission Flow (Allow / Deny / Permanently Denied):** Test initial grant, single denial, and "Don't ask again" / iOS Settings denial. Permanently denied state offers an actionable prompt to open app Settings without crashing. | | | | |
| **VSM-02** | **Offline Recording, Studio Visualizer & Rename Sync:** Record, pause/resume, preview (with deterministic 11-bar amplitude visualizer), rename (verifying active clip name sync and Clear on Setup's unified Audio group), assign to a persona, and trigger an escape call using the custom `.m4a` script. Verify playback works in Airplane Mode. | | | | |
| **VSM-03** | **Mid-Call Recording Guard:** Verify recording controls cannot start a microphone capture while an active simulated call is in progress. | | | | |

### 2.6 Accessibility & Localization

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **A11Y-01** | **TalkBack / VoiceOver Traversal:** Navigate Setup, Stealth Blackout Mode, Countdown, Incoming Call, Active Call (including dimmed proximity shield announcement `semanticsProximityScreenDimmed`), and Voice Script Manager with screen reader enabled. All interactive controls announce clear, localized labels. | | | | |
| **A11Y-02** | **`2.0×` Font Scaling:** Set system Display/Font Size to maximum (`2.0×`). Verify zero clipped labels, zero overlapping buttons, and zero RenderFlex overflows across all primary screens. | | | | |
| **A11Y-03** | **Trilingual Switching (`en` / `tl` / `ceb`):** Switch UI language between English, Tagalog, and Cebuano/Bisaya (192 ARB keys at 100% parity) and verify labels, dialogs, and call-screen `Semantics` update accurately. | | | | |

### 2.7 Privacy, Branding & Release Artifact Verification

| ID | Scenario & Expected Behavior | A1 | A2 | I1 | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **REL-01** | **Airplane Mode End-to-End Test:** Enable Airplane Mode (Wi-Fi & Cellular OFF). Run Setup → Ringtone Preview → Stealth Blackout → Countdown → Incoming → Answer → DTMF → Hang Up → Voice Recording. Entire flow succeeds with zero network errors. | | | | |
| **REL-02** | **`aapt2 dump permissions` Zero-`INTERNET` Check:** Inspect the signed release APK/AAB (see commands in [Release & Signing Runbook](release-and-signing.md)). Confirm only `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `VIBRATE` are declared (with `allowBackup="false"`) and `android.permission.INTERNET` / `ACCESS_NETWORK_STATE` are **absent**. | | | | |
| **REL-03** | **Mascot Adaptive Icon & Dark Launch Splash:** Install the signed release APK (`app-release.apk` or ABI split). Verify the GhostBuster mascot launcher icon (`#0B0D12` adaptive background across circle/squircle/rounded-square OEM masks) and cold-start dark launch splash (`launch_mascot.png` on `#0B0D12`) show zero white flash. | | | | |

---

## 3. Release Sign-Off Record

| Role | Name | Decision (`APPROVED` / `HOLD`) | Date | Notes / Blocking Issues |
| :--- | :--- | :--- | :--- | :--- |
| **Android QA Sign-Off** | | | | |
| **iOS QA Sign-Off** | | | | |
| **Release Maintainer** | | | | |

> **Award & Team Attribution:** Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's).
