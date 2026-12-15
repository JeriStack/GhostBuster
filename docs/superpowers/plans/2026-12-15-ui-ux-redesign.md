# GhostBuster "Quiet Utility" UI/UX Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign GhostBuster's entire Flutter UI into a modern, zero-AI-slop "Quiet Utility" experience—streamlining Setup to focus on real on-device voice recordings with a pinned trigger dock, making Incoming & Active Call screens genuinely realistic, and upgrading Countdown, Call Ended, and Voice Script Manager.

**Architecture:** Replace the boxed card-stack theme with matte obsidian dark / crisp paper-white light tokens and platform-native sans-serif typography (`GhostPalette`, flat `GhostLogo`). Remove unused text/AI script sections (`Situation / Event`, `Voice Script`, `Script Language`) and the manual `Call Screen Style` picker from Setup, remove `EmergencyScriptCard` from `ActiveCallScreen`, elevate the on-device `VoiceScriptManagerScreen` right beside Ringtone, and render platform-adaptive realistic Android/iOS calling and active-call screens while preserving all existing state-machine, audio, proximity, vibration, and storage contracts.

**Tech Stack:** Flutter `3.47.7`, Dart `3.13.5`, Material 3, `provider`, `flutter_localizations` (`app_{en,tl,ceb}.arb` via `flutter gen-l10n`), `flutter_test` + `dart tool/fast_test.dart --shards=4`.

**Spec:** `docs/superpowers/specs/2026-12-15-ui-ux-redesign-design.md`

---

## Global Constraints

- **Offline-first & zero-telemetry:** Zero network calls, zero new `pubspec.yaml` dependencies, zero bundled font files, zero `INTERNET` or `ACCESS_NETWORK_STATE` permissions in `frontend-client/android/app/src/main/AndroidManifest.xml`.
- **Zero AI slop:** No `MaskFilter.blur` logo glows, no glossy white icon drop-shadows, no neon gradients, no `'Bell MT'` serif font overrides, no fake/dead decorative buttons on call screens, and no infinite animations that block `tester.pumpAndSettle()`.
- **Accessibility & responsiveness:** Every interactive control meets `>= 48dp` touch target, WCAG-AA contrast in both Light and Dark themes, localized `Semantics`, and zero `RenderFlex` overflows at `320×568` at `2.0×` text scale across `en`, `tl`, and `ceb`.
- **Backward compatibility:** Preserve existing `CallSession`, `CallProvider`, `SetupPreferencesStore`, and `CallerPersonaStore` JSON keys and public methods (`callSkinId`, `voiceScriptText`, `situationText`, `languageCode`) so stored v1/v2 user preferences migrate cleanly and all non-UI tests remain green.
- **Exact attribution & CI guards:** Preserve exact Hacktoberfest Cebu 2026 award wording (`Hacktoberfest Cebu 2026 — Third Place Most Funny / Easter Egg · VC Devs (Team VCDev's)`) and all 4 GitHub Actions CI ruleset job names.

## Review Focus

1. **Long custom caller names and Tagalog/Cebuano button labels on `320×568 @ 2.0×`:** Incoming dual-circle Decline/Answer buttons, Active 3-button controls, and Setup's pinned Action Dock must wrap or scale cleanly without clipping or `RenderFlex` overflow. *(Pinned in Tasks 2 & 3 tests.)*
2. **Renaming or deleting the active voice recording:** Renaming the currently selected clip inside `VoiceScriptManagerScreen` must immediately update the clip name shown on Setup, and deleting it must clear the selection and revert Setup cleanly. *(Pinned in Task 4 test.)*
3. **Long dialed DTMF digit strings during an active call:** Dialing 20+ digits on `ActiveCallScreen`'s keypad readout bar must never overflow horizontally, and tapping backspace must remove only the last digit without affecting active call voice playback. *(Pinned in Task 3 test.)*
4. **System/Light/Dark theme switching from Setup header:** Switching between `ThemeMode.system`, `ThemeMode.light`, and `ThemeMode.dark` must preserve high contrast on both Setup's pinned dock and dark call screens (which always stay dark). *(Pinned in Task 2 test.)*
5. **Proximity cheek-guard overlay with Keypad open:** Triggering `isProximityNear: true` while `ActiveCallScreen`'s DTMF keypad is open must still cover the entire screen in opaque `#000000` and block every keypad tap and semantics node. *(Pinned in Task 3 test.)*

---

## File Structure

