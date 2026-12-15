# GhostBuster — "Quiet Utility" UI/UX Redesign Design Spec

**Date:** 2026-12-15  
**Scope:** Complete visual, ergonomic, and realism overhaul of the GhostBuster Flutter client (`frontend-client/`) while preserving all hardened v2.3/v2.4 audio, proximity, vibration, persistence, and offline privacy guarantees.

---

## 1. Intent & Why

GhostBuster's engineering foundation (DND-safe ringtones, smooth mid-call speaker/earpiece routing, native proximity cheek-guard, zero-`INTERNET` release manifest, on-device AAC voice recording, and 505 automated tests) is production-hardened, but the current UI still carries early hackathon / generic AI-generated patterns:
- A 10-card scrolling Setup form where every control carries identical visual weight, burying the primary **Arm** trigger below the fold.
- Glowing header artwork (`MaskFilter.blur`), glossy icon drop-shadows, sci-fi `"PHANTOM EXIT · STEALTH ACTIVE"` copy, and a stray `'Bell MT'` serif font override.
- Unused / non-audible text-script controls (**Situation / Event**, **Voice Script** AI/text editor, **Script Language**) and a manual **Call Screen Style** skin picker, even though real spoken audio comes from on-device **Voice Script Manager** recordings rather than AI voice synthesis.
- Call screens that still look noticeably simulated—especially an `"EMERGENCY SCRIPT"` card open by default on `ActiveCallScreen` and a 3-tier vertical stack on `IncomingCallScreen`.

**Goal:** Redesign GhostBuster into a calm, modern, first-party-quality **"Quiet Utility"** tool (Apple Voice Memos / Google Recorder craft for Setup & Voice Manager, paired with dead-ringer modern native Android/iOS calling & active call screens).

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **Zero-Scroll Triggering:** Core escape setup (Caller, Delay, Ringtone + Voice Recording summary) fits above the fold on a standard 360dp phone, with a **pinned bottom action dock** (`Arm Escape Call` + `Stealth Blackout`) always within thumb reach.
2. **Honest, Streamlined Setup:** Remove **Situation / Event**, **Voice Script** (text/AI generator), **Script Language**, and **Call Screen Style** from Setup; promote on-device **Voice Recording** (`VoiceScriptManagerScreen`) directly beside **Ringtone**.
3. **Indistinguishable Call Screens:** Redesign `IncomingCallScreen` and `ActiveCallScreen` to mirror real modern OS phone dialers (clean typography, realistic proportions, dual-circle Decline/Answer on incoming, clean 3-control Mute/Keypad/Speaker row + live dialed-digit readout on keypad + red End Call button, and zero `"EMERGENCY SCRIPT"` giveaway).
4. **Cohesive Visual System:** Matte obsidian dark mode and crisp paper-white light mode with subtle `1px` hairlines, inset grouped rows, native platform sans-serif typography, and tabular numerals on all timers.
5. **Studio-Grade Voice Script Manager:** Remove `'Bell MT'` serif styling; elevate list, recording, and review phases to feel like a clean native voice recorder.
6. **Full Accessibility & Localization Parity:** Preserve `en`/`tl`/`ceb` 100% ARB parity, `>= 48dp` touch targets, WCAG-AA contrast in Light & Dark modes, localized `Semantics`, and zero overflows at `320×568 @ 2.0×` text scaling.

### Non-Goals
- Do **not** add AI TTS / cloud voice synthesis or any network calls.
- Do **not** change `AudioService`, `MainActivity.kt`, `AppDelegate.swift`, `ProximitySensorController`, `VoiceScenarioStore`, or `SetupPreferencesStore` storage schemas.
- Do **not** remove `StealthBlackoutScreen` behavior (pure `#000000` OLED, `immersiveSticky`, double-tap arm, long-press/back exit).
- Do **not** add new pub dependencies or bundled font files (use native platform sans-serif).

