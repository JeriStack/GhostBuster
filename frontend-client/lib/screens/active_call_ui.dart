import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../widgets/call_screen_components.dart';
import '../widgets/dial_pad_button.dart';

/// Screen simulating a hyper-realistic active ongoing phone call with elapsed
/// duration display, live DTMF keypad with dialed digits readout, proximity
/// cheek-guard shield, and platform-adaptive native call controls.
class ActiveCallScreen extends StatefulWidget {
  const ActiveCallScreen({
    super.key,
    this.script = '',
    required this.onEndCall,
    this.callerName = 'Riley Morgan',
    this.durationText = '00:18',
    this.isMuted,
    this.isSpeakerOn,
    this.onToggleMute,
    this.onToggleSpeaker,
    this.callSkinId = CallScreenSkin.defaultId,
    this.avatarColorValue,
    this.avatarImagePath,
    this.avatarBadge,
    this.onDialDigit,
    this.isProximityNear = false,
  });

  /// Retained for backward constructor compatibility; no script overlay is
  /// rendered on the active call screen.
  final String script;
  final VoidCallback onEndCall;
  final String callerName;
  final String? durationText;
  final bool? isMuted;
  final bool? isSpeakerOn;
  final VoidCallback? onToggleMute;
  final VoidCallback? onToggleSpeaker;

  /// Visual skin identifier retained for backward compatibility.
  final String callSkinId;

  /// Optional ARGB color value tinting the caller avatar.
  final int? avatarColorValue;

  /// Optional locally stored caller photo shown in the avatar.
  final String? avatarImagePath;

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
  String _dialedDigits = '';

  bool get _muted => widget.isMuted ?? _localMuted;
  bool get _speakerOn => widget.isSpeakerOn ?? _localSpeakerOn;

  void _handleDialDigit(String digit) {
    HapticFeedback.selectionClick();
    setState(() {
      _dialedDigits = '$_dialedDigits$digit';
    });
    widget.onDialDigit?.call(digit);
  }

  void _handleBackspace() {
    if (_dialedDigits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dialedDigits = _dialedDigits.substring(0, _dialedDigits.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final resolvedSkin = CallSkinStyle.of(widget.callSkinId);
    final isIosPlatform = defaultTargetPlatform == TargetPlatform.iOS;
    final style = isIosPlatform ? CallSkinStyle.ios : CallSkinStyle.android;
    final useSingleRowControls =
        MediaQuery.textScalerOf(context).scale(1.0) <= 1.35;

    final controlButtons = [
      CallControlButton(
        icon: _muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
        label: _muted ? (l10n?.unmute ?? 'Unmute') : (l10n?.mute ?? 'Mute'),
        semanticsLabel: l10n?.semanticsToggleMute ?? 'Toggle mute',
        isSelected: _muted,
        surfaceColor: style.controlFill,
        selectedColor: style.controlSelectedFill,
        selectedForegroundColor: style.controlSelectedForeground,
        borderColor: style.controlBorder,
        expand: useSingleRowControls,
        onTap: () {
          if (widget.onToggleMute != null) {
            widget.onToggleMute!();
          } else {
            setState(() => _localMuted = !_localMuted);
          }
        },
      ),
      CallControlButton(
        icon: Icons.dialpad_rounded,
        label: l10n?.keypad ?? 'Keypad',
        semanticsLabel: l10n?.semanticsToggleKeypad ?? 'Toggle keypad',
        isSelected: _keypadVisible,
        surfaceColor: style.controlFill,
        selectedColor: style.controlSelectedFill,
        selectedForegroundColor: style.controlSelectedForeground,
        borderColor: style.controlBorder,
        expand: useSingleRowControls,
        onTap: () => setState(() => _keypadVisible = !_keypadVisible),
      ),
      CallControlButton(
        icon: _speakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
        label: l10n?.speaker ?? 'Speaker',
        semanticsLabel: l10n?.semanticsToggleSpeaker ?? 'Toggle speaker',
        isSelected: _speakerOn,
        surfaceColor: style.controlFill,
        selectedColor: style.controlSelectedFill,
        selectedForegroundColor: style.controlSelectedForeground,
        borderColor: style.controlBorder,
        expand: useSingleRowControls,
        onTap: () {
          if (widget.onToggleSpeaker != null) {
            widget.onToggleSpeaker!();
          } else {
            setState(() => _localSpeakerOn = !_localSpeakerOn);
          }
        },
      ),
    ];

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: ValueKey<String>('active_call_skin_${resolvedSkin.id}'),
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
                          final minHeight = (constraints.maxHeight - 56)
                              .clamp(0.0, double.infinity);

                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: minHeight,
                                  maxWidth: 440,
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          widget.callerName,
                                          maxLines: 2,
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 30,
                                            fontWeight: FontWeight.w500,
                                            letterSpacing: -0.3,
                                            height: 1.15,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          widget.durationText ?? '00:18',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Color(0xFFB4BCC7),
                                            fontSize: 16,
                                            fontWeight: FontWeight.w400,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        if (_muted) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0x1AFFFFFF),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              l10n?.activeCallMutedStatus ??
                                                  'Muted',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Color(0xFFAEB6C2),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: _keypadVisible
                                          ? _ActiveCallKeypad(
                                              style: style,
                                              dialedDigits: _dialedDigits,
                                              onDialDigit: _handleDialDigit,
                                              onBackspace: _handleBackspace,
                                              onClose: () {
                                                setState(() =>
                                                    _keypadVisible = false);
                                              },
                                            )
                                          : CallAvatar(
                                              diameter: 96,
                                              colorValue:
                                                  widget.avatarColorValue,
                                              imagePath: widget.avatarImagePath,
                                              badge: widget.avatarBadge,
                                              defaultFillColor:
                                                  style.avatarDefaultFill,
                                              borderColor:
                                                  style.avatarDefaultBorder,
                                              showHalo: false,
                                            ),
                                    ),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (useSingleRowControls)
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 320,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                for (var i = 0;
                                                    i < controlButtons.length;
                                                    i++) ...[
                                                  if (i > 0)
                                                    const SizedBox(width: 12),
                                                  Expanded(
                                                    child: controlButtons[i],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          )
                                        else
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            spacing: 12,
                                            runSpacing: 16,
                                            children: controlButtons,
                                          ),
                                        const SizedBox(height: 26),
                                        _EndCallButton(
                                          style: style,
                                          isIosPlatform: isIosPlatform,
                                          onPressed: widget.onEndCall,
                                        ),
                                      ],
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
      ),
    );
  }
}