- **Modify:**
  - `frontend-client/lib/theme/app_theme.dart` — Matte obsidian dark & crisp paper light `GhostPalette` tokens, `logoGlow: Colors.transparent`, clean Material 3 `GhostTheme` defaults.
  - `frontend-client/lib/widgets/ghost_logo.dart` — Flat geometric ghost silhouette (no blur glow, no synthetic white gradient).
  - `frontend-client/lib/models/call_state.dart` — Optional `selectedVoiceScenarioName` field on `CallSession` (`copyWith`, cleared by `clearSelectedVoice: true`).
  - `frontend-client/lib/providers/call_provider.dart` — Optional `scenarioName` on `selectRecordedVoice`, `selectedVoiceScenarioName` getter, and `updateRecordedVoiceName(String scenarioId, String name)`.
  - `frontend-client/lib/l10n/app_{en,tl,ceb}.arb` (+ generated `app_localizations*.dart`) — Add `answer` and `activeCallMutedStatus` (192 keys at 100% parity); update `setupAudioMissingVoice` wording to remove on-screen script reference.
  - `frontend-client/lib/screens/stealth_trigger.dart` — Streamlined Setup with compact header (5-tap logo, Language & 3-option Theme pickers), inset Caller hero row, Delay strip (`[10, 30, 60, 180]` + Custom), unified Audio group (Ringtone + Voice Recording clip name & Clear + unlocked Easter Egg toggle), Call Behavior group, calm inline audio notice, and pinned bottom Arm + Stealth Blackout dock; remove Situation/Event, Voice Script, Script Language, Call Screen Style, and `'Bell MT'`.
  - `frontend-client/lib/widgets/call_screen_components.dart` — Refined realistic `CallSkinStyle` palettes (Android / iOS matte dark gradients, subtle borders, crisp `CallControlButton` translucent circle styling, flat non-glowing `CallAvatar`).
  - `frontend-client/lib/screens/incoming_call_ui.dart` — Unified platform-adaptive realistic incoming call screen with clean top identity block, centered avatar, and side-by-side circular Decline + Answer buttons.
  - `frontend-client/lib/screens/active_call_ui.dart` — Unified platform-adaptive realistic active call screen with caller name + subtle live tabular timer, centered avatar (replaced by DTMF keypad + dialed-digits bar + backspace when open), 3-control Mute/Keypad/Speaker row, red End Call button, zero `EmergencyScriptCard`, and intact proximity shield.
  - `frontend-client/lib/screens/countdown_screen.dart` — Calm precision countdown ring + inset caller pill (no `"PHANTOM EXIT · STEALTH ACTIVE"` banner or glossy icon shadows).
  - `frontend-client/lib/screens/call_ended_screen.dart` — Clean dark post-call summary matching the call screens.
  - `frontend-client/lib/screens/voice_script_manager_screen.dart` — Studio-grade Voice Memos/Google Recorder UI (no `'Bell MT'`), inset clip cards, multi-bar amplitude visualizer, and rename sync to `CallProvider`.
  - Existing UI tests updated cleanly for removed sections/cards (`test/widget_test.dart`, `test/call_flow_widget_test.dart`, `test/feature_audit_test.dart`, `test/localization_and_assets_test.dart`, `test/ui_integration_test.dart`, `test/v2_ux_offline_test.dart`, `test/v22_customization_test.dart`, `test/v22_skins_and_a11y_test.dart`, `test/v24_ui_navigation_hardening_test.dart`).
  - Docs synced (`README.md`, `frontend-client/README.md`, `docs/architecture/overview.md`, `docs/engineering/testing-ci-and-backlog.md`, `docs/engineering/device-verification-matrix.md`).
- **Create:**
  - `frontend-client/test/v25_ui_redesign_test.dart` — Dedicated regression & visual-contract test suite covering the Quiet Utility theme, streamlined Setup, pinned dock, realistic Incoming/Active Call UI, DTMF digits readout, calm Countdown, and Voice Script Manager rename sync.

---

### Task 1: Quiet Utility Theme, Flat Brand Mark, Localization & Selected Voice Name Sync

**Files:**
- Modify: `frontend-client/lib/theme/app_theme.dart`
- Modify: `frontend-client/lib/widgets/ghost_logo.dart`
- Modify: `frontend-client/lib/models/call_state.dart`
- Modify: `frontend-client/lib/providers/call_provider.dart`
- Modify: `frontend-client/lib/l10n/app_en.arb`, `frontend-client/lib/l10n/app_tl.arb`, `frontend-client/lib/l10n/app_ceb.arb`
- Create: `frontend-client/test/v25_ui_redesign_test.dart`

