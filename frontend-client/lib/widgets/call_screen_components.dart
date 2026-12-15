import 'package:flutter/material.dart';

import '../models/call_state.dart';

const callScreenBackground = Color(0xFF0A0D0C);
const callScreenSurface = Color(0xFF191D20);
const callScreenBorder = Color(0xFF353B40);
const callScreenMuted = Color(0xFFA7AFB7);
const callScreenGreen = Color(0xFF36CF5A);
const callScreenAnswerGreen = Color(0xFF1E8449);
const callScreenRed = Color(0xFFE8393B);

/// Visual tokens for each supported simulated call screen skin.
@immutable
class CallSkinStyle {
  const CallSkinStyle({
    required this.id,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.mutedColor,
    required this.accentGreen,
    required this.answerButtonFill,
    required this.answerButtonForeground,
    required this.accentRed,
    required this.controlFill,
    required this.controlSelectedFill,
    required this.controlSelectedForeground,
    required this.controlBorder,
    required this.keypadSurface,
    required this.keypadBorder,
    required this.keypadKeyFill,
    required this.keypadRadius,
    required this.scriptCardRadius,
    required this.avatarDefaultFill,
    required this.avatarDefaultBorder,
    this.backgroundGradient,
  });

  final String id;
  final Color backgroundColor;
  final Gradient? backgroundGradient;
  final Color surfaceColor;
  final Color borderColor;
  final Color mutedColor;
  final Color accentGreen;
  final Color answerButtonFill;
  final Color answerButtonForeground;
  final Color accentRed;
  final Color controlFill;
  final Color controlSelectedFill;
  final Color controlSelectedForeground;
  final Color controlBorder;
  final Color keypadSurface;
  final Color keypadBorder;
  final Color keypadKeyFill;
  final double keypadRadius;
  final double scriptCardRadius;
  final Color avatarDefaultFill;
  final Color avatarDefaultBorder;

  static const ghostbuster = CallSkinStyle(
    id: CallScreenSkin.ghostbuster,
    backgroundColor: callScreenBackground,
    surfaceColor: callScreenSurface,
    borderColor: callScreenBorder,
    mutedColor: callScreenMuted,
    accentGreen: callScreenGreen,
    answerButtonFill: callScreenAnswerGreen,
    answerButtonForeground: Colors.white,
    accentRed: callScreenRed,
    controlFill: callScreenSurface,
    controlSelectedFill: Color(0xFFE8EAEC),
    controlSelectedForeground: Colors.black,
    controlBorder: callScreenBorder,
    keypadSurface: callScreenSurface,
    keypadBorder: callScreenBorder,
    keypadKeyFill: Color(0x33FFFFFF),
    keypadRadius: 16,
    scriptCardRadius: 13,
    avatarDefaultFill: Color(0xFF30353B),
    avatarDefaultBorder: Color(0x14FFFFFF),
  );

  static const android = CallSkinStyle(
    id: CallScreenSkin.android,
    backgroundColor: Color(0xFF101521),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF1A2336),
        Color(0xFF101521),
        Color(0xFF0B0F18),
      ],
    ),
    surfaceColor: Color(0xFF1E2738),
    borderColor: Color(0xFF314059),
    mutedColor: Color(0xFFB3C2DC),
    accentGreen: Color(0xFF4AD979),
    answerButtonFill: Color(0xFF4AD979),
    answerButtonForeground: Color(0xFF04210F),
    accentRed: Color(0xFFD9383A),
    controlFill: Color(0xFF232E42),
    controlSelectedFill: Color(0xFFD3E3FD),
    controlSelectedForeground: Color(0xFF041E49),
    controlBorder: Color(0xFF384A69),
    keypadSurface: Color(0xFF1B2434),
    keypadBorder: Color(0xFF314059),
    keypadKeyFill: Color(0xFF253247),
    keypadRadius: 24,
    scriptCardRadius: 20,
    avatarDefaultFill: Color(0xFF2B3B57),
    avatarDefaultBorder: Color(0xFF536E99),
  );

  static const ios = CallSkinStyle(
    id: CallScreenSkin.ios,
    backgroundColor: Color(0xFF14161A),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF272B35),
        Color(0xFF181B21),
        Color(0xFF0F1115),
      ],
    ),
    surfaceColor: Color(0x2BFFFFFF),
    borderColor: Color(0x26FFFFFF),
    mutedColor: Color(0xBFFFFFFF),
    accentGreen: Color(0xFF34C759),
    answerButtonFill: callScreenAnswerGreen,
    answerButtonForeground: Colors.white,
    accentRed: Color(0xFFFF3B30),
    controlFill: Color(0x2BFFFFFF),
    controlSelectedFill: Colors.white,
    controlSelectedForeground: Color(0xFF111317),
    controlBorder: Color(0x1FFFFFFF),
    keypadSurface: Color(0x22FFFFFF),
    keypadBorder: Color(0x24FFFFFF),
    keypadKeyFill: Color(0x2BFFFFFF),
    keypadRadius: 24,
    scriptCardRadius: 18,
    avatarDefaultFill: Color(0x33FFFFFF),
    avatarDefaultBorder: Color(0x2EFFFFFF),
  );

  /// Resolves [skinId] to its [CallSkinStyle], safely falling back to
  /// [ghostbuster] for unknown identifiers.
  static CallSkinStyle of(String skinId) {
    return switch (skinId) {
      CallScreenSkin.android => android,
      CallScreenSkin.ios => ios,
      _ => ghostbuster,
    };
  }
}