class _ActiveCallKeypad extends StatelessWidget {
  const _ActiveCallKeypad({
    required this.style,
    required this.dialedDigits,
    required this.onDialDigit,
    required this.onBackspace,
    required this.onClose,
  });

  final CallSkinStyle style;
  final String dialedDigits;
  final ValueChanged<String> onDialDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClose;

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

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonSize = constraints.maxWidth < 248 ? 60.0 : 66.0;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.center,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Text(
                            dialedDigits,
                            key: const Key('active_call_dialed_digits'),
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 1.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (dialedDigits.isNotEmpty)
                      IconButton(
                        key: const Key('active_call_keypad_backspace'),
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: onBackspace,
                        icon: const Icon(
                          Icons.backspace_outlined,
                          color: Color(0xFFB4BCC7),
                          size: 22,
                        ),
                        tooltip: l10n?.voiceDelete ?? 'Delete',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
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
                        onTap: () => onDialDigit(digits[row * 3 + column].$1),
                      ),
                  ],
                ),
                if (row < 3) const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              Semantics(
                button: true,
                label: l10n?.semanticsHideKeypad ?? 'Hide keypad',
                excludeSemantics: true,
                onTap: onClose,
                child: TextButton(
                  onPressed: onClose,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white.withValues(alpha: 0.9),
                    minimumSize: const Size(88, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: Text(
                    l10n?.hideKeypad ?? 'Hide Keypad',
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
    required this.isIosPlatform,
    required this.onPressed,
  });

  final CallSkinStyle style;
  final bool isIosPlatform;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final endCallSemantics = l10n?.semanticsEndCall ?? 'End call';

    final Widget control = isIosPlatform
        ? SizedBox.square(
            dimension: 70,
            child: Material(
              color: style.accentRed,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: const Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          )
        : SizedBox(
            width: 84,
            height: 64,
            child: Material(
              color: style.accentRed,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: const Icon(
                  Icons.call_end_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          );

    return Semantics(
      label: endCallSemantics,
      button: true,
      excludeSemantics: true,
      onTap: onPressed,
      child: control,
    );
  }
}