**Interfaces:**
- Produces:
  - `GhostPalette.dark` (`background: Color(0xFF0B0D0F)`, `surface: Color(0xFF15181B)`, `accent: Color(0xFF34C759)`, `onAccent: Color(0xFF061A0C)`, `danger: Color(0xFFEA4335)`, `logoGlow: Colors.transparent`) and `GhostPalette.light` (`background: Color(0xFFF3F4F6)`, `surface: Color(0xFFFFFFFF)`, `accent: Color(0xFF1B7F42)`, `onAccent: Colors.white`, `danger: Color(0xFFD93025)`, `logoGlow: Colors.transparent`).
  - `CallSession.selectedVoiceScenarioName` (`String?`, cleared by `copyWith(clearSelectedVoice: true)`).
  - `CallProvider.selectedVoiceScenarioName` (`String?`), `selectRecordedVoice({required String scenarioId, required String filePath, String? scenarioName})`, and `updateRecordedVoiceName(String scenarioId, String name)`.
  - `AppLocalizations.answer` (`"Answer"` / `"Sagutin"` / `"Tubaga"`), `AppLocalizations.activeCallMutedStatus` (`"Muted"` / `"Naka-mute"` / `"Naka-mute"`), and updated `AppLocalizations.setupAudioMissingVoice` across `en`, `tl`, and `ceb`.

- [ ] **Step 1: Write failing unit tests in `frontend-client/test/v25_ui_redesign_test.dart`**

Create `frontend-client/test/v25_ui_redesign_test.dart` asserting:
- `GhostPalette.dark.background == const Color(0xFF0B0D0F)`, `GhostPalette.dark.accent == const Color(0xFF34C759)`, `GhostPalette.dark.logoGlow == Colors.transparent`, `GhostPalette.light.background == const Color(0xFFF3F4F6)`, `GhostPalette.light.accent == const Color(0xFF1B7F42)`, `GhostPalette.light.logoGlow == Colors.transparent`, and `GhostTheme.dark().colorScheme.primary == GhostPalette.dark.accent`.
- `CallProvider.selectRecordedVoice(scenarioId: 'rec_1', filePath: '/tmp/rec_1.m4a', scenarioName: 'Boss excuse')` populates `provider.selectedVoiceScenarioName == 'Boss excuse'`, `provider.updateRecordedVoiceName('rec_1', 'Updated excuse')` updates it, `updateRecordedVoiceName('other_id', 'Ignored')` leaves it unchanged, and `clearRecordedVoice()` clears it to `null`.
- `AppLocalizations` in `en`, `tl`, and `ceb` expose non-empty `answer` and `activeCallMutedStatus`, and `setupAudioMissingVoice` no longer mentions `"on-screen script"` / `"script"`.

- [ ] **Step 2: Run the new test to verify it fails**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart
```
Expected: FAIL (compile error for `scenarioName` / `updateRecordedVoiceName` / `answer` and palette mismatch).

- [ ] **Step 3: Update `GhostPalette` in `lib/theme/app_theme.dart` and flatten `GhostLogo` in `lib/widgets/ghost_logo.dart`**

- Replace `GhostPalette.dark` and `GhostPalette.light` tokens with the exact values from Spec §4.
- In `lib/widgets/ghost_logo.dart`, remove the `MaskFilter.blur` glow `drawPath` call and the top-white `LinearGradient` shader; draw a clean solid flat fill with `color` and `eyeColor` cutouts.

- [ ] **Step 4: Add backward-compatible `selectedVoiceScenarioName` to `CallSession` and `CallProvider`**

- In `lib/models/call_state.dart`: add `final String? selectedVoiceScenarioName;` (default `null`) to `CallSession`, wire into `copyWith({..., String? selectedVoiceScenarioName, bool clearSelectedVoice = false})`, and include in `==` / `hashCode` if defined.
- In `lib/providers/call_provider.dart`:
  - Add `String? get selectedVoiceScenarioName => _session.selectedVoiceScenarioName;`.
  - Update `selectRecordedVoice({required String scenarioId, required String filePath, String? scenarioName})` to trim optional `scenarioName` (`null` if blank) and store it (checking equality including name so re-selecting with a new name notifies).
  - Add `void updateRecordedVoiceName(String scenarioId, String name)` that updates `selectedVoiceScenarioName` and calls `notifyListeners()` when `_session.selectedVoiceScenarioId == scenarioId` and trimmed `name` is non-empty.

- [ ] **Step 5: Update `en`/`tl`/`ceb` ARB files and regenerate localizations**

- Add `"answer"` (`en`: `"Answer"`, `tl`: `"Sagutin"`, `ceb`: `"Tubaga"`) and `"activeCallMutedStatus"` (`en`: `"Muted"`, `tl`: `"Naka-mute"`, `ceb`: `"Naka-mute"`) with `@` metadata to `app_en.arb`, `app_tl.arb`, and `app_ceb.arb`.
- Update `"setupAudioMissingVoice"`:
  - `en`: `"No voice recording selected yet. Record a short clip so you hear a real voice when you answer."`
  - `tl`: `"Wala pang napiling voice recording. Mag-record ng maikling clip para may maririnig kang totoong boses pagkasagot mo."`
  - `ceb`: `"Wala pay napiling voice recording. Pag-record og mubo nga clip aron naa kay madungog nga tinuod nga tingog inig tubag nimo."`
- Run `flutter gen-l10n` from `frontend-client/`.

- [ ] **Step 6: Verify Task 1 tests pass**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart test/localization_and_assets_test.dart test/call_provider_recorded_voice_test.dart
```
Expected: PASS (note: if `localization_and_assets_test.dart` asserts an exact ARB key count, update it to 192 only if needed; check `setupAudioMissingVoice` assertions if any).

