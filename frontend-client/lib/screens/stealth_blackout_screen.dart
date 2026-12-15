import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';

/// Pitch-black OLED-friendly full-screen widget that mimics a turned-off or
/// locked phone while keeping the foreground countdown alive.
///
/// Covert gestures:
/// - Double-tap anywhere while idle to arm the simulated call (with a subtle
///   haptic pulse). Ignored once armed to prevent double-triggering.
/// - Long-press anywhere to cancel any active countdown and exit stealth mode
///   (with a haptic pulse).
/// - System back button ([PopScope]) cancels any active countdown and exits.
///
/// Accessibility:
/// - Exposes localized [Semantics] action nodes and keyboard shortcuts
///   (`Enter`/`Space` to arm, `Escape` to exit) so screen-reader and keyboard
///   users are never trapped on a black screen.
///
/// Owns zero countdown timers; the only internal [Timer] fades the low-contrast
/// hint text to opacity `0.0` and is cancelled in [dispose].
class StealthBlackoutScreen extends StatefulWidget {
  const StealthBlackoutScreen({
    super.key,
    required this.isCountingDown,
    required this.remainingSeconds,
    required this.onArm,
    required this.onCancel,
    required this.onExit,
    this.enableSystemUiChanges = true,
    this.hintFadeDuration = const Duration(seconds: 3),
    this.onHapticPulse,
  });

  /// Pure OLED pitch-black background color (`#000000`).
  static const Color backgroundColor = Color(0xFF000000);

  /// Whether a simulated-call countdown is currently active.
  final bool isCountingDown;

  /// Remaining countdown seconds owned by the parent/provider.
  final int remainingSeconds;

  /// Called when the user covertly arms the countdown while idle.
  final VoidCallback onArm;

  /// Called when the user exits while [isCountingDown] is true.
  final VoidCallback onCancel;

  /// Called when the user exits Stealth Blackout mode.
  final VoidCallback onExit;

  /// Whether to toggle [SystemUiMode.immersiveSticky] on mount and restore
  /// [SystemUiMode.manual] with [SystemUiOverlay.values] on dispose.
  final bool enableSystemUiChanges;

  /// Delay before the ultra-low-contrast hint fades to full blackout (`0.0`).
  final Duration hintFadeDuration;

  /// Optional haptic pulse override (primarily for deterministic widget tests).
  /// Defaults to [HapticFeedback.mediumImpact] on arm and
  /// [HapticFeedback.heavyImpact] on exit.
  final FutureOr<void> Function()? onHapticPulse;

  @override
  State<StealthBlackoutScreen> createState() => _StealthBlackoutScreenState();
}

class _StealthBlackoutScreenState extends State<StealthBlackoutScreen> {
  static const Color _hintColor = Color(0x38FFFFFF);
  static const Duration _hintFadeAnimationDuration =
      Duration(milliseconds: 600);
  static const SystemUiOverlayStyle _blackoutOverlayStyle =
      SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: StealthBlackoutScreen.backgroundColor,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  bool _showHint = true;
  Timer? _hintFadeTimer;

  @override
  void initState() {
    super.initState();
    if (widget.enableSystemUiChanges) {
      _setSystemUiMode(SystemUiMode.immersiveSticky);
    }
    _scheduleHintFade();
  }

  @override
  void didUpdateWidget(covariant StealthBlackoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enableSystemUiChanges != oldWidget.enableSystemUiChanges) {
      if (widget.enableSystemUiChanges) {
        _setSystemUiMode(SystemUiMode.immersiveSticky);
      } else {
        _setSystemUiMode(
          SystemUiMode.manual,
          overlays: SystemUiOverlay.values,
        );
      }
    }
    if (widget.isCountingDown != oldWidget.isCountingDown) {
      _showHint = true;
      _scheduleHintFade();
    } else if (widget.hintFadeDuration != oldWidget.hintFadeDuration &&
        _showHint) {
      _scheduleHintFade();
    }
  }

  @override
  void dispose() {
    _hintFadeTimer?.cancel();
    _hintFadeTimer = null;
    if (widget.enableSystemUiChanges) {
      _setSystemUiMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
    }
    super.dispose();
  }

  void _setSystemUiMode(
    SystemUiMode mode, {
    List<SystemUiOverlay>? overlays,
  }) {
    unawaited(
      Future<void>.sync(
        () => SystemChrome.setEnabledSystemUIMode(mode, overlays: overlays),
      ).catchError((Object _) {}),
    );
  }

  void _scheduleHintFade() {
    _hintFadeTimer?.cancel();
    _hintFadeTimer = null;
    if (widget.hintFadeDuration <= Duration.zero) {
      _showHint = false;
      return;
    }
    _hintFadeTimer = Timer(widget.hintFadeDuration, () {
      if (!mounted) return;
      setState(() => _showHint = false);
    });
  }

  void _triggerHaptic(Future<void> Function() fallback) {
    final callback = widget.onHapticPulse ?? fallback;
    unawaited(
      Future<void>.sync(callback).catchError((Object _) {}),
    );
  }

  void _handleDoubleTap() {
    if (widget.isCountingDown) return;
    _triggerHaptic(HapticFeedback.mediumImpact);
    widget.onArm();
  }

  void _handleLongPress() {
    _triggerHaptic(HapticFeedback.heavyImpact);
    _cancelAndExit();
  }

  void _cancelAndExit() {
    if (widget.isCountingDown) {
      widget.onCancel();
    }
    widget.onExit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hintText = widget.isCountingDown
        ? (l10n?.stealthBlackoutArmedHint ?? 'Armed · Long-press to cancel')
        : (l10n?.stealthBlackoutHint ??
            'Double-tap to arm · Long-press to exit');
    final armActionLabel =
        l10n?.stealthBlackoutArmAction ?? 'Arm simulated call';
    final exitActionLabel =
        l10n?.stealthBlackoutExitAction ?? 'Exit stealth mode';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _cancelAndExit();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _blackoutOverlayStyle,
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): _handleLongPress,
            const SingleActivator(LogicalKeyboardKey.enter): _handleDoubleTap,
            const SingleActivator(LogicalKeyboardKey.space): _handleDoubleTap,
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              backgroundColor: StealthBlackoutScreen.backgroundColor,
              body: Semantics(
                container: true,
                explicitChildNodes: true,
                onLongPress: _handleLongPress,
                onLongPressHint: exitActionLabel,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onDoubleTap: _handleDoubleTap,
                      onLongPress: _handleLongPress,
                      child: ColoredBox(
                        color: StealthBlackoutScreen.backgroundColor,
                        child: SafeArea(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 24,
                              ),
                              child: AnimatedOpacity(
                                opacity: _showHint ? 1.0 : 0.0,
                                duration: _hintFadeAnimationDuration,
                                curve: Curves.easeOut,
                                alwaysIncludeSemantics: true,
                                child: IgnorePointer(
                                  child: Text(
                                    hintText,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: _hintColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: SafeArea(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!widget.isCountingDown)
                              Semantics(
                                container: true,
                                button: true,
                                label: armActionLabel,
                                onTap: _handleDoubleTap,
                                child: const SizedBox(width: 48, height: 48),
                              ),
                            Semantics(
                              container: true,
                              button: true,
                              label: exitActionLabel,
                              onTap: _handleLongPress,
                              child: const SizedBox(width: 48, height: 48),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
