import 'dart:io';

import 'package:flutter/material.dart';

import '../models/call_state.dart';

const callScreenBackground = Color(0xFF0A0D11);
const callScreenSurface = Color(0x1FFFFFFF);
const callScreenBorder = Color(0x1FFFFFFF);
const callScreenMuted = Color(0xFFB4BCC7);
const callScreenGreen = Color(0xFF1E8E3E);
const callScreenAnswerGreen = Color(0xFF1E8E3E);
const callScreenRed = Color(0xFFEA4335);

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
    backgroundColor: Color(0xFF0A0D11),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF12161C),
        Color(0xFF0A0D11),
        Color(0xFF060709),
      ],
    ),
    surfaceColor: Color(0x1FFFFFFF),
    borderColor: Color(0x1FFFFFFF),
    mutedColor: Color(0xFFB4BCC7),
    accentGreen: Color(0xFF1E8E3E),
    answerButtonFill: Color(0xFF1E8E3E),
    answerButtonForeground: Colors.white,
    accentRed: Color(0xFFEA4335),
    controlFill: Color(0x1FFFFFFF),
    controlSelectedFill: Color(0xFFF4F6F8),
    controlSelectedForeground: Color(0xFF0B0D0F),
    controlBorder: Color(0x1FFFFFFF),
    keypadSurface: Colors.transparent,
    keypadBorder: Colors.transparent,
    keypadKeyFill: Color(0x1AFFFFFF),
    keypadRadius: 24,
    scriptCardRadius: 16,
    avatarDefaultFill: Color(0xFF232830),
    avatarDefaultBorder: Color(0x1AFFFFFF),
  );

  static const android = CallSkinStyle(
    id: CallScreenSkin.android,
    backgroundColor: Color(0xFF0A0D11),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF12161C),
        Color(0xFF0A0D11),
        Color(0xFF060709),
      ],
    ),
    surfaceColor: Color(0x1FFFFFFF),
    borderColor: Color(0x1FFFFFFF),
    mutedColor: Color(0xFFB4BCC7),
    accentGreen: Color(0xFF1E8E3E),
    answerButtonFill: Color(0xFF1E8E3E),
    answerButtonForeground: Colors.white,
    accentRed: Color(0xFFEA4335),
    controlFill: Color(0x1FFFFFFF),
    controlSelectedFill: Color(0xFFF4F6F8),
    controlSelectedForeground: Color(0xFF0B0D0F),
    controlBorder: Color(0x1FFFFFFF),
    keypadSurface: Colors.transparent,
    keypadBorder: Colors.transparent,
    keypadKeyFill: Color(0x1AFFFFFF),
    keypadRadius: 24,
    scriptCardRadius: 16,
    avatarDefaultFill: Color(0xFF232830),
    avatarDefaultBorder: Color(0x1AFFFFFF),
  );

  static const ios = CallSkinStyle(
    id: CallScreenSkin.ios,
    backgroundColor: Color(0xFF101216),
    backgroundGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF1B1E24),
        Color(0xFF101216),
        Color(0xFF08090B),
      ],
    ),
    surfaceColor: Color(0x1FFFFFFF),
    borderColor: Color(0x1FFFFFFF),
    mutedColor: Color(0xFFB4BCC7),
    accentGreen: Color(0xFF1E8E3E),
    answerButtonFill: Color(0xFF1E8E3E),
    answerButtonForeground: Colors.white,
    accentRed: Color(0xFFEA4335),
    controlFill: Color(0x1FFFFFFF),
    controlSelectedFill: Color(0xFFF4F6F8),
    controlSelectedForeground: Color(0xFF0B0D0F),
    controlBorder: Color(0x1FFFFFFF),
    keypadSurface: Colors.transparent,
    keypadBorder: Colors.transparent,
    keypadKeyFill: Color(0x1AFFFFFF),
    keypadRadius: 24,
    scriptCardRadius: 16,
    avatarDefaultFill: Color(0xFF2A2E37),
    avatarDefaultBorder: Color(0x1AFFFFFF),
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
    this.imagePath,
    this.badge,
    this.defaultFillColor = const Color(0xFF232830),
    this.borderColor,
    this.showHalo = false,
  });

  final double diameter;
  final int? colorValue;
  final String? imagePath;
  final String? badge;
  final Color defaultFillColor;
  final Color? borderColor;

  /// Retained for backward API compatibility; decorative neon halos are
  /// suppressed to keep call avatars realistic and matte.
  final bool showHalo;

  @override
  Widget build(BuildContext context) {
    final fillColor =
        colorValue != null ? Color(colorValue!) : defaultFillColor;
    final effectiveBorder = borderColor ?? const Color(0x1AFFFFFF);
    final trimmedBadge = badge?.trim();
    final hasBadge = trimmedBadge != null && trimmedBadge.isNotEmpty;
    final trimmedImagePath = imagePath?.trim();
    final hasImage = trimmedImagePath != null && trimmedImagePath.isNotEmpty;

    return ExcludeSemantics(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: fillColor,
          shape: BoxShape.circle,
          border: Border.all(
            color: effectiveBorder,
            width: 1,
          ),
        ),
        child: hasImage
            ? ClipOval(
                child: Image.file(
                  File(trimmedImagePath),
                  width: diameter,
                  height: diameter,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildInitials(
                    trimmedBadge,
                    hasBadge,
                    diameter,
                  ),
                ),
              )
            : _buildInitials(trimmedBadge, hasBadge, diameter),
      ),
    );
  }

  Widget _buildInitials(String? trimmedBadge, bool hasBadge, double diameter) {
    return hasBadge
        ? Padding(
            padding: EdgeInsets.all(diameter * 0.16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                trimmedBadge!,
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
    this.surfaceColor = const Color(0x1FFFFFFF),
    this.selectedColor = const Color(0xFFF4F6F8),
    this.selectedForegroundColor = const Color(0xFF0B0D0F),
    this.borderColor = const Color(0x1FFFFFFF),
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
    final tileWidth = textScale > 1.35 ? 104.0 : 76.0;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final circleSize = constraints.maxWidth.isFinite
                ? constraints.maxWidth.clamp(0.0, 64.0)
                : 64.0;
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
                size: 26,
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: textScale > 1.35 ? 2 : 1,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      toggled: isSelected,
      label: semanticsLabel ?? label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ExcludeSemantics(
            child: expand
                ? content
                : SizedBox(
                    width: tileWidth,
                    child: content,
                  ),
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