- [ ] **Step 7: Commit Task 1**

```bash
git add frontend-client/lib/theme/app_theme.dart frontend-client/lib/widgets/ghost_logo.dart frontend-client/lib/models/call_state.dart frontend-client/lib/providers/call_provider.dart frontend-client/lib/l10n/ frontend-client/test/v25_ui_redesign_test.dart
git commit -m "feat(ui): add Quiet Utility theme tokens, flat GhostLogo, l10n keys, and voice clip name sync"
```

---

### Task 2: Streamlined Setup Screen with Pinned Action Dock (`StealthTriggerScreen`)

**Files:**
- Modify: `frontend-client/lib/screens/stealth_trigger.dart`
- Modify: `frontend-client/test/v25_ui_redesign_test.dart`
- Modify (existing Setup tests referencing removed sections): `frontend-client/test/widget_test.dart`, `frontend-client/test/feature_audit_test.dart`, `frontend-client/test/v2_ux_offline_test.dart`, `frontend-client/test/v22_customization_test.dart`, `frontend-client/test/v24_ui_navigation_hardening_test.dart`

**Interfaces:**
- Consumes: Task 1's `GhostPalette`, flat `GhostLogo`, `CallProvider.selectedVoiceScenarioName`, `CallProvider.selectRecordedVoice(..., scenarioName: ...)`.
- Produces: Streamlined `StealthTriggerScreen` preserving public constructor (`onPreviewCountdown`, `audioService`), keys (`ringtone_preview_button`, `clear_recorded_voice_button`, `audio_warning_record_voice_cta`, `stealth_blackout_button`, `easter_egg_pack_card`, `easter_egg_pack_switch`, `ringing_timeout_chip_<preset>`, `auto_end_voice_switch`, `add_custom_caller_button`, `caller_name_field`, `save_caller_button`), and 5-tap logo Easter Egg unlock.

- [ ] **Step 1: Add failing Setup redesign widget tests to `frontend-client/test/v25_ui_redesign_test.dart`**

Add tests asserting:
1. Removed sections are absent: `SITUATION / EVENT`, `VOICE SCRIPT`, `Generate with AI`, `Write my own`, `SCRIPT LANGUAGE`, `Call screen style`, and `Key('call_skin_chip_android')` find zero widgets on `StealthTriggerScreen`.
2. Zero `'Bell MT'` font overrides exist in `StealthTriggerScreen`'s widget subtree.
3. Pinned bottom dock keeps the primary Arm button and `Key('stealth_blackout_button')` visible at `360×800` without scrolling, and renders cleanly with zero overflow at `320×568 @ 2.0×` across `en`, `tl`, and `ceb`.
4. Header Language & 3-option Theme (`Device setting` / `Light` / `Dark`) pickers work cleanly and keep `>= 48dp` touch targets.
5. Selecting a recorded voice via `CallProvider.selectRecordedVoice(..., scenarioName: 'Mom Call')` renders `'Mom Call'` in the Setup Audio group with a working `Key('clear_recorded_voice_button')`.

