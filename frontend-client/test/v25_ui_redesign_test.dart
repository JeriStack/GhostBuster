import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/services/device_services.dart';
import 'package:frontend_client/theme/app_theme.dart';
import 'package:frontend_client/widgets/ghost_logo.dart';

import 'helpers/audio_fakes.dart';

class _NoOpScreenWake implements ScreenWakeController {
  @override
  Future<void> setKeepScreenOn(bool keepOn) async {}
}

class _NoOpVibration implements RingVibrationController {
  @override
  void startRingingVibration() {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

Future<bool> _allAssetsPresent(String _) async => true;

Future<bool> _allFilesPresent(String _) async => true;

void main() {
  group('Quiet Utility Theme & GhostPalette', () {
    test('GhostPalette.dark exposes exact Matte Obsidian tokens', () {
      const p = GhostPalette.dark;
      expect(p.background, const Color(0xFF0B0D0F));
      expect(p.surface, const Color(0xFF15181B));
      expect(p.surfaceRaised, const Color(0xFF1D2126));
      expect(p.field, const Color(0xFF1B1F24));
      expect(p.border, const Color(0xFF262B31));
      expect(p.accent, const Color(0xFF34C759));
      expect(p.onAccent, const Color(0xFF061A0C));
      expect(p.textPrimary, const Color(0xFFF4F6F8));
      expect(p.muted, const Color(0xFF9099A3));
      expect(p.subtle, const Color(0xFF6B747E));
      expect(p.hint, const Color(0xFF6B747E));
      expect(p.selectedFill, const Color(0xFF1A2E20));
      expect(p.avatarFill, const Color(0xFF20262C));
      expect(p.avatarIcon, const Color(0xFFD4DCE4));
      expect(p.warning, const Color(0xFFE5A038));
      expect(p.warningSurface, const Color(0xFF261E12));
      expect(p.warningText, const Color(0xFFF5DCB0));
      expect(p.danger, const Color(0xFFEA4335));
      expect(p.amber, const Color(0xFFF5B041));
      expect(p.logoGlow, Colors.transparent);
    });

    test('GhostPalette.light exposes exact Crisp Paper tokens', () {
      const p = GhostPalette.light;
      expect(p.background, const Color(0xFFF3F4F6));
      expect(p.surface, const Color(0xFFFFFFFF));
      expect(p.surfaceRaised, const Color(0xFFEAEDF0));
      expect(p.field, const Color(0xFFF7F8FA));
      expect(p.border, const Color(0xFFDFE3E8));
      expect(p.accent, const Color(0xFF1B7F42));
      expect(p.onAccent, Colors.white);
      expect(p.textPrimary, const Color(0xFF111418));
      expect(p.muted, const Color(0xFF555F6B));
      expect(p.subtle, const Color(0xFF687380));
      expect(p.hint, const Color(0xFF76818E));
      expect(p.selectedFill, const Color(0xFFE4F4EA));
      expect(p.avatarFill, const Color(0xFFE7ECEF));
      expect(p.avatarIcon, const Color(0xFF1B7F42));
      expect(p.warning, const Color(0xFF9A5500));
      expect(p.warningSurface, const Color(0xFFFFF4E5));
      expect(p.warningText, const Color(0xFF5E3700));
      expect(p.danger, const Color(0xFFD93025));
      expect(p.amber, const Color(0xFFA66D00));
      expect(p.logoGlow, Colors.transparent);
    });

    test('GhostTheme dark and light match Quiet Utility palette tokens', () {
      final dark = GhostTheme.dark();
      expect(dark.colorScheme.primary, GhostPalette.dark.accent);
      expect(dark.colorScheme.onPrimary, GhostPalette.dark.onAccent);
      expect(dark.colorScheme.surface, GhostPalette.dark.surface);
      expect(dark.colorScheme.error, GhostPalette.dark.danger);
      expect(dark.scaffoldBackgroundColor, GhostPalette.dark.background);

      final light = GhostTheme.light();
      expect(light.colorScheme.primary, GhostPalette.light.accent);
      expect(light.colorScheme.onPrimary, GhostPalette.light.onAccent);
      expect(light.colorScheme.surface, GhostPalette.light.surface);
      expect(light.colorScheme.error, GhostPalette.light.danger);
      expect(light.scaffoldBackgroundColor, GhostPalette.light.background);
    });
  });

  group('Flat GhostLogo', () {
    testWidgets('renders cleanly in dark and light themes with compatible args',
        (tester) async {
      for (final theme in [GhostTheme.dark(), GhostTheme.light()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: Column(
                children: [
                  GhostLogo(),
                  GhostLogo(
                    width: 48,
                    color: Colors.green,
                    eyeColor: Colors.black,
                    glowColor: Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(GhostLogo), findsNWidgets(2));
      }
    });

    test('ghost_logo.dart contains no blur glow or linear gradient shader', () {
      final source = File('lib/widgets/ghost_logo.dart').readAsStringSync();
      expect(source, isNot(contains('MaskFilter.blur')));
      expect(source, isNot(contains('LinearGradient')));
    });
  });

  group('CallSession & CallProvider selectedVoiceScenarioName sync', () {
    test('CallSession stores and clears selectedVoiceScenarioName', () {
      const initial = CallSession();
      expect(initial.selectedVoiceScenarioName, isNull);

      final selected = initial.copyWith(
        selectedVoiceScenarioId: 's1',
        selectedVoiceFilePath: '/tmp/s1.m4a',
        selectedVoiceScenarioName: 'Boss Urgency',
      );
      expect(selected.selectedVoiceScenarioName, 'Boss Urgency');

      final cleared = selected.copyWith(clearSelectedVoice: true);
      expect(cleared.selectedVoiceScenarioId, isNull);
      expect(cleared.selectedVoiceFilePath, isNull);
      expect(cleared.selectedVoiceScenarioName, isNull);
    });

    test('selectRecordedVoice trims name, handles blanks, and clears on switch',
        () {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        screenWake: _NoOpScreenWake(),
        assetProbe: _allAssetsPresent,
        fileExistsProbe: _allFilesPresent,
        vibrationController: _NoOpVibration(),
      );
      addTearDown(provider.dispose);

      var notifications = 0;
      provider.addListener(() => notifications++);

      expect(provider.selectedVoiceScenarioName, isNull);

      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: '  Morning excuse  ',
      );
      expect(provider.selectedVoiceScenarioId, 's1');
      expect(provider.selectedVoiceFilePath, '/tmp/s1.m4a');
      expect(provider.selectedVoiceScenarioName, 'Morning excuse');
      expect(notifications, 1);

      // Re-selecting identical ID, path, and trimmed name is a no-op.
      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: 'Morning excuse',
      );
      expect(notifications, 1);

      // Re-selecting same ID and path with updated name notifies.
      provider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/s1.m4a',
        scenarioName: 'Evening excuse',
      );
      expect(provider.selectedVoiceScenarioName, 'Evening excuse');
      expect(notifications, 2);

      // Switching to another clip without a name clears the previous name.
      provider.selectRecordedVoice(
        scenarioId: 's2',
        filePath: '/tmp/s2.m4a',
      );
      expect(provider.selectedVoiceScenarioId, 's2');
      expect(provider.selectedVoiceScenarioName, isNull);
      expect(notifications, 3);

      // Blank name is normalized to null.
      provider.selectRecordedVoice(
        scenarioId: 's3',
        filePath: '/tmp/s3.m4a',
        scenarioName: '   ',
      );
      expect(provider.selectedVoiceScenarioId, 's3');
      expect(provider.selectedVoiceScenarioName, isNull);
      expect(notifications, 4);

      // Clearing selection clears name as well.
      provider.selectRecordedVoice(
        scenarioId: 's3',
        filePath: '/tmp/s3.m4a',
        scenarioName: 'Clip 3',
      );
      expect(provider.selectedVoiceScenarioName, 'Clip 3');
      provider.clearRecordedVoice();
      expect(provider.selectedVoiceScenarioId, isNull);
      expect(provider.selectedVoiceFilePath, isNull);
      expect(provider.selectedVoiceScenarioName, isNull);
    });

    test('updateRecordedVoiceName enforces ID match, non-blank, and edit state',
        () {
      fakeAsync((async) {
        final provider = CallProvider(
          audioService: RecordingAudioService(),
          screenWake: _NoOpScreenWake(),
          assetProbe: _allAssetsPresent,
          fileExistsProbe: _allFilesPresent,
          vibrationController: _NoOpVibration(),
        );
        addTearDown(provider.dispose);

        provider.selectRecordedVoice(
          scenarioId: 's1',
          filePath: '/tmp/s1.m4a',
          scenarioName: 'Initial Name',
        );
        async.flushMicrotasks();

        var notifications = 0;
        provider.addListener(() => notifications++);

        // Non-matching ID is ignored.
        provider.updateRecordedVoiceName('s2', 'Other Name');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Blank name is ignored.
        provider.updateRecordedVoiceName('s1', '   ');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Unchanged (after trim) name is ignored.
        provider.updateRecordedVoiceName('s1', '  Initial Name  ');
        expect(provider.selectedVoiceScenarioName, 'Initial Name');
        expect(notifications, 0);

        // Matching ID and new non-blank name updates and notifies.
        provider.updateRecordedVoiceName('s1', '  Renamed Clip  ');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');
        expect(notifications, 1);

        // Guarded mid-simulation (countdown, ringing, active).
        provider.startCountdown(delaySeconds: 10);
        provider.updateRecordedVoiceName('s1', 'During Countdown');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        async.elapse(const Duration(seconds: 10));
        expect(provider.state, CallLifecycleState.ringing);
        provider.updateRecordedVoiceName('s1', 'During Ringing');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        provider.answerCall();
        expect(provider.state, CallLifecycleState.active);
        provider.updateRecordedVoiceName('s1', 'During Active');
        expect(provider.selectedVoiceScenarioName, 'Renamed Clip');

        provider.endCall();
      });
    });
  });

  group('Quiet Utility ARB keys & AppLocalizations', () {
    test('ARB files have 192 keys at 100% parity', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final tlMap = jsonDecode(File('lib/l10n/app_tl.arb').readAsStringSync())
          as Map<String, dynamic>;
      final cebMap = jsonDecode(File('lib/l10n/app_ceb.arb').readAsStringSync())
          as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final tlKeys = tlMap.keys.where((k) => !k.startsWith('@')).toSet();
      final cebKeys = cebMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(enKeys.length, 192);
      expect(tlKeys, equals(enKeys));
      expect(cebKeys, equals(enKeys));
    });

    testWidgets(
        'AppLocalizations exposes answer, activeCallMutedStatus, and updated setupAudioMissingVoice across en, tl, ceb',
        (tester) async {
      final expected = <String, Map<String, String>>{
        'en': {
          'answer': 'Answer',
          'muted': 'Muted',
          'missingVoice':
              'No voice recording selected yet. Record a short clip so you hear a real voice when you answer.',
        },
        'tl': {
          'answer': 'Sagutin',
          'muted': 'Naka-mute',
          'missingVoice':
              'Wala pang napiling voice recording. Mag-record ng maikling clip para may maririnig kang totoong boses pagkasagot mo.',
        },
        'ceb': {
          'answer': 'Tubaga',
          'muted': 'Naka-mute',
          'missingVoice':
              'Wala pay napiling voice recording. Pag-record og mubo nga clip aron naa kay madungog nga tinuod nga tingog inig tubag nimo.',
        },
      };

      for (final entry in expected.entries) {
        late AppLocalizations l10n;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(entry.key),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              FallbackMaterialLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) {
                l10n = AppLocalizations.of(context)!;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(l10n.answer, entry.value['answer']);
        expect(l10n.activeCallMutedStatus, entry.value['muted']);
        expect(l10n.setupAudioMissingVoice, entry.value['missingVoice']);
        expect(
          l10n.setupAudioMissingVoice.toLowerCase(),
          isNot(contains('on-screen script')),
        );
      }
    });
  });
}
