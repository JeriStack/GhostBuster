import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../providers/call_provider.dart';
import '../theme/app_theme.dart';
import 'active_call_ui.dart';
import 'call_ended_screen.dart';
import 'countdown_screen.dart';
import 'incoming_call_ui.dart';
import 'stealth_blackout_screen.dart';
import 'stealth_trigger.dart';

enum _PreviewPage { setup, countdown, incoming, active, ended }

/// Host widget that binds screen transitions to the centralized [CallProvider] state machine,
/// while maintaining backward-compatible manual preview callbacks for test harnesses.
class ScreenPreviewHost extends StatefulWidget {
  const ScreenPreviewHost({super.key});

  @override
  State<ScreenPreviewHost> createState() => _ScreenPreviewHostState();
}

class _ScreenPreviewHostState extends State<ScreenPreviewHost>
    with WidgetsBindingObserver {
  _PreviewPage _page = _PreviewPage.setup;
  int _selectedDelay = 10;
  String _script = 'Hey, can you call me? I need a reason to step out.';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    try {
      context.read<CallProvider>().handleAppLifecycle(state);
    } catch (_) {
      // Safe fallback if CallProvider is not available in test scope
    }
  }

  @override
  Widget build(BuildContext context) {
    CallProvider? callProvider;
    try {
      callProvider = context.watch<CallProvider>();
    } catch (_) {
      callProvider = null;
    }

    final page = _buildPage(callProvider);
    // The call screens imitate a real phone call, so they stay dark even when
    // the app uses the light theme.
    final isCallScreen = callProvider != null
        ? const {
            CallLifecycleState.ringing,
            CallLifecycleState.active,
            CallLifecycleState.ended,
          }.contains(callProvider.state)
        : const {_PreviewPage.incoming, _PreviewPage.active, _PreviewPage.ended}
            .contains(_page);
    if (!isCallScreen) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final palette = GhostPalette.of(context);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: palette.background,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        ),
        child: page,
      );
    }
    return Theme(
      data: GhostTheme.dark(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Color(0xFF0A0D0C),
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: page,
      ),
    );
  }

  String _localizedCallerName(CallProvider callProvider) {
    final l10n = AppLocalizations.of(context);
    final persona = callProvider.persona;
    return switch (persona.id) {
      'landlord' => l10n?.personaLandlord ?? persona.name,
      'work_boss' => l10n?.personaOffice ?? persona.name,
      _ => persona.name,
    };
  }

  Widget _buildPage(CallProvider? callProvider) {
    // If CallProvider is available, state-machine lifecycle is the single source of truth
    if (callProvider != null) {
      final callerName = _localizedCallerName(callProvider);
      if (callProvider.isStealthBlackout &&
          (callProvider.state == CallLifecycleState.configuration ||
              callProvider.state == CallLifecycleState.countdown)) {
        return StealthBlackoutScreen(
          isCountingDown: callProvider.isCountdownActive,
          remainingSeconds: callProvider.remainingCountdown,
          onArm: () => callProvider.startCountdown(),
          onCancel: () => callProvider.cancelCountdown(),
          onExit: () => callProvider.exitStealthBlackout(),
        );
      }
      return switch (callProvider.state) {
        // StealthTriggerScreen already validates, stores the script and calls
        // startCountdown on the provider; starting it again here was a
        // duplicate (rejected) trigger on every ARM press.
        CallLifecycleState.configuration => StealthTriggerScreen(
            onPreviewCountdown: (delaySeconds, script) {
              _selectedDelay = delaySeconds;
              _script = script;
            },
          ),
        CallLifecycleState.countdown => CountdownScreen(
            delaySeconds: callProvider.delaySeconds,
            remainingSeconds: callProvider.remainingCountdown,
            callerName: callerName,
            onCancel: () => callProvider.cancelCountdown(),
            onPreviewIncoming: () => callProvider.triggerRinging(),
          ),
        CallLifecycleState.ringing => IncomingCallScreen(
            callerName: callerName,
            callerNumber: callProvider.persona.number,
            callSkinId: callProvider.callSkinId,
            avatarColorValue: callProvider.persona.avatarColorValue,
            avatarImagePath: callProvider.persona.avatarImagePath,
            avatarBadge: callProvider.persona.displayInitials,
            onAnswer: () => callProvider.answerCall(),
            onDecline: () => callProvider.declineCall(),
          ),
        // Live flow shows the provider's simulated duration (starts at 00:00);
        // the 00:18 placeholder is only for the provider-less preview below.
        CallLifecycleState.active => ActiveCallScreen(
            script: callProvider.voiceScriptText,
            callerName: callerName,
            durationText: callProvider.formattedElapsedTime,
            isMuted: callProvider.isMuted,
            isSpeakerOn: callProvider.isSpeakerOn,
            isProximityNear: callProvider.isProximityNear,
            callSkinId: callProvider.callSkinId,
            avatarColorValue: callProvider.persona.avatarColorValue,
            avatarImagePath: callProvider.persona.avatarImagePath,
            avatarBadge: callProvider.persona.displayInitials,
            onToggleMute: () => callProvider.toggleMute(),
            onToggleSpeaker: () => callProvider.toggleSpeaker(),
            onDialDigit: callProvider.playDtmfDigit,
            onEndCall: () => callProvider.endCall(),
          ),
        // returnToSetup keeps the user's caller/delay/script/ringtone so the
        // next simulation is one tap away (reset() would discard them).
        CallLifecycleState.ended => CallEndedScreen(
            callerName: callerName,
            durationSeconds: callProvider.activeDurationSeconds,
            durationText: callProvider.formattedElapsedTime,
            onReturnToSetup: () => callProvider.returnToSetup(),
          ),
      };
    }

    // Fallback for standalone/mock harness when provider is absent
    return switch (_page) {
      _PreviewPage.setup => StealthTriggerScreen(
          onPreviewCountdown: (delaySeconds, script) {
            setState(() {
              _selectedDelay = delaySeconds;
              _script = script;
              _page = _PreviewPage.countdown;
            });
          },
        ),
      _PreviewPage.countdown => CountdownScreen(
          delaySeconds: _selectedDelay,
          onCancel: () => _showPage(_PreviewPage.setup),
          onPreviewIncoming: () => _showPage(_PreviewPage.incoming),
        ),
      _PreviewPage.incoming => IncomingCallScreen(
          onAnswer: () => _showPage(_PreviewPage.active),
          onDecline: () => _showPage(_PreviewPage.setup),
        ),
      _PreviewPage.active => ActiveCallScreen(
          script: _script,
          onEndCall: () => _showPage(_PreviewPage.ended),
        ),
      _PreviewPage.ended => CallEndedScreen(
          onReturnToSetup: () => _showPage(_PreviewPage.setup),
        ),
    };
  }

  void _showPage(_PreviewPage page) => setState(() => _page = page);
}