- [ ] **Step 2: Run the Setup tests to verify they fail**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart
```
Expected: FAIL (removed sections still present, pinned dock absent, `'Bell MT'` still present).

- [ ] **Step 3: Redesign `frontend-client/lib/screens/stealth_trigger.dart`**

Implement Spec §5.1 cleanly:
- Remove `_situationController`, `_scriptController`, `_selectedLanguage`, `_selectedMode`, `_selectedCallSkin`, `_glossyIconShadows`, `'Bell MT'` `Theme` wrapper, and the removed UI sections (`SITUATION / EVENT`, `VOICE SCRIPT`, `SCRIPT LANGUAGE`, `Call screen style`, and `PREVIEW` warning dot badge).
- Build the clean **Quiet Utility** layout:
  1. Compact top bar: 5-tap `GhostLogo(width: 26)` + `"GhostBuster"` wordmark on left; `48×48` App Language picker button + `48×48` 3-option Theme picker button (`brightness_auto_outlined` / `light_mode_outlined` / `dark_mode_outlined`) on right.
  2. Inset **CALLER** hero card (`c.surface`, `1px` `c.border`, `borderRadius: 14`, localized `Semantics(label: setupChooseCaller)`), opening the cleaned-up **Choose Caller** modal bottom sheet (preserving create/edit/delete custom caller flows + auto-close on save).
  3. Outside overline **DELAY** + segmented pill strip (`[10, 30, 60, 180]` with existing localized ARB labels + `Custom` chip, `Wrap` fallback at `> 1.35×` text scale or narrow width).
  4. Unified inset **AUDIO** container with `1px` hairline dividers:
     - **Ringtone** row (dropdown/popup + `48×48` `Key('ringtone_preview_button')`)
     - **Voice recording** row (`_VoiceScriptEntry` displaying `callProvider.selectedVoiceScenarioName ?? l10n.voiceSelectedForCall` when selected + `Key('clear_recorded_voice_button')`, or prompt when empty; passes `scenario.name` when returning from `VoiceScriptManagerScreen` via `selectRecordedVoice(..., scenarioName: picked.name)`)
     - Conditional **Cebu Comedy Pack** switch row (`Key('easter_egg_pack_card')`, `Key('easter_egg_pack_switch')`) when `easterEggUnlocked == true`.
  5. Calm conditional inline audio readiness notice (retaining `Key('audio_warning_record_voice_cta')`, `>= 48dp` height, `c.warningText` foreground).
  6. Inset **CALL BEHAVIOR** container: compact **Ringing timeout** pills (`Key('ringing_timeout_chip_<preset>')`) + hairline divider + **Auto-hang-up when voice ends** switch row (`Key('auto_end_voice_switch')`).
  7. Muted single-line offline simulation footnote inside scroll body.
  8. **Pinned `bottomNavigationBar` Action Dock** (`SafeArea(top: false)`, `1px` top `c.border`): primary `Expanded` **Arm** `FilledButton` (`52dp` height) + compact `52×52` (or icon+short label on wide) **Stealth Blackout** button (`Key('stealth_blackout_button')`).

- [ ] **Step 4: Update existing Setup tests that asserted removed Setup sections**

Update only the tests directly referencing removed Setup UI elements (`Generate with AI`, `SCRIPT LANGUAGE`, `call_skin_chip_*`, `_scriptController`) in:
- `test/widget_test.dart`
- `test/feature_audit_test.dart`
- `test/v2_ux_offline_test.dart`
- `test/v22_customization_test.dart`
- `test/v24_ui_navigation_hardening_test.dart`

Keep all `CallProvider` unit tests for `setCallSkin` / `setScriptLanguage` / `setVoiceScriptText` intact and passing!

- [ ] **Step 5: Run Setup & related tests**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart test/widget_test.dart test/feature_audit_test.dart test/v2_ux_offline_test.dart test/v22_customization_test.dart test/v24_ui_navigation_hardening_test.dart
```
Expected: PASS.

- [ ] **Step 6: Commit Task 2**

```bash
git add frontend-client/lib/screens/stealth_trigger.dart frontend-client/test/
git commit -m "feat(ui): streamline Setup screen with Quiet Utility layout and pinned Arm dock"
```

---

### Task 3: Hyper-Realistic Incoming & Active Call Screens (`IncomingCallScreen`, `ActiveCallScreen`)

**Files:**
- Modify: `frontend-client/lib/widgets/call_screen_components.dart`
- Modify: `frontend-client/lib/screens/incoming_call_ui.dart`
- Modify: `frontend-client/lib/screens/active_call_ui.dart`
- Modify: `frontend-client/test/v25_ui_redesign_test.dart`
- Modify (existing Call UI tests referencing `TAP TO ANSWER` / `EMERGENCY SCRIPT` / 4-button Active row): `frontend-client/test/call_flow_widget_test.dart`, `frontend-client/test/feature_audit_test.dart`, `frontend-client/test/ui_integration_test.dart`, `frontend-client/test/v22_customization_test.dart`, `frontend-client/test/v22_skins_and_a11y_test.dart`, `frontend-client/test/v24_ui_navigation_hardening_test.dart`

**Interfaces:**
- Consumes: Task 1's `AppLocalizations.answer` and `AppLocalizations.activeCallMutedStatus`.
- Produces:
  - Unified platform-adaptive realistic `IncomingCallScreen` (preserving constructor signature including optional `callSkinId` for backward compatibility; dual circular Decline & Answer buttons with localized `Semantics`).
  - Unified platform-adaptive realistic `ActiveCallScreen` (preserving constructor signature including optional `script` & `callSkinId`; zero `EmergencyScriptCard`, zero `Script` button, 3-control Mute/Keypad/Speaker row, live `Key('active_call_dialed_digits')` + `Key('active_call_keypad_backspace')` when keypad is open, red End Call button, intact `#000000` proximity cheek-guard).

- [ ] **Step 1: Add failing Call UI realism tests to `frontend-client/test/v25_ui_redesign_test.dart`**

