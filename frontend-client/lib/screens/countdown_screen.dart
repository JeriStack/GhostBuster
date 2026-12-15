import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class CountdownScreen extends StatelessWidget {
  const CountdownScreen({
    super.key,
    required this.delaySeconds,
    required this.onCancel,
    required this.onPreviewIncoming,
    this.remainingSeconds,
    this.callerName = 'Riley Morgan',
  });

  final int delaySeconds;
  final VoidCallback onCancel;
  final VoidCallback onPreviewIncoming;
  final int? remainingSeconds;
  final String callerName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = GhostPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveRemaining = remainingSeconds ?? delaySeconds;
    final minutes = (effectiveRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (effectiveRemaining % 60).toString().padLeft(2, '0');
    final formattedTime = '$minutes:$seconds';
    final progress = delaySeconds > 0
        ? (effectiveRemaining / delaySeconds).clamp(0.0, 1.0)
        : 0.5;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        onCancel();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: c.background,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: c.background,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth:
                        (constraints.maxWidth - 48).clamp(0.0, double.infinity),
                    minHeight: (constraints.maxHeight - 48)
                        .clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n?.countdownStandingBy ?? 'Standing by...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.muted,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Center(
                            child: SizedBox.square(
                              dimension: 220,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox.expand(
                                    child: CircularProgressIndicator(
                                      value: progress,
                                      strokeWidth: 3,
                                      strokeCap: StrokeCap.round,
                                      backgroundColor: c.border,
                                      color: c.accent,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            formattedTime,
                                            style: TextStyle(
                                              color: c.textPrimary,
                                              fontSize: 52,
                                              fontWeight: FontWeight.w300,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            l10n?.countdownSilent ??
                                                'SILENT COUNTDOWN',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: c.muted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              letterSpacing: 1.0,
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
                          const SizedBox(height: 28),
                          _CallerPreviewPill(callerName: callerName),
                          const SizedBox(height: 16),
                          Text(
                            l10n?.countdownKeepOpen ??
                                'Keep GhostBuster open. Leaving the app cancels the call.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.muted,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Semantics(
                            label: l10n?.cancelCountdown(effectiveRemaining) ??
                                'Cancel countdown',
                            button: true,
                            excludeSemantics: true,
                            onTap: onCancel,
                            child: OutlinedButton(
                              onPressed: onCancel,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: c.surface,
                                foregroundColor: c.textPrimary,
                                minimumSize: const Size.fromHeight(52),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                side: BorderSide(color: c.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                l10n?.countdownCancelButton ?? 'CANCEL',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            label: l10n?.countdownRingNow ??
                                'Preview incoming call screen',
                            button: true,
                            excludeSemantics: true,
                            onTap: onPreviewIncoming,
                            child: TextButton(
                              onPressed: onPreviewIncoming,
                              style: TextButton.styleFrom(
                                foregroundColor: c.muted,
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              child: Text(
                                l10n?.countdownRingNow ??
                                    'Preview incoming call screen',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.muted,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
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
          ),
        ),
      ),
    );
  }
}

class _CallerPreviewPill extends StatelessWidget {
  const _CallerPreviewPill({this.callerName = 'Riley Morgan'});

  final String callerName;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: c.avatarFill,
            child: Icon(
              Icons.person_rounded,
              color: c.avatarIcon,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  callerName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n?.incomingCallTitle ?? 'Incoming call...',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