class CallAvatar extends StatelessWidget {
  const CallAvatar({
    super.key,
    this.diameter = 180,
    this.colorValue,
    this.badge,
    this.defaultFillColor = const Color(0xFF30353B),
    this.borderColor,
    this.showHalo = false,
  });

  final double diameter;
  final int? colorValue;
  final String? badge;
  final Color defaultFillColor;
  final Color? borderColor;
  final bool showHalo;

  @override
  Widget build(BuildContext context) {
    final fillColor =
        colorValue != null ? Color(colorValue!) : defaultFillColor;
    final effectiveBorder = borderColor ?? Colors.white.withValues(alpha: 0.08);
    final trimmedBadge = badge?.trim();
    final hasBadge = trimmedBadge != null && trimmedBadge.isNotEmpty;

    return ExcludeSemantics(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: fillColor,
          shape: BoxShape.circle,
          border: Border.all(
            color:
                showHalo ? fillColor.withValues(alpha: 0.65) : effectiveBorder,
            width: showHalo ? 2.5 : 1,
          ),
          boxShadow: showHalo
              ? [
                  BoxShadow(
                    color: fillColor.withValues(alpha: 0.34),
                    blurRadius: 28,
                    spreadRadius: 4,
                  ),
                ]
              : null,
        ),
        child: hasBadge
            ? Padding(
                padding: EdgeInsets.all(diameter * 0.16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    trimmedBadge,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: diameter * 0.36,
                      fontWeight: FontWeight.w600,
                      height: 1.05,
                    ),
                  ),
                ),
              )
            : Icon(
                Icons.person_rounded,
                size: diameter * 0.56,
                color: const Color(0xFFE2E4E6),
              ),
      ),
    );
  }
}

class CallControlButton extends StatelessWidget {
  const CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.semanticsLabel,
    this.surfaceColor = callScreenSurface,
    this.selectedColor = const Color(0xFFE8EAEC),
    this.selectedForegroundColor = Colors.black,
    this.borderColor = callScreenBorder,
    this.expand = false,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final String? semanticsLabel;
  final Color surfaceColor;
  final Color selectedColor;
  final Color selectedForegroundColor;
  final Color borderColor;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final tileWidth = textScale > 1.35 ? 96.0 : 76.0;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final circleSize = constraints.maxWidth.isFinite
                ? constraints.maxWidth.clamp(0.0, 66.0)
                : 66.0;
            return Container(
              width: circleSize,
              height: circleSize,
              decoration: BoxDecoration(
                color: isSelected ? selectedColor : surfaceColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor),
              ),
              child: Icon(
                icon,
                color: isSelected ? selectedForegroundColor : Colors.white,
                size: 28,
              ),
            );
          },
        ),
        const SizedBox(height: 9),
        Text(
          label,
          maxLines: textScale > 1.35 ? 2 : 1,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    );

    return Semantics(
      button: true,
      toggled: isSelected,
      label: semanticsLabel ?? label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: ExcludeSemantics(
          child: expand
              ? content
              : SizedBox(
                  width: tileWidth,
                  child: content,
                ),
        ),
      ),
    );
  }
}

class EmergencyScriptCard extends StatelessWidget {
  const EmergencyScriptCard({
    super.key,
    required this.script,
    this.title = 'EMERGENCY SCRIPT',
    this.surfaceColor = callScreenSurface,
    this.borderColor = callScreenBorder,
    this.titleColor = callScreenMuted,
    this.borderRadius = 13,
  });

  final String script;
  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final Color titleColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: titleColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.mode_comment_rounded,
                color: Colors.white70,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '“$script”',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