Add widget tests asserting:
1. `IncomingCallScreen` renders caller name, caller number, non-glowing `CallAvatar`, and side-by-side circular **Decline** and **Answer** buttons (same `dy` center, `>= 48dp` targets, localized `Semantics`), with zero `"SLIDE TO ANSWER"` / `"TAP TO ANSWER"` clutter; tapping Answer invokes `onAnswer`, tapping Decline invokes `onDecline`.
2. `ActiveCallScreen` renders caller name, subtle live tabular `durationText` (zero `"EMERGENCY SCRIPT"` text, zero `EmergencyScriptCard`, zero `Script` button), exactly **3** `CallControlButton` widgets (`Mute`, `Keypad`, `Speaker`) on one horizontal row at `360×800 @ 1.0×`, and shows `activeCallMutedStatus` when `isMuted: true`.
3. Opening Keypad hides the avatar, displays `Key('active_call_dialed_digits')` as digits are dialed (invoking `onDialDigit`), handles 25+ dialed digits with zero overflow, and removes the last digit on `Key('active_call_keypad_backspace')` tap.
4. Proximity cheek-guard (`isProximityNear: true`) while Keypad is open covers the screen in opaque `#000000` and blocks keypad taps.
5. Both `IncomingCallScreen` and `ActiveCallScreen` render with zero overflow at `320×568 @ 2.0×` text scale in `en`, `tl`, and `ceb`, on both Android and iOS `debugDefaultTargetPlatformOverride`.

- [ ] **Step 2: Run the Call UI tests to verify they fail**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart
```
Expected: FAIL (EmergencyScriptCard present, 4 buttons instead of 3, missing dialed-digits readout, old IncomingCallScreen layout).

- [ ] **Step 3: Refine `lib/widgets/call_screen_components.dart`**

- Update `CallSkinStyle` dark call gradients to subtle matte obsidian/slate tones (Android `#12161C -> #0A0D11 -> #060709`; iOS `#1B1E24 -> #101216 -> #08090B`), refined translucent `controlFill` (`#1FFFFFFF`), crisp active fill (`#F4F6F8` + `#0B0D0F` ink), `#EA4335` red, and `#1E8E3E` WCAG-AA answer green.
- Remove `showHalo` neon shadow glow from `CallAvatar` (keep parameter for signature compatibility, render clean subtle `1px` border).
- Keep `CallControlButton` crisp and translucent (`64dp` circle, smooth `12.5sp` white label below, `expand` support for single-row layout).

- [ ] **Step 4: Redesign `lib/screens/incoming_call_ui.dart`**

Implement Spec §5.2 cleanly:
- Single cohesive platform-adaptive layout (`defaultTargetPlatform == TargetPlatform.iOS` adjusts subtle gradient & typography polish; `callSkinId` preserved on widget for backward compatibility).
- Upper third: subtle `"Incoming call"` status (`15sp`, `#AEB6C2`), bold clean `callerName` (`34sp w500`, `letterSpacing: -0.4`), and `callerNumber` (`16sp`, tabular figures).
- Center: clean `116dp` (responsive `88–116dp`) `CallAvatar`.
- Bottom anchored dual-action row (`SafeArea`, `maxWidth: 340` centered):
  - Left: `68×68` circular `#EA4335` **Decline** (`Icons.call_end_rounded`) + localized `l10n?.decline ?? 'Decline'` label, wrapped in `Semantics(button: true, label: semanticsDeclineCall)`.
  - Right: `68×68` circular `#1E8E3E` **Answer** (`Icons.call_rounded`) + localized `l10n?.answer ?? 'Answer'` label, wrapped in `Semantics(button: true, label: semanticsAnswerCall)`.

- [ ] **Step 5: Redesign `lib/screens/active_call_ui.dart`**

Implement Spec §5.3 cleanly:
- Remove `EmergencyScriptCard`, `_scriptVisible`, and the 4th `Script` `CallControlButton` (keep optional `script` and `callSkinId` constructor fields for backward compatibility).
- Top block: `callerName` (`30sp w500`) + subtle tabular `durationText` (`16sp w400`, `#B4BCC7`) + subtle muted status badge (`activeCallMutedStatus`) when `_muted == true`.
- Center: `96dp` `CallAvatar` when `!_keypadVisible`; when `_keypadVisible`, display a single-line scrollable/ellipsized dialed-digits bar (`Key('active_call_dialed_digits')`) + `48×48` backspace button (`Key('active_call_keypad_backspace')`), translucent `3×4` `DialPadButton` grid (appending to `_dialedDigits` state + calling `widget.onDialDigit` + `HapticFeedback.selectionClick()`), and compact `"Hide Keypad"` button.
- Bottom anchored cluster: 3-button horizontal row (`Mute`, `Keypad`, `Speaker` — `Wrap` fallback above `1.35×` text scale) + authentic red **End Call** button (`84×64` stadium pill on Android, `70×70` circle on iOS, `#EA4335`).
- Preserve the full-screen `PopScope(canPop: false)` and `#000000` proximity cheek-guard overlay wrapping the entire screen (including open keypad!).

