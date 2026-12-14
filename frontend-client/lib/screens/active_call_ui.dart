import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../widgets/call_screen_components.dart';
import '../widgets/dial_pad_button.dart';

/// Screen simulating an active ongoing phone call with elapsed time display,
/// selectable call screen skins, and live DTMF keypad controls.
class ActiveCallScreen extends StatefulWidget {
  const ActiveCallScreen({
    super.key,
    required this.script,
    required this.onEndCall,
    this.callerName = 'Riley Morgan',
    this.durationText = '00:18',
    this.isMuted,
    this.isSpeakerOn,
    this.onToggleMute,
    this.onToggleSpeaker,
    this.callSkinId = CallScreenSkin.defaultId,
    this.avatarColorValue,
    this.avatarBadge,
    this.onDialDigit,
    this.isProximityNear = false,
  });

  final String script;
  final VoidCallback onEndCall;
  final String callerName;
  final String? durationText;
  final bool? isMuted;
  final bool? isSpeakerOn;
  final VoidCallback? onToggleMute;
  final VoidCallback? onToggleSpeaker;

  /// Visual skin identifier (`ghostbuster`, `android`, or `ios`).
  final String callSkinId;

  /// Optional ARGB color value tinting the caller avatar.
  final int? avatarColorValue;

  /// Optional badge/initials displayed inside the caller avatar.
  final String? avatarBadge;

  /// Optional callback invoked when the user taps a keypad digit (`0-9`, `*`, `#`).
  final ValueChanged<String>? onDialDigit;

  /// Whether the proximity sensor currently detects the phone near the ear.
  final bool isProximityNear;

  @override
  State<ActiveCallScreen> createState() => _ActiveCallScreenState();
}

class _ActiveCallScreenState extends State<ActiveCallScreen> {
  bool _localMuted = false;
  bool _keypadVisible = false;
  bool _localSpeakerOn = false;

  /// The Script button shows/hides the script card (e.g. before showing the
  /// screen to someone). Visible by default, as in the original design.
  bool _scriptVisible = true;

  bool get _muted => widget.isMuted ?? _localMuted;
  bool get _speakerOn => widget.isSpeakerOn ?? _localSpeakerOn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = CallSkinStyle.of(widget.callSkinId);
    final isAndroid = style.id == CallScreenSkin.android;
    final isIos = style.id == CallScreenSkin.ios;

