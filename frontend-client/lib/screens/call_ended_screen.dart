import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

const _background = Color(0xFF0A0D0C);
const _muted = Color(0xFF9AA1A8);
const _green = Color(0xFF86D78E);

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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        onReturnToSetup();
      },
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
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
                    child: Column(
                      children: [
                        const Spacer(),
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          color: _green,
                          size: 52,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n?.callEndedTitle ?? 'Call ended',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n?.callEndedSubtitle ?? 'Your call has ended.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 17),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '$callerName  ·  ${durationText ?? _formatDuration(durationSeconds)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 15),
                        ),
                        const SizedBox(height: 24),
                        const Spacer(flex: 2),
                        Semantics(
                          label:
                              l10n?.callEndedReturnButton ?? 'RETURN TO SETUP',
                          button: true,
                          excludeSemantics: true,
                          onTap: onReturnToSetup,
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: onReturnToSetup,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(58),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                foregroundColor: Colors.white,
                                backgroundColor: const Color(0xFF24292D),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                l10n?.callEndedReturnButton ??
                                    'RETURN TO SETUP',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n?.callEndedReady ?? 'Ready for another call.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _muted, fontSize: 14),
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
    );
  }
}
