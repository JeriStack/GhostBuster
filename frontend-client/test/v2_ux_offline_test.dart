import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/main.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/providers/voice_script_manager_controller.dart';
import 'package:frontend_client/screens/call_ended_screen.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/screens/voice_script_manager_screen.dart';
import 'package:frontend_client/services/audio_service.dart';
import 'package:frontend_client/services/voice_scenario_store.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';
import 'helpers/voice_fakes.dart';

Widget _wrapScreen({
  required Widget child,
  CallProvider? provider,
  Locale locale = const Locale('en'),
}) {
  final app = MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      FallbackMaterialLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
  if (provider == null) return app;
  return ChangeNotifierProvider<CallProvider>.value(
    value: provider,
    child: app,
  );
}

VoiceScriptManagerController _makeFakeVoiceController(
  RecordingAudioService audio,
) {
  return VoiceScriptManagerController(
    recorder: FakeVoiceRecorder(),
    store: VoiceScenarioStore(
      backend: InMemoryMetadataBackend(),
      storage: FakeRecordingFileStorage(),
    ),
    audio: audio,
  );
}

void main() {
  group('AudioService.playPreviewAsset', () {
    late List<String> log;
    late FakeAudioPlayer ringtone;
    late FakeAudioPlayer voice;
    late FakeAudioPlayer preview;
    late AudioService service;

    setUp(() {
      log = [];
      ringtone = FakeAudioPlayer('ringtone', log);
      voice = FakeAudioPlayer('voice', log);
      preview = FakeAudioPlayer('preview', log);
      service = AudioService.custom(
        ringtonePlayer: ringtone,
        voicePlayer: voice,
        previewPlayer: preview,
      );
    });

    tearDown(() async {
      preview.stopGate = null;
      preview.releaseModeGate = null;
      await service.dispose();
    });

    test('plays bundled asset on isolated preview player only', () async {
      await service.playPreviewAsset('assets/audio/ringtone_classic.mp3');

      expect(service.isPreviewPlaying, isTrue);
      expect(service.isPlaying, isFalse);
      expect(service.isRingtonePlaying, isFalse);
      expect(service.isVoicePlaying, isFalse);
      expect(service.currentAsset, isNull);
      expect(preview.isPlayingNow, isTrue);
      expect(preview.lastReleaseMode, ReleaseMode.stop);
      expect(preview.lastAssetPath, 'audio/ringtone_classic.mp3');
      expect(log, [
        'preview.stop',
        'preview.setReleaseMode:stop',
        'preview.play:audio/ringtone_classic.mp3',
      ]);

      await service.stopPreview();
      expect(service.isPreviewPlaying, isFalse);
      expect(preview.isPlayingNow, isFalse);
    });

    test('handles missing preview asset safely without throwing', () async {
      preview.playError = Exception('Unable to load asset');

      await expectLater(
        service.playPreviewAsset('assets/audio/missing_ringtone.mp3'),
        completes,
      );
      expect(service.isPreviewPlaying, isFalse);
      expect(service.isPlaying, isFalse);
    });

    test('stopPreview during in-flight playPreviewAsset prevents stale play',
        () async {
      preview.releaseModeGate = Completer<void>();

      final start =
          service.playPreviewAsset('assets/audio/ringtone_telephone.mp3');
      final stop = service.stopPreview();
      preview.releaseModeGate!.complete();
      await Future.wait([start, stop]);

      expect(log.where((e) => e.startsWith('preview.play')), isEmpty);
      expect(service.isPreviewPlaying, isFalse);
    });

    test('superseded playPreviewAsset only plays the newest request', () async {
      preview.stopGate = Completer<void>();

      final first =
          service.playPreviewAsset('assets/audio/ringtone_telephone.mp3');
      final second =
          service.playPreviewAsset('assets/audio/ringtone_modern1.mp3');
      preview.stopGate!.complete();
      await Future.wait([first, second]);

      final plays = log.where((e) => e.startsWith('preview.play')).toList();
      expect(plays, ['preview.play:audio/ringtone_modern1.mp3']);
      expect(service.isPreviewPlaying, isTrue);
    });

    test('works cleanly with hardware disabled', () async {
      final virtual = AudioService.custom(enableHardware: false);
      await virtual.playPreviewAsset('assets/audio/ringtone_ringing.mp3');
      expect(virtual.isPreviewPlaying, isTrue);
      expect(virtual.isPlaying, isFalse);

      await virtual.stopPreview();
      expect(virtual.isPreviewPlaying, isFalse);
      await virtual.dispose();
    });
  });

  group('StealthTriggerScreen ringtone preview', () {
    testWidgets('toggles play/stop and updates tooltip', (tester) async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        assetProbe: (_) async => true,
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: StealthTriggerScreen(audioService: audio),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('ringtone_preview_button'));
      expect(button, findsOneWidget);
      expect(find.byTooltip('Preview ringtone'), findsOneWidget);

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        audio.log,
        ['playPreviewAsset:assets/audio/ringtone_telephone.mp3'],
      );
      expect(find.byTooltip('Stop ringtone preview'), findsOneWidget);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(
        audio.log,
        [
          'playPreviewAsset:assets/audio/ringtone_telephone.mp3',
          'stopPreview',
        ],
      );
      expect(find.byTooltip('Preview ringtone'), findsOneWidget);
    });

    testWidgets('stops preview when changing ringtone, arming, or disposing',
        (tester) async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        assetProbe: (_) async => true,
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: StealthTriggerScreen(audioService: audio),
        ),
      );
      await tester.pumpAndSettle();

      final previewButton = find.byKey(const Key('ringtone_preview_button'));
      await tester.ensureVisible(previewButton);
      await tester.tap(previewButton);
      await tester.pumpAndSettle();
      expect(audio.isPreviewPlaying, isTrue);

      // Changing ringtone stops preview automatically.
      final picker = find.text('Telephone');
      await tester.ensureVisible(picker);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Classic Phone').last);
      await tester.pumpAndSettle();

      expect(audio.count('stopPreview'), 1);
      expect(audio.isPreviewPlaying, isFalse);

      // Starting preview again uses the newly selected ringtone.
      await tester.tap(previewButton);
      await tester.pumpAndSettle();
      expect(
        audio.log.last,
        'playPreviewAsset:assets/audio/ringtone_classic.mp3',
      );

      // Arming countdown stops preview automatically.
      final armButton = find.text('ARM STEALTH MODE');
      await tester.ensureVisible(armButton);
      await tester.tap(armButton);
      await tester.pump();
      expect(provider.state, CallLifecycleState.countdown);
      expect(audio.count('stopPreview'), 2);
      expect(audio.isPreviewPlaying, isFalse);

      provider.cancelCountdown();
      await tester.pumpAndSettle();

      // Starting preview and disposing widget stops preview automatically.
      await tester.ensureVisible(previewButton);
      await tester.tap(previewButton);
      await tester.pumpAndSettle();
      expect(audio.isPreviewPlaying, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(audio.count('stopPreview'), 3);
      expect(audio.isPreviewPlaying, isFalse);
    });

    testWidgets('blocks preview while a call is ringing or active',
        (tester) async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        assetProbe: (_) async => true,
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: StealthTriggerScreen(audioService: audio),
        ),
      );
      await tester.pumpAndSettle();

      provider.triggerRinging();
      await tester.pump();
      audio.log.clear();

      final buttonFinder = find.byKey(const Key('ringtone_preview_button'));
      final iconButton = tester.widget<IconButton>(buttonFinder);
      expect(iconButton.onPressed, isNull);

      await tester.ensureVisible(buttonFinder);
      await tester.tap(buttonFinder);
      await tester.pump();
      expect(audio.count('playPreviewAsset'), 0);

      provider.answerCall();
      await tester.pump();
      expect(
        tester.widget<IconButton>(buttonFinder).onPressed,
        isNull,
      );
      expect(audio.count('playPreviewAsset'), 0);

      provider.endCall();
      await tester.pump();
    });

    testWidgets('selecting a delay preset updates CallProvider immediately',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (_) async => true,
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.delaySeconds, 10);
      final preset30 = find.text('30 sec');
      await tester.ensureVisible(preset30);
      await tester.tap(preset30);
      await tester.pump();

      expect(provider.delaySeconds, 30);
      expect(provider.state, CallLifecycleState.configuration);

      final preset1Min = find.text('1 min');
      await tester.ensureVisible(preset1Min);
      await tester.tap(preset1Min);
      await tester.pump();

      expect(provider.delaySeconds, 60);
      expect(provider.state, CallLifecycleState.configuration);
    });
  });

  group('Actionable missing-voice audio readiness warning', () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    testWidgets(
        'missing voice shows CTA that stops preview and opens Voice Script Manager',
        (tester) async {
      final audio = RecordingAudioService();
      final provider = CallProvider(
        audioService: audio,
        assetProbe: (path) async => !path.contains('peer_'),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: StealthTriggerScreen(
            audioService: audio,
            voiceManagerControllerFactory: () =>
                _makeFakeVoiceController(audio),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final previewButton = find.byKey(const Key('ringtone_preview_button'));
      await tester.ensureVisible(previewButton);
      await tester.tap(previewButton);
      await tester.pumpAndSettle();
      expect(audio.isPreviewPlaying, isTrue);

      final cta = find.byKey(const Key('audio_warning_record_voice_cta'));
      expect(cta, findsOneWidget);
      expect(find.text('Record a voice script'), findsOneWidget);

      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(audio.count('stopPreview'), 1);
      expect(find.byType(VoiceScriptManagerScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(VoiceScriptManagerScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(StealthTriggerScreen), findsOneWidget);
    });

    testWidgets('ringtone-only missing warning does not show voice CTA',
        (tester) async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (path) async => !path.contains('ringtone_'),
      );
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        _wrapScreen(
          provider: provider,
          child: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining("Ringtone audio isn't installed"),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('audio_warning_record_voice_cta')),
        findsNothing,
      );
    });

    for (final code in ['en', 'tl', 'ceb']) {
      testWidgets(
          'setup with actionable warning and ringtone preview fits 320x568 @ 1.5x in $code',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final provider = CallProvider(
          audioService: RecordingAudioService(),
          assetProbe: (_) async => false,
        );
        addTearDown(provider.dispose);
        await tester.pumpWidget(
          _wrapScreen(
            provider: provider,
            locale: Locale(code),
            child: const StealthTriggerScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'overflow in $code');
        expect(
          find.byKey(const Key('ringtone_preview_button')),
          findsOneWidget,
        );
        final cta = find.byKey(const Key('audio_warning_record_voice_cta'));
        expect(cta, findsOneWidget);
        await tester.ensureVisible(cta);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'scroll in $code');
      });
    }
  });

  group('Offline-first script generation & zero-telemetry UI', () {
    test('generateOfflineScript produces localized templates for en/tl/ceb',
        () {
      final enParty = StealthTriggerScreen.generateOfflineScript(
        languageCode: 'en',
        situation: 'At a loud party',
      );
      final tlMeeting = StealthTriggerScreen.generateOfflineScript(
        languageCode: 'tl',
        situation: 'Stuck in an office meeting',
      );
      final cebCustom = StealthTriggerScreen.generateOfflineScript(
        languageCode: 'ceb',
        situation: 'family reunion',
      );

      expect(enParty, contains('party'));
      expect(tlMeeting, contains('opisina'));
      expect(cebCustom, contains('family reunion'));
      expect(
        StealthTriggerScreen.generateOfflineScript(languageCode: 'en'),
        isNotEmpty,
      );
      expect(
        StealthTriggerScreen.generateOfflineScript(languageCode: 'tl'),
        isNotEmpty,
      );
      expect(
        StealthTriggerScreen.generateOfflineScript(languageCode: 'ceb'),
        isNotEmpty,
      );
    });

    testWidgets(
        'Generate with AI button uses pure offline templates with zero HTTP calls',
        (tester) async {
      var httpClientCreations = 0;

      await HttpOverrides.runZoned(
        () async {
          final provider = CallProvider(
            audioService: RecordingAudioService(),
            assetProbe: (_) async => true,
          );
          addTearDown(provider.dispose);

          await tester.pumpWidget(
            _wrapScreen(
              provider: provider,
              child: const StealthTriggerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byType(TextField).first,
            'Stuck in a long work meeting',
          );
          final tagalogChip = find.text('Tagalog');
          await tester.ensureVisible(tagalogChip);
          await tester.tap(tagalogChip);
          await tester.pumpAndSettle();

          final generateButton = find.text('Generate with AI');
          await tester.ensureVisible(generateButton);
          await tester.tap(generateButton);
          await tester.pumpAndSettle();

          final scriptField =
              tester.widget<TextField>(find.byType(TextField).last);
          expect(scriptField.controller!.text, contains('opisina'));
          expect(httpClientCreations, 0);
        },
        createHttpClient: (_) {
          httpClientCreations++;
          throw StateError('Network call forbidden in offline-first setup UI');
        },
      );
    });

    testWidgets('CallEndedScreen makes zero HTTP/telemetry calls',
        (tester) async {
      var httpClientCreations = 0;
      var returned = false;

      await HttpOverrides.runZoned(
        () async {
          await tester.pumpWidget(
            _wrapScreen(
              child: CallEndedScreen(
                callerName: 'Riley Morgan',
                durationSeconds: 42,
                onReturnToSetup: () => returned = true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Call ended'), findsOneWidget);
          expect(find.text('Riley Morgan  ·  00:42'), findsOneWidget);
          expect(httpClientCreations, 0);

          await tester.tap(find.text('RETURN TO SETUP'));
          await tester.pump();
          expect(returned, isTrue);
          expect(httpClientCreations, 0);
        },
        createHttpClient: (_) {
          httpClientCreations++;
          throw StateError('Telemetry call forbidden on CallEndedScreen');
        },
      );
    });

    test('UI screens do not import api_client.dart or package:http', () {
      for (final path in [
        'lib/screens/stealth_trigger.dart',
        'lib/screens/call_ended_screen.dart',
      ]) {
        final content = File(path).readAsStringSync();
        expect(content, isNot(contains('api_client.dart')), reason: path);
        expect(content, isNot(contains('package:http')), reason: path);
      }
    });
  });
}
