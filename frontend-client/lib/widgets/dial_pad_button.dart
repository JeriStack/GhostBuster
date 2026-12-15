import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Reusable circular dial pad keypad-button widget with localized semantics.
class DialPadButton extends StatelessWidget {
  final String digit;
  final String? subtext;
  final VoidCallback? onTap;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;
  final String? semanticsLabel;

  const DialPadButton({
    super.key,
    required this.digit,
    this.subtext,
    this.onTap,
    this.size = 72.0,
    this.backgroundColor = const Color(0x33FFFFFF),
    this.foregroundColor = Colors.white,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final effectiveSemantics =
        semanticsLabel ?? l10n?.semanticsDialDigit(digit) ?? 'Dial $digit';

    return Semantics(
      button: true,
      label: effectiveSemantics,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: backgroundColor,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white24,
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.all(size * 0.1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        digit,
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: 28,
                          fontWeight: FontWeight.w400,
                          height: 1.1,
                        ),
                      ),
                      if (subtext != null && subtext!.isNotEmpty)
                        Text(
                          subtext!,
                          style: TextStyle(
                            color: foregroundColor.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
