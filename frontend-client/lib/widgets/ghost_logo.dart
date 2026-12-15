import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Decorative ghost mark drawn with a [CustomPainter] (Material has no ghost
/// icon). Static on purpose: no animation, so it never blocks pumpAndSettle.
///
/// Colors follow the current [GhostPalette] (light or dark theme) unless
/// overridden.
class GhostLogo extends StatelessWidget {
  const GhostLogo({
    super.key,
    this.width = 72,
    this.color,
    this.eyeColor,
    this.glowColor,
  });

  final double width;

  /// Body color. Defaults to the palette accent.
  final Color? color;

  /// Eyes and mouth. Defaults to a color that contrasts with the body.
  final Color? eyeColor;

  /// Deprecated glow parameter retained for constructor compatibility; unused
  /// in the flat geometric Quiet Utility mark.
  final Color? glowColor;

  @override
  Widget build(BuildContext context) {
    final palette = GhostPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * 1.15,
        child: CustomPaint(
          painter: _GhostPainter(
            color: color ?? palette.accent,
            eyeColor: eyeColor ?? (isDark ? palette.background : Colors.white),
          ),
        ),
      ),
    );
  }
}

class _GhostPainter extends CustomPainter {
  _GhostPainter({
    required this.color,
    required this.eyeColor,
  });

  final Color color;
  final Color eyeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2;
    final baseY = h * 0.84;
    final bump = w / 3;

    // Body: rounded head, straight sides, three scalloped hem bumps.
    final body = Path()
      ..moveTo(0, r)
      ..arcTo(Rect.fromLTWH(0, 0, w, w), 3.141592653589793, 3.141592653589793,
          false)
      ..lineTo(w, baseY);
    for (var i = 0; i < 3; i++) {
      final startX = w - i * bump;
      body.quadraticBezierTo(startX - bump / 2, h * 1.12, startX - bump, baseY);
    }
    body.close();

    // Flat solid body fill.
    canvas.drawPath(
      body,
      Paint()..color = color,
    );

    // Eyes and mouth.
    final face = Paint()..color = eyeColor;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.34, w * 0.46),
          width: w * 0.13,
          height: w * 0.19),
      face,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.66, w * 0.46),
          width: w * 0.13,
          height: w * 0.19),
      face,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, w * 0.68), width: w * 0.11, height: w * 0.15),
      face,
    );
  }

  @override
  bool shouldRepaint(_GhostPainter old) =>
      old.color != color || old.eyeColor != eyeColor;
}
