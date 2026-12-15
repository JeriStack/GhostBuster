import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../widgets/call_screen_components.dart';

/// Screen simulating a hyper-realistic native incoming phone call, adapting
/// subtly between Android (Google Phone / Material 3 dark) and iOS (CallKit
/// matte charcoal) styling.
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({
    super.key,
    required this.onAnswer,
    required this.onDecline,
    this.callerName = 'Riley Morgan',
    this.callerNumber,
    this.callSkinId = CallScreenSkin.defaultId,
    this.avatarColorValue,
    this.avatarImagePath,
    this.avatarBadge,
  });

  final VoidCallback onAnswer;
  final VoidCallback onDecline;
  final String callerName;

  /// Optional caller number shown under the name, as real call screens do.
  final String? callerNumber;

  /// Visual skin identifier retained for backward compatibility.
  final String callSkinId;

  /// Optional ARGB color value tinting the caller avatar.
  final int? avatarColorValue;

  /// Optional locally stored caller photo shown in the avatar.
  final String? avatarImagePath;

  /// Optional badge/initials displayed inside the caller avatar.
  final String? avatarBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final resolvedSkin = CallSkinStyle.of(callSkinId);
    final isIosPlatform = defaultTargetPlatform == TargetPlatform.iOS;
    final style = isIosPlatform ? CallSkinStyle.ios : CallSkinStyle.android;

    final answerSemantics = l10n?.semanticsAnswerCall ?? 'Answer call';
    final declineSemantics = l10n?.semanticsDeclineCall ?? 'Decline call';
    final trimmedNumber = callerNumber?.trim();
    final hasNumber = trimmedNumber != null && trimmedNumber.isNotEmpty;

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: ValueKey<String>('incoming_call_skin_${resolvedSkin.id}'),
        backgroundColor: style.backgroundColor,
        body: DecoratedBox(
          decoration: BoxDecoration(
            color:
                style.backgroundGradient == null ? style.backgroundColor : null,
            gradient: style.backgroundGradient,
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final avatarDiameter =
                    (constraints.maxWidth * 0.28).clamp(88.0, 116.0).toDouble();
                final minHeight =
                    (constraints.maxHeight - 64).clamp(0.0, double.infinity);

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: minHeight,
                        maxWidth: 440,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                              top: isIosPlatform ? 12 : 20,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l10n?.incomingCallTitle ?? 'Incoming call...',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFFAEB6C2),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  callerName,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.4,
                                    height: 1.15,
                                  ),
                                ),
                                if (hasNumber) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    trimmedNumber,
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
                                ],
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: CallAvatar(
                              diameter: avatarDiameter,
                              colorValue: avatarColorValue,
                              imagePath: avatarImagePath,
                              badge: avatarBadge,
                              defaultFillColor: style.avatarDefaultFill,
                              borderColor: style.avatarDefaultBorder,
                              showHalo: false,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 340),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _IncomingCallActionButton(
                                      icon: Icons.call_end_rounded,
                                      label: l10n?.decline ?? 'Decline',
                                      semanticsLabel: declineSemantics,
                                      color: style.accentRed,
                                      onTap: onDecline,
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  Expanded(
                                    child: _IncomingCallActionButton(
                                      icon: Icons.call_rounded,
                                      label: l10n?.answer ?? 'Answer',
                                      semanticsLabel: answerSemantics,
                                      color: style.answerButtonFill,
                                      onTap: onAnswer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
    );
  }
}

class _IncomingCallActionButton extends StatelessWidget {
  const _IncomingCallActionButton({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 68,
            child: Material(
              color: color,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
