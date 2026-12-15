import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../widgets/call_screen_components.dart';
import '../widgets/slide_button.dart';

/// Screen simulating a hyper-realistic incoming phone call across selectable
/// visual skins (`ghostbuster`, `android`, `ios`).
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({
    super.key,
    required this.onAnswer,
    required this.onDecline,
    this.callerName = 'Riley Morgan',
    this.callerNumber,
    this.callSkinId = CallScreenSkin.defaultId,
    this.avatarColorValue,
    this.avatarBadge,
  });

  final VoidCallback onAnswer;
  final VoidCallback onDecline;
  final String callerName;

  /// Optional caller number shown under the name, as real call screens do.
  final String? callerNumber;

  /// Visual skin identifier (`ghostbuster`, `android`, or `ios`).
  final String callSkinId;

  /// Optional ARGB color value tinting the caller avatar.
  final int? avatarColorValue;

  /// Optional badge/initials displayed inside the caller avatar.
  final String? avatarBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = CallSkinStyle.of(callSkinId);

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: ValueKey<String>('incoming_call_skin_${style.id}'),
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
                return switch (style.id) {
                  CallScreenSkin.android => _buildAndroidSkin(
                      context: context,
                      constraints: constraints,
                      l10n: l10n,
                      style: style,
                    ),
                  CallScreenSkin.ios => _buildIosSkin(
                      context: context,
                      constraints: constraints,
                      l10n: l10n,
                      style: style,
                    ),
                  _ => _buildGhostBusterSkin(
                      context: context,
                      constraints: constraints,
                      l10n: l10n,
                      style: style,
                    ),
                };
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGhostBusterSkin({
    required BuildContext context,
    required BoxConstraints constraints,
    required AppLocalizations? l10n,
    required CallSkinStyle style,
  }) {
    final sliderWidth =
        (constraints.maxWidth - 48).clamp(220.0, 440.0).toDouble();
    final avatarDiameter =
        (constraints.maxWidth * 0.42).clamp(150.0, 250.0).toDouble();
    final minHeight = (constraints.maxHeight - 58).clamp(0.0, double.infinity);
    final answerSemantics = l10n?.semanticsAnswerCall ?? 'Answer call';
    final declineSemantics = l10n?.semanticsDeclineCall ?? 'Decline call';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 30),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(height: 12),
            Column(
              children: [
                CallAvatar(
                  diameter: avatarDiameter,
                  colorValue: avatarColorValue,
                  badge: avatarBadge,
                  defaultFillColor: style.avatarDefaultFill,
                  borderColor: style.avatarDefaultBorder,
                ),
                const SizedBox(height: 34),
                Text(
                  callerName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (callerNumber != null && callerNumber!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    callerNumber!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: style.mutedColor,
                      fontSize: 17,
                    ),
                  ),
                ],
                SizedBox(
                  height: callerNumber != null && callerNumber!.isNotEmpty
                      ? 64
                      : 96,
                ),
                Text(
                  l10n?.incomingCallTitle ?? 'Incoming call...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: style.mutedColor,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            Column(
              children: [
                SlideButton(
                  label: l10n?.slideToAnswer.toUpperCase() ?? 'SLIDE TO ANSWER',
                  semanticsLabel: answerSemantics,
                  onSlideComplete: onAnswer,
                  width: sliderWidth,
                  height: 76,
                  backgroundColor: style.surfaceColor,
                  sliderColor: style.answerButtonFill,
                  iconColor: style.answerButtonForeground,
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: answerSemantics,
                  button: true,
                  excludeSemantics: true,
                  onTap: onAnswer,
                  child: TextButton.icon(
                    onPressed: onAnswer,
                    icon: Icon(
                      Icons.call_rounded,
                      color: style.accentGreen,
                      size: 20,
                    ),
                    label: Text(
                      l10n?.tapToAnswer ?? 'TAP TO ANSWER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.accentGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Semantics(
              label: declineSemantics,
              button: true,
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 84,
                    child: Material(
                      color: style.accentRed,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onDecline,
                        child: const Icon(
                          Icons.call_end_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: Text(
                      l10n?.decline.toUpperCase() ?? 'DECLINE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.mutedColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildAndroidSkin({
    required BuildContext context,
    required BoxConstraints constraints,
    required AppLocalizations? l10n,
    required CallSkinStyle style,
  }) {
    final maxContentWidth =
        (constraints.maxWidth - 48).clamp(220.0, 440.0).toDouble();
    final sliderWidth = maxContentWidth;
    final avatarDiameter =
        (constraints.maxWidth * 0.36).clamp(112.0, 172.0).toDouble();
    final minHeight = (constraints.maxHeight - 56).clamp(0.0, double.infinity);
    final answerSemantics = l10n?.semanticsAnswerCall ?? 'Answer call';
    final declineSemantics = l10n?.semanticsDeclineCall ?? 'Decline call';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
            maxWidth: 480,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: style.surfaceColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: style.borderColor),
                    ),
                    child: Text(
                      l10n?.incomingCallTitle ?? 'Incoming call...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.mutedColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  CallAvatar(
                    diameter: avatarDiameter,
                    colorValue: avatarColorValue,
                    badge: avatarBadge,
                    defaultFillColor: style.avatarDefaultFill,
                    borderColor: style.avatarDefaultBorder,
                    showHalo: true,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    callerName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (callerNumber != null && callerNumber!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      callerNumber!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.mutedColor,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 36),
              Column(
                children: [
                  SlideButton(
                    label:
                        l10n?.slideToAnswer.toUpperCase() ?? 'SLIDE TO ANSWER',
                    semanticsLabel: answerSemantics,
                    onSlideComplete: onAnswer,
                    width: sliderWidth,
                    height: 68,
                    backgroundColor: style.surfaceColor,
                    sliderColor: style.answerButtonFill,
                    iconColor: style.answerButtonForeground,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 12,
                    children: [
                      _AndroidPillActionButton(
                        icon: Icons.call_end_rounded,
                        label: l10n?.decline ?? 'Decline',
                        semanticsLabel: declineSemantics,
                        backgroundColor: style.accentRed,
                        foregroundColor: Colors.white,
                        maxWidth: maxContentWidth,
                        onTap: onDecline,
                      ),
                      _AndroidPillActionButton(
                        icon: Icons.call_rounded,
                        label: answerSemantics,
                        semanticsLabel: answerSemantics,
                        backgroundColor: style.answerButtonFill,
                        foregroundColor: style.answerButtonForeground,
                        maxWidth: maxContentWidth,
                        onTap: onAnswer,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIosSkin({
    required BuildContext context,
    required BoxConstraints constraints,
    required AppLocalizations? l10n,
    required CallSkinStyle style,
  }) {
    final maxContentWidth =
        (constraints.maxWidth - 48).clamp(220.0, 440.0).toDouble();
    final sliderWidth = maxContentWidth;
    final minHeight = (constraints.maxHeight - 56).clamp(0.0, double.infinity);
    final answerSemantics = l10n?.semanticsAnswerCall ?? 'Answer call';
    final declineSemantics = l10n?.semanticsDeclineCall ?? 'Decline call';
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final actionMaxWidth = textScale > 1.35
        ? maxContentWidth
        : (maxContentWidth * 0.46).clamp(112.0, 180.0).toDouble();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
            maxWidth: 480,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  const SizedBox(height: 12),
                  CallAvatar(
                    diameter: 76,
                    colorValue: avatarColorValue,
                    badge: avatarBadge,
                    defaultFillColor: style.avatarDefaultFill,
                    borderColor: style.avatarDefaultBorder,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    callerName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (callerNumber != null && callerNumber!.isNotEmpty)
                    Text(
                      callerNumber!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.mutedColor,
                        fontSize: 17,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    l10n?.incomingCallTitle ?? 'Incoming call...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: style.mutedColor,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 44),
              Column(
                children: [
                  SlideButton(
                    label:
                        l10n?.slideToAnswer.toUpperCase() ?? 'SLIDE TO ANSWER',
                    semanticsLabel: answerSemantics,
                    onSlideComplete: onAnswer,
                    width: sliderWidth,
                    height: 68,
                    backgroundColor: style.surfaceColor,
                    sliderColor: style.answerButtonFill,
                    iconColor: style.answerButtonForeground,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 40,
                    runSpacing: 18,
                    children: [
                      _IosCircleActionButton(
                        icon: Icons.call_end_rounded,
                        label: l10n?.decline ?? 'Decline',
                        semanticsLabel: declineSemantics,
                        color: style.accentRed,
                        maxWidth: actionMaxWidth,
                        onTap: onDecline,
                      ),
                      _IosCircleActionButton(
                        icon: Icons.call_rounded,
                        label: answerSemantics,
                        semanticsLabel: answerSemantics,
                        color: style.answerButtonFill,
                        foregroundColor: style.answerButtonForeground,
                        maxWidth: actionMaxWidth,
                        onTap: onAnswer,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AndroidPillActionButton extends StatelessWidget {
  const _AndroidPillActionButton({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.maxWidth,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final Color backgroundColor;
  final Color foregroundColor;
  final double maxWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 120,
          maxWidth: maxWidth,
          minHeight: 56,
        ),
        child: Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(999),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: foregroundColor, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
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

class _IosCircleActionButton extends StatelessWidget {
  const _IosCircleActionButton({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.color,
    required this.maxWidth,
    required this.onTap,
    this.foregroundColor = Colors.white,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final Color color;
  final Color foregroundColor;
  final double maxWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 76,
              child: Material(
                color: color,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: Icon(
                    icon,
                    color: foregroundColor,
                    size: 32,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: Text(
                label,
                textAlign: TextAlign.center,
                softWrap: true,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
