import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';

const _background = Color(0xFF0A0D11);
const _badgeFill = Color(0xFF1A1F26);
const _buttonFill = Color(0xFF1F252D);
const _muted = Color(0xFF9099A3);
const _summaryText = Color(0xFFB4BCC7);

class CallEndedScreen extends StatelessWidget {
  const CallEndedScreen({
    super.key,
    required this.onReturnToSetup,
    this.callerName = 'Riley Morgan',
    this.durationSeconds = 18,
    this.durationText,
  });

  final VoidCallback onReturnToSetup;
  final String callerName;
  final int durationSeconds;
  final String? durationText;

  String _formatDuration(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final formattedDuration = durationText ?? _formatDuration(durationSeconds);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        onReturnToSetup();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: _background,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: _background,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: constraints.maxWidth,
                    minHeight: constraints.maxHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
                          child: Column(
                            children: [
                              const Spacer(),
                              Container(
                                width: 56,
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: _badgeFill,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.call_end_rounded,
                                  color: _muted,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                l10n?.callEndedTitle ?? 'Call ended',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n?.callEndedSubtitle ??
                                    'Your call has ended.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                '$callerName  ·  $formattedDuration',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _summaryText,
                                  fontSize: 15,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Spacer(flex: 2),
                              Semantics(
                                label: l10n?.callEndedReturnButton ??
                                    'RETURN TO SETUP',
                                button: true,
                                excludeSemantics: true,
                                onTap: onReturnToSetup,
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: onReturnToSetup,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(52),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      foregroundColor: Colors.white,
                                      backgroundColor: _buttonFill,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(
                                      l10n?.callEndedReturnButton ??
                                          'RETURN TO SETUP',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                l10n?.callEndedReady ??
                                    'Ready for another call.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 13.5,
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
        ),
      ),
    );
  }
}