- [ ] **Step 6: Update existing Call UI tests to match the realistic call screens**

Update assertions in:
- `test/call_flow_widget_test.dart` (tap Answer semantics/button instead of `'TAP TO ANSWER'` / `'slide to answer'`)
- `test/feature_audit_test.dart` (tap Answer, assert zero `EMERGENCY SCRIPT` card)
- `test/ui_integration_test.dart` (tap Answer)
- `test/v22_customization_test.dart` & `test/v22_skins_and_a11y_test.dart` (update 3-button active call row & incoming call controls while keeping DTMF & `320×568 @ 2.0×` a11y checks)
- `test/v24_ui_navigation_hardening_test.dart` (update 4-button -> 3-button single-row `ActiveCallScreen` check)

- [ ] **Step 7: Run all Call UI tests**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart test/call_flow_widget_test.dart test/feature_audit_test.dart test/ui_integration_test.dart test/v22_customization_test.dart test/v22_skins_and_a11y_test.dart test/v23_proximity_test.dart test/v24_ui_navigation_hardening_test.dart
```
Expected: PASS.

- [ ] **Step 8: Commit Task 3**

```bash
git add frontend-client/lib/widgets/call_screen_components.dart frontend-client/lib/screens/incoming_call_ui.dart frontend-client/lib/screens/active_call_ui.dart frontend-client/test/
git commit -m "feat(ui): redesign Incoming and Active Call screens for native OS realism"
```

---

### Task 4: Calm Countdown, Realistic Call Ended & Studio Voice Script Manager

**Files:**
- Modify: `frontend-client/lib/screens/countdown_screen.dart`
- Modify: `frontend-client/lib/screens/call_ended_screen.dart`
- Modify: `frontend-client/lib/screens/voice_script_manager_screen.dart`
- Modify: `frontend-client/test/v25_ui_redesign_test.dart`
- Modify (existing tests checking `"PHANTOM EXIT"` on Countdown): `frontend-client/test/localization_and_assets_test.dart`

**Interfaces:**
- Consumes: Task 1's `GhostPalette` and `CallProvider.updateRecordedVoiceName(String scenarioId, String name)`.
- Produces:
  - Calm `CountdownScreen` (same constructor & `PopScope`, zero `"PHANTOM EXIT"` banner, zero glossy icon shadows).
  - Matching dark `CallEndedScreen` (same constructor & `PopScope`).
  - Studio-styled `VoiceScriptManagerScreen` (zero `'Bell MT'`, inset clip rows, multi-bar amplitude meter, and automatic `CallProvider.updateRecordedVoiceName` sync when renaming the currently selected clip).

- [ ] **Step 1: Add failing tests for Countdown, Call Ended, and Voice Script Manager to `frontend-client/test/v25_ui_redesign_test.dart`**

Add widget tests asserting:
1. `CountdownScreen` renders `formattedTime`, `callerName`, **Cancel**, and **Ring now** with zero `"PHANTOM EXIT"` banner and zero overflow at `320×568 @ 2.0×`.
2. `CallEndedScreen` renders `"Call ended"`, `"$callerName  ·  $durationText"`, and `"RETURN TO SETUP"` with zero overflow at `320×568 @ 2.0×`.
3. `VoiceScriptManagerScreen` has zero `'Bell MT'` font overrides, renders the multi-bar level meter in `ManagerPhase.recording`, and renaming the currently selected recording calls `CallProvider.updateRecordedVoiceName` so `provider.selectedVoiceScenarioName` immediately reflects the new name.

- [ ] **Step 2: Run the new tests to verify they fail**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart
```
Expected: FAIL (`"PHANTOM EXIT"` present on Countdown, `'Bell MT'` present on VoiceScriptManagerScreen, rename does not sync `selectedVoiceScenarioName`).

- [ ] **Step 3: Redesign `lib/screens/countdown_screen.dart` and `lib/screens/call_ended_screen.dart`**

- In `countdown_screen.dart`: remove `_CountdownHeader` (`"PHANTOM EXIT · STEALTH ACTIVE"`) and `_glossyIconShadows`. Implement Spec §5.4 (subtle top status caption, `220dp` `3dp`-stroke precision ring with `52sp w300` tabular countdown, compact inset caller pill, calm keep-open line, clean outlined **Cancel** + subtle **Ring now**).
- In `call_ended_screen.dart`: align colors (`#0A0D11` canvas, `#1A1F26` muted hangup badge, `#1F252D` pill button, `28sp w500` heading, `#9099A3` tabular `"$callerName  ·  $durationText"`) with Spec §5.5.