### Anti-Goals (Failure Modes to Avoid)
- No neon gradients, glowing blurs, glassmorphic rainbow blobs, glossy icon shadows, or boxed card-inside-card clutter ("AI slop").
- No fake/dead decorative buttons on call screens (e.g., non-functional "Hold", "Add call", or "Contacts" tiles).
- No infinite looping animations on screens that would break `tester.pumpAndSettle()` in widget tests.
- No breaking changes to persisted `SetupPreferences` JSON or `CallerPersonaStore` data from prior versions.

---

## 3. Approaches Considered

| Approach | Summary | Tradeoff | Decision |
| :--- | :--- | :--- | :--- |
| **1. Quiet Utility (Single Streamlined Screen + Pinned Dock)** | Native matte dark / paper light visual system; removes non-voice script sections & skin picker; puts Caller, Delay, Audio (Ringtone + Voice Recording), and Call Behavior into clean inset groups with a pinned Arm/Blackout bottom dock; ultra-realistic native Incoming & Active Call screens. | Keeps single-screen speed and existing navigation simplicity while maximizing craft and realism. | **Selected** (with user's explicit removals of Situation/Event, Voice Script text editor, Script Language, and Call Screen Style). |
| **2. Two-Tab Split (Launchpad + Customize)** | Splits Setup into a 2-tab bottom navigation bar. | Adds bottom-nav chrome and extra tab switching before arming. | Rejected. |
| **3. Covert Camouflage (Monochrome Disguise)** | Strips brand identity so Setup looks like a generic grayscale notes/timer app. | Loses GhostBuster's Hacktoberfest Cebu personality and hurts first-time clarity. | Rejected. |

---

## 4. Visual Design System (`lib/theme/app_theme.dart` & `lib/widgets/ghost_logo.dart`)

### Typography
- Remove all `'Bell MT'` `fontFamily` overrides across `StealthTriggerScreen` and `VoiceScriptManagerScreen`.
- Rely on platform-native sans-serif (`Roboto` on Android, `SF Pro` on iOS):
  - **Call screen caller name:** `32–34sp`, `FontWeight.w500`, `letterSpacing: -0.4`, white.
  - **Call screen timer / countdown digits:** `FontFeature.tabularFigures()`, `FontWeight.w300` (countdown/recorder) or `FontWeight.w400` (active call `16sp`).
  - **Setup section header (placed outside/above grouped surfaces):** `11.5sp`, `FontWeight.w600`, `letterSpacing: 0.7`, uppercase, `palette.muted`.
  - **Grouped row title:** `15sp`, `FontWeight.w500`, `palette.textPrimary`.
  - **Grouped row subtitle / metadata:** `13sp`, `FontWeight.w400`, `palette.muted`.

### Color Tokens (`GhostPalette`)

| Token | Dark (`GhostPalette.dark` — Matte Obsidian) | Light (`GhostPalette.light` — Crisp Paper) | Notes |
| :--- | :--- | :--- | :--- |
| `background` | `#0B0D0F` | `#F3F4F6` | Neutral obsidian / off-white canvas |
| `surface` | `#15181B` | `#FFFFFF` | Inset grouped section background |
| `surfaceRaised` | `#1D2126` | `#EAEDF0` | Sheets, menus, secondary buttons |
| `field` | `#1B1F24` | `#F7F8FA` | Inputs and pressed/raised inner tiles |
| `border` | `#262B31` | `#DFE3E8` | `1px` crisp structural hairlines |
| `accent` | `#34C759` | `#1B7F42` | Restrained native call-green (active pills, CTA, switches) |
| `onAccent` | `#061A0C` | `#FFFFFF` | WCAG-AA+ text/icons on `accent` (`>= 5.1:1` light, `>= 8.4:1` dark) |
| `textPrimary` | `#F4F6F8` | `#111418` | Primary ink |
| `muted` | `#9099A3` | `#555F6B` | Secondary labels (`>= 6.0:1` on `surface`) |
| `subtle` | `#6B747E` | `#687380` | Footnotes |
| `hint` | `#6B747E` | `#76818E` | Input placeholders |
| `selectedFill` | `#1A2E20` | `#E4F4EA` | Active segmented chip tint |
| `avatarFill` | `#20262C` | `#E7ECEF` | Neutral avatar fill |
| `avatarIcon` | `#D4DCE4` | `#1B7F42` | Neutral avatar glyph |
| `warning` | `#E5A038` | `#9A5500` | Warning icon/border accent |
| `warningSurface` | `#261E12` | `#FFF4E5` | Inline notice tint |
| `warningText` | `#F5DCB0` | `#5E3700` | High-contrast warning copy & CTA foreground |
| `danger` | `#EA4335` | `#D93025` | End call / destructive actions |
| `amber` | `#F5B041` | `#A66D00` | Recording/caution indicator |
| `logoGlow` | `Colors.transparent` | `Colors.transparent` | Zero glow blur |

### Brand Mark (`GhostLogo`)
- Remove the `MaskFilter.blur` shadow layer and synthetic white top-gradient from `_GhostPainter`.
- Render a clean flat geometric silhouette using `palette.accent` (or overridden color) with crisp `eyeColor` cutouts.
- Keep the 5-tap within 2.5s gesture on the compact header logo (`26dp` width) to unlock the **Hacktoberfest Cebu 2026 Easter Egg Pack**.

---

## 5. Screen-by-Screen Specification

### 5.1 Setup Screen (`lib/screens/stealth_trigger.dart`)
- **Removed Sections:**
  - `SITUATION / EVENT` card and `_situationController` UI
  - `VOICE SCRIPT` card (`Generate with AI` / `Write my own` + `_scriptController` UI)
  - `SCRIPT LANGUAGE` card (English / Tagalog / Cebuano script selector)
  - `Call screen style` (`GhostBuster` / `Android` / `iOS`) chip selector
- **Layout Structure:**
  - `Scaffold` with `backgroundColor: c.background`.
  - Scrollable `SafeArea` body (`SingleChildScrollView`, horizontal padding `16`, top `12`, bottom `20`, centered `maxWidth: 520`).
  - **Pinned `bottomNavigationBar` Action Dock:** Surface `c.background` with `1px` top border (`c.border`), `SafeArea(top: false)`, padding `16` horizontal / `12` vertical:
    - Left/Primary (`Expanded`): `FilledButton` (`minimumSize: Size.fromHeight(52)`, `borderRadius: 14`, `c.accent` / `c.onAccent`) labeled with localized **Arm Escape Call** (`setupTriggerButton`).
    - Right/Secondary (beside it, `10dp` gap): `OutlinedButton` (`Key('stealth_blackout_button')`, `minimumSize: Size(52, 52)`, `borderRadius: 14`, `c.surface` fill, `1px` `c.border`) with `Icons.visibility_off_outlined` (and accessible localized `Semantics` label + tooltip for **Stealth Blackout Mode**; on wider screens / `<= 1.15×` text scale may show a concise icon + short label or clean icon button so the primary CTA never wraps awkwardly at `360dp`).
- **Scroll Body Sections (Top to Bottom):**
  1. **Compact Header Row:**
     - Left: 5-tap `GhostLogo(width: 26)` + `"GhostBuster"` (`19sp w700`, `letterSpacing: -0.3`, `c.textPrimary`).
     - Right: **App Language** button (`Icons.translate_rounded`, `48×48` touch target, opens clean picker for `Device default`, `English`, `Tagalog`, `Cebuano / Bisaya`) + **Theme Picker** button (`48×48` touch target, 3-state icon `Icons.brightness_auto_outlined` / `Icons.light_mode_outlined` / `Icons.dark_mode_outlined` opening a clean 3-option picker for `Device setting`, `Light`, `Dark` to stay in parity with `ThemeController` — *designer call*).
  2. **CALLER Group (Inset Grouped Card, `borderRadius: 14`, `1px` `c.border`):**
     - Single tappable hero row (`Semantics(button: true, label: setupChooseCaller)`): `46dp` circular caller avatar (color + initials/icon), localized caller name (`16sp w600`), subtitle (`"$relationship · $number"` or relationship if number is empty), compact `Custom` or `Cebu Easter Egg` pill only when applicable, and trailing chevron.
     - Tapping opens the redesigned **Choose Caller** modal bottom sheet (clean inset rows, `+ New custom caller` button with `Key('add_custom_caller_button')`, edit/delete actions for custom callers, auto-close on create/select).
  3. **DELAY Section (Outside Label + Compact Segmented Strip):**
     - Overline header (`DELAY`) + compact horizontal segmented container preserving the existing `_delayPresets = [10, 30, 60, 180]` with existing localized ARB labels (`setupDelay10Seconds`, `setupDelay30Seconds`, `setupDelay1Minute`, `setupDelay3Minutes` — *designer call so saved `180s` presets and `en`/`tl`/`ceb` keys stay seamless*) plus a compact `Custom` chip (opens `10–180s` custom delay dialog). Uses `Wrap` fallback when text scale `> 1.35×` or width `< 350`.
  4. **AUDIO Group (Unified Inset Grouped Container with `1px` Hairline Divider):**
     - **Ringtone Row:** `Icons.notifications_none_rounded` + `"Ringtone"` + current ringtone popup selector + trailing `48×48` **Play/Stop** preview button (`Key('ringtone_preview_button')`).
     - **Hairline Divider** (`indent: 48`).
     - **Voice Recording Row (`_VoiceScriptEntry`):** `Icons.mic_none_rounded` + `"Voice recording"` (localized `voiceScriptsEntryTitle`) + subtitle showing the active recorded clip name (`c.accent` when active, sourced via a backward-compatible optional `selectedVoiceScenarioName` field on `CallSession` / optional `scenarioName` param on `CallProvider.selectRecordedVoice` + rename sync from `VoiceScriptManagerScreen`, falling back to localized `voiceSelectedForCall` when omitted — *designer call*) or `"No recording selected · Tap to record"` (`c.muted`). When a recording is active, show a compact `48×48` **Clear** button (`Key('clear_recorded_voice_button')`); always show trailing chevron to open `VoiceScriptManagerScreen`.
     - **Conditional Easter Egg Row** *(only when `callProvider.easterEggUnlocked == true`)*: Hairline divider + `Key('easter_egg_pack_card')` with `Switch` (`Key('easter_egg_pack_switch')`) for **Cebu Comedy Pack**.
  5. **Inline Audio Readiness Notice (Conditional):**
     - Shown cleanly right below the AUDIO group when `callProvider.ringtoneMissing || callProvider.voiceMissing`:
       - Keeps `Key('audio_warning_record_voice_cta')` (`>= 48dp` height, `c.warningText` foreground on `c.warningSurface`) when `voiceMissing` is true, styled calmly (flat hairline border, concise message explaining that recording a voice clip enables spoken caller audio when you answer—no mention of "only the on-screen script will be shown"!).
       - Note: update the `setupAudioMissingVoice` string across `en`, `tl`, `ceb` ARB files so it accurately says no voice recording is selected yet and you can record one in Voice Scripts (instead of referencing the removed on-screen script!).
  6. **CALL BEHAVIOR Group (Inset Grouped Container):**
     - **Ringing timeout** row/sub-section: `"Ringing timeout"` label + compact pill chips (`Key('ringing_timeout_chip_<preset>')`: `Never`, `20s`, `35s`, `60s`).
     - **Hairline Divider**.
     - **Auto-hang-up when voice ends** toggle row (`Key('auto_end_voice_switch')`).
  7. **Subtle Offline Footer:** Single-line muted note (`12sp`, `c.subtle`, centered): simulated local call disclaimer.

### 5.2 Incoming Call Screen (`lib/screens/incoming_call_ui.dart`)
- **Goal:** Indistinguishable from a real modern smartphone incoming call.
- **Platform-Adaptive Realism (Automatic, No Skin Picker Needed):**
  - Resolves subtle platform styling via `defaultTargetPlatform == TargetPlatform.iOS` (iOS CallKit styling) vs. default Android (modern Google Phone / ColorOS / Material 3 dark call styling). Keep optional `callSkinId` constructor parameter on `IncomingCallScreen` for source/test backward compatibility, mapping to the unified realistic renderer without showing fake/divergent chrome.
- **Layout (Full-Screen Dark Call Surface, `PopScope(canPop: false)`):**
  - **Backdrop:** Subtle matte vertical gradient (`#12161C` → `#0A0D11` → `#060709` on Android; `#1B1E24` → `#101216` → `#08090B` on iOS).
  - **Top Block (Upper Third — Real Dialer Proportions):**
    - Subtle status subtitle (`l10n?.incomingCallTitle ?? 'Incoming call'`, `15sp w400`, `#AEB6C2`).
    - **Caller Name** (`34sp w500`, `letterSpacing: -0.4`, white, `maxLines: 2`, centered).
    - **Caller Number** *(when non-empty)*: `16sp w400`, `#B4BCC7`, tabular numerals.
  - **Center Contact Avatar:**
    - Clean `116dp` circular `CallAvatar` (`showHalo: false`, subtle `1px` `Color(0x1AFFFFFF)` border, monogram initials or clean person silhouette). Scales smoothly on compact/short viewports (`88–116dp`).
  - **Bottom Dual-Action Call Row (Anchored near bottom, `SafeArea`):**
    - Side-by-side authentic circular action buttons with generous horizontal spacing (`maxWidth: 340` centered):
      - **Left — Decline:** `68×68` circle (`#EA4335`), white `Icons.call_end_rounded` (`30dp`), crisp `13sp` localized label (`Decline`) below, `Semantics(button: true, label: semanticsDeclineCall)`.
      - **Right — Answer:** `68×68` circle (`#1E8E3E` WCAG-AA green with white `Icons.call_rounded` `30dp`), crisp `13sp` localized label (`Answer`) below, `Semantics(button: true, label: semanticsAnswerCall)`.
    - Responsive layout: remains side-by-side at `320×568` and up to `2.0×` text scale cleanly (using `Expanded` columns around each button so long Tagalog/Cebuano labels wrap cleanly to 2 lines without overflowing).
    - Keep `SlideButton` widget file intact for unit-test compatibility, but do **not** clutter `IncomingCallScreen` with a redundant 3-tier `Slide + Tap + Decline` stack.

### 5.3 Active Call Screen (`lib/screens/active_call_ui.dart`)
- **Goal:** Indistinguishable from a real ongoing phone call—zero `"EMERGENCY SCRIPT"` box, zero `Script` toggle button.
- **Layout (Full-Screen Dark Call Surface, `PopScope(canPop: false)` + Proximity `#000000` Cheek-Guard Stack):**
  - **Top Block:**
    - **Caller Name** (`30sp w500`, `letterSpacing: -0.3`, white, centered).
    - **Live Call Timer** (`widget.durationText ?? '00:00'`, `16sp w400`, `#B4BCC7`, `FontFeature.tabularFigures()`), directly below the name—replacing the artificial `"Connected"` green text + giant `44sp` stopwatch.
    - When muted (`_muted == true`), optionally show a subtle inline `"Muted"` pill/dot (`12sp`, `#AEB6C2`) beside or beneath the timer.
  - **Middle Area (Dynamic: Avatar OR Active Keypad):**
    - **Default (Keypad closed):** Clean centered `96dp` `CallAvatar` (`showHalo: false`, subtle `1px` rim) with generous breathing room so the screen matches real Android/iOS in-call screens.
    - **Keypad open (`_keypadVisible == true`):** Avatar hides cleanly; shows:
      1. **Dialed Digits Bar** (`Key('active_call_dialed_digits')`): Displays digits dialed during the active call in `26sp w400` white tabular figures with a clean backspace icon button (hidden or subtle empty spacer until first digit is dialed, capped safely with horizontal scroll / ellipsis).
      2. **Authentic 3×4 Translucent DTMF Keypad** (`DialPadButton`, `64–68dp` circles, `#1AFFFFFF` fill, crisp digit + `ABC`/`DEF` subletters, triggers `widget.onDialDigit` + `HapticFeedback.selectionClick()`).
      3. Compact **"Hide"** (`TextButton`) below the keypad.
  - **Bottom Control Cluster (Anchored at bottom):**
    - **3-Button Native Action Row:** `Mute`, `Keypad`, `Speaker` — rendered as `64dp` circular translucent buttons (`#1FFFFFFF` resting fill, solid `#F4F6F8` fill + `#0B0D0F` dark icon when toggled active, `1px` subtle border, crisp `12.5sp` white labels below). Uses `Row` with `Expanded` at `<= 1.35×` text scale and `Wrap` fallback at `> 1.35×` text scale.
    - **End Call Button:** Anchored cleanly below the 3 controls (`24–28dp` gap) — authentic `#EA4335` red pill (`84×64` stadium/pill on Android; `70×70` circle on iOS) with white `Icons.call_end_rounded` (`30dp`), localized `Semantics(label: semanticsEndCall)`.
  - **Backward Compatibility:** Keep optional `script` and `callSkinId` parameters on `ActiveCallScreen` constructor so existing call sites/signatures compile cleanly without forcing breaking constructor changes; simply do not render `EmergencyScriptCard` or a `Script` toggle button.

### 5.4 Countdown Screen (`lib/screens/countdown_screen.dart`)
- Remove `_CountdownHeader` `"PHANTOM EXIT · STEALTH ACTIVE"` sci-fi banner and `_glossyIconShadows`.
- Clean, calm utility timer layout (`c.background`):
  - Subtle top caption (`l10n?.countdownStandingBy ?? 'Standing by...'`, `15sp w500`, `c.muted`).
  - Precision circular ring (`220dp`, `strokeWidth: 3`, track `c.border`, progress `c.accent`) framing `52sp w300` tabular `MM:SS` digits and a calm `12sp` `"Silent countdown"` caption.
  - Compact inset caller pill (`c.surface`, `1px` `c.border`, `borderRadius: 12`): avatar icon + caller name + `"Incoming call"` metadata.
  - Calm single-line reminder (`countdownKeepOpen`, `13.5sp`, `c.muted`).
  - Bottom controls: full-width outlined **Cancel** button (`52dp`, `borderRadius: 14`, `c.border`) + subtle **"Ring now"** (`countdownRingNow`) text button.

### 5.5 Call Ended Screen (`lib/screens/call_ended_screen.dart`)
- Clean dark call-ended surface (`#0A0D11`), matching the call screens:
  - Compact muted phone-ended circle badge (`56dp`, `#1A1F26`, `Icons.call_end_rounded` in `#9099A3`).
  - `"Call ended"` (`28sp w500`, white) + `"$callerName  ·  $durationText"` (`15sp`, `#9099A3`, tabular figures).
  - Full-width **"Return to Setup"** pill (`52dp`, `borderRadius: 14`, `#1F252D` fill, white text) + subtle ready caption.

### 5.6 Voice Script Manager (`lib/screens/voice_script_manager_screen.dart`)
- Remove `Theme(... fontFamily: 'Bell MT')` wrapper completely.
- **AppBar:** Flat `c.background` with `0` elevation, crisp title (`18sp w600`), subtle bottom `1px` hairline.
- **List Phase:**
  - Clean empty state: understated circular mic badge (`64dp`, `c.surfaceRaised`), concise title + helper sentence.
  - Saved clips inside clean inset grouped cards (`c.surface`, `1px` `c.border`, `borderRadius: 14`):
    - Leading `44dp` circular Play/Stop button (`c.selectedFill` + `c.accent` when playing, `c.surfaceRaised` otherwise).
    - Title (`15sp w600`), optional note (`13sp c.muted`), compact tabular duration badge (`00:08`), and green `"Active"` chip when selected for calls.
    - Clean action row/controls: **"Use for call"** pill (or `"Selected"` indicator) + compact overflow menu (`Rename`, `Delete`) so rows stay uncluttered even on `360dp` screens and `2.0×` font scale.
  - Primary **"Create Recording"** extended FAB (`c.accent` / `c.onAccent`, `borderRadius: 16`).
- **Recording Phase (`_RecordingView`):**
  - Voice Memos / Google Recorder studio aesthetic:
    - Live status pill: red dot (`c.danger`, or muted when paused) + `"Recording"` / `"Paused"`.
    - Large `52sp w300` tabular timer (`00:08`).
    - Clean multi-bar symmetric audio level visualizer (`11` rounded bars scaled cleanly from `controller.level` — deterministic, zero infinite animation timers!).
    - Balanced bottom transport bar: **Cancel** (outlined circle/pill), **Pause / Resume** (secondary tonal button), and prominent **Stop** (`c.danger` filled circle/pill).
- **Review Phase (`_ReviewView`):**
  - Clean inset review card showing clip duration + full-width **Preview / Stop** toggle button.
  - Bottom actions: **Retake** (outlined) + prominent **Save** (`c.accent` filled button opening `_ScenarioNameSheet`).

---

## 6. Compatibility, Localization & Test Impact

### State & Persistence Compatibility
- `CallProvider`, `CallSession`, `SetupPreferencesStore`, and `CallerPersonaStore` keep all existing public methods and JSON keys intact (`callSkinId`, `voiceScriptText`, `situationText`, `languageCode`) so:
  - Zero breaking migrations for users upgrading from v2.0–v2.3.
  - All state-machine, timing, audio-ordering, preference-persistence, and custom-caller unit tests remain green.

### Localization (`lib/l10n/app_{en,tl,ceb}.arb`)
- Keep existing ARB keys intact (to avoid breaking any ARB parity/key references), and update the `setupAudioMissingVoice` wording across `en`, `tl`, and `ceb` so it no longer mentions `"Only the on-screen script will be shown"` and instead tells the user they can record a caller voice clip in Voice Scripts.
- Add any tiny new localized labels if needed (e.g. `answerCallLabel` / `"Answer"` if not already present — verify existing keys in `app_en.arb` first and reuse existing keys like `answer` / `decline` / `mute` / `unmute` / `keypad` / `speaker` wherever possible!).

### Tests That Intentionally Change With the New UI
- Widget/integration tests that previously interacted with removed Setup sections (`SITUATION / EVENT`, `VOICE SCRIPT`, `Generate with AI`, `SCRIPT LANGUAGE`, `Call screen style` chips) or `EmergencyScriptCard` / `SlideButton` inside `IncomingCallScreen` / `ActiveCallScreen` (e.g., `widget_test.dart`, `call_flow_widget_test.dart`, `feature_audit_test.dart`, `v2_ux_offline_test.dart`, `v22_customization_test.dart`, `v22_skins_and_a11y_test.dart`, `v24_ui_navigation_hardening_test.dart`) will be cleanly updated to assert the new streamlined Setup, realistic Incoming/Active Call screens, dialed-digits display, and `320×568 @ 2.0×` overflow-free accessibility across `en`/`tl`/`ceb`.
- `SlideButton` unit tests (e.g., `SlideButton` drag-cancel test) remain untouched and passing.

---

## 7. Left to the Builder / Implementation Plan

- Exact widget decomposition (splitting `stealth_trigger.dart` helper widgets cleanly if helpful while preserving public API).
- Exact spacing/padding tweaks to pass `320×568 @ 2.0×` text scaling across `en`, `tl`, and `ceb` with zero `RenderFlex` overflows.
- Updating `docs/architecture/overview.md` and `README.md` screenshots/descriptions in the final verification step to match the streamlined UI.