    return Scaffold(
      key: ValueKey<String>('active_call_skin_${style.id}'),
      backgroundColor: style.backgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AbsorbPointer(
            absorbing: widget.isProximityNear,
            child: ExcludeSemantics(
              excluding: widget.isProximityNear,
              child: ExcludeFocus(
                excluding: widget.isProximityNear,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: style.backgroundGradient == null
                        ? style.backgroundColor
                        : null,
                    gradient: style.backgroundGradient,
                  ),
                  child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 500),
                              child: Column(
                                children: [
                                  if (_scriptVisible) ...[
                                    EmergencyScriptCard(
                                      script: widget.script,
                                      title: l10n?.activeCallScriptTitle ??
                                          'EMERGENCY SCRIPT',
                                      surfaceColor: style.surfaceColor,
                                      borderColor: style.borderColor,
                                      titleColor: style.mutedColor,
                                      borderRadius: style.scriptCardRadius,
                                    ),
                                    SizedBox(height: isIos ? 26 : 34),
                                  ],
                                  CallAvatar(
                                    diameter: isIos ? 104 : 138,
                                    colorValue: widget.avatarColorValue,
                                    badge: widget.avatarBadge,
                                    defaultFillColor: style.avatarDefaultFill,
                                    borderColor: style.avatarDefaultBorder,
                                    showHalo: isAndroid,
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    widget.callerName,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(height: isIos ? 16 : 28),
                                  Text(
                                    l10n?.callConnected ?? 'Connected',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: style.accentGreen,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      widget.durationText ?? '00:18',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 44,
                                        fontWeight: FontWeight.w300,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 38),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing:
                                        constraints.maxWidth < 370 ? 8 : 12,
                                    runSpacing: 16,
                                    children: [
                                      CallControlButton(
                                        icon: _muted
                                            ? Icons.mic_off_rounded
                                            : Icons.mic_none_rounded,
                                        label: _muted
                                            ? (l10n?.unmute ?? 'Unmute')
                                            : (l10n?.mute ?? 'Mute'),
                                        semanticsLabel:
                                            l10n?.semanticsToggleMute ??
                                                'Toggle mute',
                                        isSelected: _muted,
                                        surfaceColor: style.controlFill,
                                        selectedColor:
                                            style.controlSelectedFill,
                                        selectedForegroundColor:
                                            style.controlSelectedForeground,
                                        borderColor: style.controlBorder,
                                        onTap: () {
                                          if (widget.onToggleMute != null) {
                                            widget.onToggleMute!();
                                          } else {
                                            setState(() =>
                                                _localMuted = !_localMuted);
                                          }
                                        },
                                      ),
                                      CallControlButton(
                                        icon: Icons.dialpad_rounded,
                                        label: l10n?.keypad ?? 'Keypad',
                                        semanticsLabel:
                                            l10n?.semanticsToggleKeypad ??
                                                'Toggle keypad',
                                        isSelected: _keypadVisible,
                                        surfaceColor: style.controlFill,
                                        selectedColor:
                                            style.controlSelectedFill,
                                        selectedForegroundColor:
                                            style.controlSelectedForeground,
                                        borderColor: style.controlBorder,
                                        onTap: () => setState(
                                          () =>
                                              _keypadVisible = !_keypadVisible,
                                        ),
                                      ),
                                      CallControlButton(
                                        icon: _speakerOn
                                            ? Icons.volume_up_rounded
                                            : Icons.volume_down_rounded,
                                        label: l10n?.speaker ?? 'Speaker',
                                        semanticsLabel:
                                            l10n?.semanticsToggleSpeaker ??
                                                'Toggle speaker',
                                        isSelected: _speakerOn,
                                        surfaceColor: style.controlFill,
                                        selectedColor:
                                            style.controlSelectedFill,
                                        selectedForegroundColor:
                                            style.controlSelectedForeground,
                                        borderColor: style.controlBorder,
                                        onTap: () {
                                          if (widget.onToggleSpeaker != null) {
                                            widget.onToggleSpeaker!();
                                          } else {
                                            setState(
                                              () => _localSpeakerOn =
                                                  !_localSpeakerOn,
                                            );
                                          }
                                        },
                                      ),
                                      CallControlButton(
                                        icon: Icons.notes_rounded,
                                        label:
                                            l10n?.activeCallScript ?? 'Script',
                                        semanticsLabel:
                                            l10n?.semanticsToggleScript ??
                                                'Toggle emergency script',
                                        isSelected: _scriptVisible,
                                        surfaceColor: style.controlFill,
                                        selectedColor:
                                            style.controlSelectedFill,
                                        selectedForegroundColor:
                                            style.controlSelectedForeground,
                                        borderColor: style.controlBorder,
                                        onTap: () => setState(
                                          () =>
                                              _scriptVisible = !_scriptVisible,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_keypadVisible) ...[
                                    const SizedBox(height: 22),
                                    _PreviewKeypad(
                                      style: style,
                                      onDialDigit: widget.onDialDigit,
                                      onClose: () {
                                        setState(() => _keypadVisible = false);
                                      },
                                    ),
                                  ],
                                  const SizedBox(height: 30),
                                  _EndCallButton(
                                    style: style,
                                    onPressed: widget.onEndCall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.isProximityNear)
            Positioned.fill(
              child: Listener(
                key: const ValueKey<String>('active_call_proximity_shield'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) {},
                child: Semantics(
                  liveRegion: true,
                  label: l10n?.semanticsProximityScreenDimmed ??
                      'Screen dimmed while phone is near your ear',
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreviewKeypad extends StatelessWidget {
  const _PreviewKeypad({
    required this.style,
    required this.onClose,
    this.onDialDigit,
  });

  final CallSkinStyle style;
  final VoidCallback onClose;
  final ValueChanged<String>? onDialDigit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const digits = [
      ('1', ''),
      ('2', 'ABC'),
      ('3', 'DEF'),
      ('4', 'GHI'),
      ('5', 'JKL'),
      ('6', 'MNO'),
      ('7', 'PQRS'),
      ('8', 'TUV'),
      ('9', 'WXYZ'),
      ('*', ''),
      ('0', '+'),
      ('#', ''),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.keypadSurface,
        borderRadius: BorderRadius.circular(style.keypadRadius),
        border: Border.all(color: style.keypadBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonSize = constraints.maxWidth < 228 ? 56.0 : 64.0;
          return Column(
            children: [
              for (var row = 0; row < 4; row++) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var column = 0; column < 3; column++)
                      DialPadButton(
                        digit: digits[row * 3 + column].$1,
                        subtext: digits[row * 3 + column].$2,
                        size: buttonSize,
                        backgroundColor: style.keypadKeyFill,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onDialDigit?.call(digits[row * 3 + column].$1);
                        },
                      ),
                  ],
                ),
                if (row < 3) const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              Semantics(
                button: true,
                label: l10n?.semanticsHideKeypad ?? 'Hide keypad',
                excludeSemantics: true,
                onTap: onClose,
                child: TextButton(
                  onPressed: onClose,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                  child: Text(
                    l10n?.hideKeypad.toUpperCase() ?? 'HIDE KEYPAD',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EndCallButton extends StatelessWidget {
  const _EndCallButton({
    required this.style,
    required this.onPressed,
  });

  final CallSkinStyle style;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAndroid = style.id == CallScreenSkin.android;
    final isIos = style.id == CallScreenSkin.ios;
    final endCallSemantics = l10n?.semanticsEndCall ?? 'End call';

    final Widget control = isAndroid
        ? SizedBox(
            width: 112,
            height: 68,
            child: Material(
              color: style.accentRed,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: const Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          )
        : SizedBox.square(
            dimension: isIos ? 78 : 86,
            child: Material(
              color: style.accentRed,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: isIos ? 34 : 36,
                ),
              ),
            ),
          );

    return Semantics(
      label: endCallSemantics,
      button: true,
      child: Column(
        children: [
          control,
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Text(
              l10n?.endCall.toUpperCase() ?? 'END CALL',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