- [ ] **Step 4: Redesign `lib/screens/voice_script_manager_screen.dart` & sync active clip rename**

- Remove the `Theme(... fontFamily: 'Bell MT')` wrapper.
- Implement Spec §5.6:
  - Flat `0`-elevation `AppBar` with subtle `1px` bottom hairline.
  - Inset grouped saved-clip cards (`c.surface`, `1px` `c.border`, `borderRadius: 14`) with circular Play/Stop button, title, tabular duration badge, green `"Selected"` pill when active, clean **Use for call** action, and compact overflow menu (**Rename**, **Delete**) keeping `>= 48dp` targets and `320×568 @ 2.0×` responsiveness.
  - Studio `_RecordingView` with red status dot + live label, `52sp w300` tabular timer, 11-bar symmetric amplitude visualizer driven deterministically by `controller.level`, and balanced Cancel / Pause-Resume / Stop transport buttons.
  - Clean `_ReviewView` card + Retake / Save actions.
  - In `_promptRename`: after `await _c.rename(...)`, if `widget.selectedScenarioId == scenario.id` (or `callProvider?.selectedVoiceScenarioId == scenario.id`), call `callProvider?.updateRecordedVoiceName(scenario.id, result.name)` safely!

- [ ] **Step 5: Update `test/localization_and_assets_test.dart` if it asserts `"PHANTOM EXIT"` rendered on `CountdownScreen`**

Update the Countdown rendering assertion in `localization_and_assets_test.dart` (keep ARB key parity checks intact).

- [ ] **Step 6: Verify Task 4 tests pass**

Run (from `frontend-client/`):
```powershell
flutter test test/v25_ui_redesign_test.dart test/localization_and_assets_test.dart test/voice_script_manager_widget_test.dart test/v24_voice_manager_hardening_test.dart
```
Expected: PASS.

- [ ] **Step 7: Commit Task 4**

```bash
git add frontend-client/lib/screens/countdown_screen.dart frontend-client/lib/screens/call_ended_screen.dart frontend-client/lib/screens/voice_script_manager_screen.dart frontend-client/test/
git commit -m "feat(ui): redesign Countdown, Call Ended, and studio Voice Script Manager"
```

---

### Task 5: Docs Sync & Full Verification Gate

**Files:**
- Modify: `README.md`
- Modify: `frontend-client/README.md`
- Modify: `docs/architecture/overview.md`
- Modify: `docs/engineering/testing-ci-and-backlog.md`
- Modify: `docs/engineering/device-verification-matrix.md`

**Interfaces:**
- Consumes: Finalized Tasks 1–4 implementation and 192-key ARB parity.
- Produces: Up-to-date documentation and fully verified build/test artifacts ready for USB testing on `CPH2591`.

- [ ] **Step 1: Sync documentation to the redesigned UI & 192 ARB keys**

Update `README.md`, `frontend-client/README.md`, `docs/architecture/overview.md`, `docs/engineering/testing-ci-and-backlog.md`, and `docs/engineering/device-verification-matrix.md`:
- Update ARB key parity count (`190` → `192`).
- Document the streamlined Quiet Utility Setup (pinned Arm/Blackout dock, on-device Voice Recording focus without non-audible text/AI script fields or manual skin picker), platform-adaptive realistic Incoming & Active Call screens (with live DTMF dialed-digits readout), and `test/v25_ui_redesign_test.dart`.

- [ ] **Step 2: Run full formatting, static analysis, and 4-shard Flutter test suite**

Run (from `frontend-client/`):
```powershell
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
dart tool/fast_test.dart --shards=4 --reporter=compact
```
Expected: 0 formatting changes, 0 analyzer issues, 100% tests passed.

- [ ] **Step 3: Build Android debug & release APKs and verify zero-`INTERNET` release manifest**

Run (from `frontend-client/`):
```powershell
flutter build apk --debug --no-pub
flutter build apk --release --no-pub
Select-String -Path "build\app\intermediates\merged_manifests\release\processReleaseManifest\AndroidManifest.xml" -Pattern "uses-permission|allowBackup"
```
Expected: Both APKs build cleanly; merged release manifest has `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `VIBRATE`, `android:allowBackup="false"`, and zero `INTERNET` / `ACCESS_NETWORK_STATE`.

- [ ] **Step 4: Run Python tools & repo hygiene checks**

Run (from repo root & `backend-tools/`):
```powershell
python .github/scripts/check_repo_hygiene.py
Set-Location backend-tools; python -m compileall scripts tests; python -m unittest discover -s tests -v
```
Expected: `Repository hygiene check PASSED` and 43 tests (`OK (skipped=1)`).

- [ ] **Step 5: Commit Task 5**

```bash
git add README.md frontend-client/README.md docs/
git commit -m "docs: sync architecture, testing, and README for Quiet Utility UI redesign"
```
