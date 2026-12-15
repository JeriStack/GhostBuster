import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/providers/call_provider.dart';
import 'package:frontend_client/providers/voice_script_manager_controller.dart';
import 'package:frontend_client/screens/stealth_trigger.dart';
import 'package:frontend_client/screens/voice_script_manager_screen.dart';
import 'package:frontend_client/services/voice_recorder.dart';
import 'package:frontend_client/services/voice_scenario_store.dart';
import 'package:provider/provider.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/real_fonts.dart';
import 'helpers/voice_fakes.dart';

class _DiskBackedVoiceRecorder extends FakeVoiceRecorder {
  bool failPause = false;
  bool failResume = false;
  Completer<MicPermissionStatus>? permissionGate;

  @override
  Future<MicPermissionStatus> ensurePermission() async {
    log.add('ensurePermission');
    final gate = permissionGate;
    if (gate != null) {
      return gate.future;
    }
    return permission;
  }

  @override
  Future<void> start(String filePath) async {
    await super.start(filePath);
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(const <int>[0x66, 0x74, 0x79, 0x70]);
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    if (failPause) return;
    paused = true;
  }

  @override
  Future<void> resume() async {
    log.add('resume');
    if (failResume) return;
    paused = false;
  }

  @override
  Future<void> cancel() async {
    await super.cancel();
    final path = lastStartPath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }
}

class _DelayedMetadataBackend implements ScenarioMetadataBackend {
  final Map<String, String> store = {};

  @override
  Future<String?> read(String key) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return store[key];
  }

  @override
  Future<void> write(String key, String value) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    store[key] = value;
  }
}

class _GatedAudioService extends RecordingAudioService {
  Completer<void>? stopPreviewGate;
  bool silentlyFailPreview = false;

  @override
  Future<void> stopPreview() async {
    await super.stopPreview();
    final gate = stopPreviewGate;
    stopPreviewGate = null;
    if (gate != null) {
      await gate.future;
    }
  }

  @override
  Future<void> playPreviewFile(String filePath) async {
    if (silentlyFailPreview) {
      log.add('playPreviewFile:$filePath');
      return;
    }
    await super.playPreviewFile(filePath);
  }
}

Widget _wrapApp({
  required Widget home,
  CallProvider? provider,
  Locale locale = const Locale('en'),
}) {
  final app = MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: home,
  );
  if (provider == null) return app;
  return ChangeNotifierProvider<CallProvider>.value(
    value: provider,
    child: app,
  );
}

void main() {
  group('VoiceRecorder permission_handler wiring', () {
    test('uses injected requestPermission callback for permanentlyDenied',
        () async {
      final recorder = VoiceRecorder(
        requestPermission: () async => MicPermissionStatus.permanentlyDenied,
      );
      expect(
        await recorder.ensurePermission(),
        MicPermissionStatus.permanentlyDenied,
      );
      await recorder.dispose();
    });

    test('contains errors thrown by requestPermission and returns denied',
        () async {
      final recorder = VoiceRecorder(
        requestPermission: () async => throw StateError('channel unavailable'),
      );
      expect(await recorder.ensurePermission(), MicPermissionStatus.denied);
      await recorder.dispose();
    });

    testWidgets(
        'VoiceScriptManagerScreen shows Open Settings CTA on permanentlyDenied and invokes callback',
        (tester) async {
      final recorder = _DiskBackedVoiceRecorder()
        ..permission = MicPermissionStatus.permanentlyDenied;
      final store = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: FakeRecordingFileStorage(),
      );
      final audio = RecordingAudioService();
      final controller = VoiceScriptManagerController(
        recorder: recorder,
        store: store,
        audio: audio,
      );
      addTearDown(controller.dispose);

      var openSettingsCalls = 0;
      await tester.pumpWidget(
        _wrapApp(
          home: VoiceScriptManagerScreen(
            controller: controller,
            onOpenSettings: () async {
              openSettingsCalls++;
              return true;
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Create Recording'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final openSettings = find.text('Open Settings');
      expect(openSettings, findsOneWidget);
      await tester.tap(openSettings);
      await tester.pump();

      expect(openSettingsCalls, 1);
    });
  });

  group('VoiceScriptManagerController hardening', () {
    late Directory tempDir;
    late _DiskBackedVoiceRecorder recorder;
    late VoiceScenarioStore store;
    late RecordingAudioService audio;
    late VoiceScriptManagerController controller;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('gb_voice_task3_');
      recorder = _DiskBackedVoiceRecorder();
      store = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: FakeRecordingFileStorage(directory: tempDir.path),
      );
      audio = RecordingAudioService();
      var idCounter = 0;
      controller = VoiceScriptManagerController(
        recorder: recorder,
        store: store,
        audio: audio,
        idFactory: () => 'rec_${idCounter++}',
        clock: () => DateTime.utc(2026, 1, 1),
      );
    });

    tearDown(() {
      controller.dispose();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('retake deletes previous temp .m4a file on disk', () async {
      await controller.load();
      await controller.startRecording();
      final firstPath = recorder.lastStartPath!;
      expect(File(firstPath).existsSync(), isTrue);

      await controller.stopRecording();
      expect(controller.phase, ManagerPhase.review);

      await controller.retake();
      expect(File(firstPath).existsSync(), isFalse);
      expect(controller.phase, ManagerPhase.recording);
      expect(recorder.lastStartPath, isNot(firstPath));
      expect(File(recorder.lastStartPath!).existsSync(), isTrue);
    });

    test('cancelRecording from review deletes temp .m4a file on disk',
        () async {
      await controller.load();
      await controller.startRecording();
      final path = recorder.lastStartPath!;
      await controller.stopRecording();
      expect(controller.phase, ManagerPhase.review);
      expect(File(path).existsSync(), isTrue);

      await controller.cancelRecording();
      expect(controller.phase, ManagerPhase.list);
      expect(File(path).existsSync(), isFalse);
    });

    test('dispose while recording cancels recorder and leaves zero temp files',
        () async {
      await controller.load();
      await controller.startRecording();
      final path = recorder.lastStartPath!;
      expect(File(path).existsSync(), isTrue);

      controller.dispose();
      await pumpEventQueue();
      for (var i = 0; i < 20 && File(path).existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(recorder.log, contains('cancel'));
      expect(File(path).existsSync(), isFalse);
    });

    test('dispose while in review deletes temp .m4a file on disk', () async {
      await controller.load();
      await controller.startRecording();
      final path = recorder.lastStartPath!;
      await controller.stopRecording();
      expect(controller.phase, ManagerPhase.review);
      expect(File(path).existsSync(), isTrue);

      controller.dispose();
      await pumpEventQueue();

      expect(File(path).existsSync(), isFalse);
    });

    test('startRecording stops active preview and guards double-taps',
        () async {
      final scenario =
          makeScenario(id: 's1', filePath: '${tempDir.path}/s1.m4a');
      await File(scenario.filePath).writeAsBytes(const [1, 2, 3]);
      await store.upsert(scenario);
      final fakeStorage = FakeRecordingFileStorage(directory: tempDir.path)
        ..existing.add(scenario.filePath);
      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: fakeStorage,
        ),
        audio: audio,
      );
      addTearDown(localController.dispose);

      await localController.load();
      await localController.previewScenario(scenario);
      expect(localController.previewingId, 's1');
      expect(audio.isPreviewPlaying, isTrue);

      final gate = Completer<MicPermissionStatus>();
      recorder.permissionGate = gate;

      final first = localController.startRecording();
      final second = localController.startRecording();
      await pumpEventQueue();

      expect(audio.isPreviewPlaying, isFalse);
      expect(localController.previewingId, isNull);

      gate.complete(MicPermissionStatus.granted);
      await Future.wait([first, second]);

      expect(recorder.log.where((e) => e.startsWith('start:')), hasLength(1));
      expect(localController.phase, ManagerPhase.recording);
    });

    test(
        'Stopwatch tracks sub-second duration so 350ms clip saves durationMs > 0',
        () async {
      await controller.load();
      await controller.startRecording();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await controller.stopRecording();

      final saved = await controller.save(name: 'Short clip');
      expect(saved, isNotNull);
      expect(saved!.durationMs, greaterThanOrEqualTo(300));
    });

    test('failed pause and failed resume never desync isPaused', () async {
      await controller.load();
      await controller.startRecording();
      expect(controller.isPaused, isFalse);

      recorder.failPause = true;
      await controller.pauseRecording();
      expect(controller.isPaused, isFalse);

      recorder.failPause = false;
      await controller.pauseRecording();
      expect(controller.isPaused, isTrue);

      recorder.failResume = true;
      await controller.resumeRecording();
      expect(controller.isPaused, isTrue);

      recorder.failResume = false;
      await controller.resumeRecording();
      expect(controller.isPaused, isFalse);
    });

    test('audio.onPreviewComplete clears previewingId automatically', () async {
      final fakeStorage = FakeRecordingFileStorage(directory: tempDir.path);
      final scenario =
          makeScenario(id: 's1', filePath: '${tempDir.path}/s1.m4a');
      fakeStorage.existing.add(scenario.filePath);
      final localStore = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: fakeStorage,
      );
      await localStore.upsert(scenario);
      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: localStore,
        audio: audio,
      );
      addTearDown(localController.dispose);

      await localController.load();
      await localController.previewScenario(scenario);
      expect(localController.previewingId, 's1');

      audio.emitPreviewComplete();
      await pumpEventQueue();
      expect(localController.previewingId, isNull);
    });

    test('save rejects blank names and keeps review state intact', () async {
      await controller.load();
      await controller.startRecording();
      await controller.stopRecording();

      final saved = await controller.save(name: '   ');
      expect(saved, isNull);
      expect(controller.phase, ManagerPhase.review);
      expect(controller.scenarios, isEmpty);
    });

    test(
        'cancelRecording during stopPreview in startRecording prevents permission check and start',
        () async {
      final gatedAudio = _GatedAudioService();
      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: store,
        audio: gatedAudio,
      );
      addTearDown(localController.dispose);

      await localController.load();
      final gate = Completer<void>();
      gatedAudio.stopPreviewGate = gate;

      final startFuture = localController.startRecording();
      await pumpEventQueue();
      await localController.cancelRecording();

      gate.complete();
      await startFuture;

      expect(localController.phase, ManagerPhase.list);
      expect(recorder.log, isEmpty);
    });

    test(
        'double-tap retake guards against concurrent retakes and cancel during retake aborts cleanly',
        () async {
      final gatedAudio = _GatedAudioService();
      var idCounter = 0;
      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: store,
        audio: gatedAudio,
        idFactory: () => 'retake_${idCounter++}',
      );
      addTearDown(localController.dispose);

      await localController.load();
      await localController.startRecording();
      await localController.stopRecording();
      expect(localController.phase, ManagerPhase.review);

      // Concurrent double-tap on retake() starts only one new recording.
      final retakeGate = Completer<void>();
      gatedAudio.stopPreviewGate = retakeGate;
      final first = localController.retake();
      final second = localController.retake();
      await pumpEventQueue();

      retakeGate.complete();
      await Future.wait([first, second]);

      expect(localController.phase, ManagerPhase.recording);
      expect(recorder.log.where((e) => e.startsWith('start:')), hasLength(2));

      // Back / cancelRecording while retake is awaiting stopPreview aborts retake.
      await localController.stopRecording();
      expect(localController.phase, ManagerPhase.review);
      final abortGate = Completer<void>();
      gatedAudio.stopPreviewGate = abortGate;
      final abortedRetake = localController.retake();
      await pumpEventQueue();
      await localController.cancelRecording();

      abortGate.complete();
      await abortedRetake;

      expect(localController.phase, ManagerPhase.list);
      expect(recorder.log.where((e) => e.startsWith('start:')), hasLength(2));
    });

    test('failed previewPending and previewScenario never stick previewingId',
        () async {
      final gatedAudio = _GatedAudioService();
      final scenario =
          makeScenario(id: 's1', filePath: '${tempDir.path}/s1.m4a');
      await File(scenario.filePath).writeAsBytes(const [1, 2, 3]);
      final fakeStorage = FakeRecordingFileStorage(directory: tempDir.path)
        ..existing.add(scenario.filePath);
      final localStore = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: fakeStorage,
      );
      await localStore.upsert(scenario);

      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: localStore,
        audio: gatedAudio,
      );
      addTearDown(localController.dispose);

      await localController.load();
      await localController.startRecording();
      await localController.stopRecording();

      // Silent failure (isPreviewPlaying remains false):
      gatedAudio.silentlyFailPreview = true;
      await localController.previewPending();
      expect(localController.previewingId, isNull);
      expect(await localController.previewScenario(scenario), isFalse);
      expect(localController.previewingId, isNull);

      // Throwing failure:
      gatedAudio.silentlyFailPreview = false;
      gatedAudio.failingOps.add('playPreviewFile');
      await localController.previewPending();
      expect(localController.previewingId, isNull);
      expect(await localController.previewScenario(scenario), isFalse);
      expect(localController.previewingId, isNull);
    });

    test(
        'save stops active review preview and guards concurrent double-tap saves',
        () async {
      final gatedAudio = _GatedAudioService();
      var idCounter = 0;
      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: VoiceScenarioStore(
          backend: _DelayedMetadataBackend(),
          storage: FakeRecordingFileStorage(directory: tempDir.path),
        ),
        audio: gatedAudio,
        idFactory: () => 'saved_${idCounter++}',
      );
      addTearDown(localController.dispose);

      await localController.load();
      await localController.startRecording();
      await localController.stopRecording();
      await localController.previewPending();
      expect(localController.previewingId, '__pending__');
      expect(gatedAudio.isPreviewPlaying, isTrue);

      final stopGate = Completer<void>();
      gatedAudio.stopPreviewGate = stopGate;
      final firstSave = localController.save(name: 'Excuse clip');
      final secondSave = localController.save(name: 'Excuse clip');
      await pumpEventQueue();
      stopGate.complete();

      final results = await Future.wait([firstSave, secondSave]);
      expect(results[0], isNotNull);
      expect(results[1], isNull);
      expect(gatedAudio.isPreviewPlaying, isFalse);
      expect(localController.previewingId, isNull);
      expect(localController.phase, ManagerPhase.list);
      expect(localController.scenarios, hasLength(1));
    });

    test(
        'delete stops an in-flight previewScenario before it finishes starting',
        () async {
      final playGate = Completer<void>();
      final slowAudio = _GatedAudioService();
      final fakeStorage = FakeRecordingFileStorage(directory: tempDir.path);
      final scenario =
          makeScenario(id: 's_del', filePath: '${tempDir.path}/s_del.m4a');
      fakeStorage.existing.add(scenario.filePath);
      final localStore = VoiceScenarioStore(
        backend: _DelayedMetadataBackend(),
        storage: fakeStorage,
      );
      await localStore.upsert(scenario);

      final localController = VoiceScriptManagerController(
        recorder: recorder,
        store: localStore,
        audio: slowAudio,
      );
      addTearDown(localController.dispose);

      await localController.load();
      final previewFuture = localController.previewScenario(scenario);
      // Delete immediately while audioExists/playPreviewFile is still in flight.
      await localController.delete('s_del');
      if (!playGate.isCompleted) playGate.complete();
      final started = await previewFuture;

      expect(started, isFalse);
      expect(localController.previewingId, isNull);
      expect(slowAudio.isPreviewPlaying, isFalse);
      expect(slowAudio.log, contains('stopPreview'));
      expect(localController.scenarios, isEmpty);
    });
  });

  group('VoiceScenarioStore mutation serialization', () {
    test(
        'concurrent upsert, rename, and delete execute sequentially without lost updates',
        () async {
      final storage = FakeRecordingFileStorage();
      final store = VoiceScenarioStore(
        backend: _DelayedMetadataBackend(),
        storage: storage,
      );

      final s1 = makeScenario(
        id: '1',
        name: 'First',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final s2 = makeScenario(
        id: '2',
        name: 'Second',
        createdAt: DateTime.utc(2026, 1, 2),
      );
      final s3 = makeScenario(
        id: '3',
        name: 'Third',
        createdAt: DateTime.utc(2026, 1, 3),
      );

      await Future.wait([
        store.upsert(s1),
        store.upsert(s2),
        store.upsert(s3),
        store.rename('1', name: 'First Renamed', description: 'updated'),
        store.delete('2'),
      ]);

      final finalAll = await store.loadAll();
      expect(finalAll.map((s) => s.id), orderedEquals(['3', '1']));
      expect(finalAll.last.name, 'First Renamed');
      expect(finalAll.last.description, 'updated');
    });
  });

  group('CallProvider.refreshAudioReadiness recorded-voice sync', () {
    test(
        'existing recorded voice clears voiceMissing even when persona asset is missing',
        () async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (path) async => !path.contains('peer_'),
        fileExistsProbe: (path) async => path == '/tmp/voice/rec1.m4a',
      );
      addTearDown(provider.dispose);

      await provider.refreshAudioReadiness();
      expect(provider.voiceMissing, isTrue);

      provider.selectRecordedVoice(
        scenarioId: 'rec1',
        filePath: '/tmp/voice/rec1.m4a',
      );
      await pumpEventQueue();

      expect(provider.usesRecordedVoice, isTrue);
      expect(provider.voiceMissing, isFalse);
    });

    test(
        'missing recorded voice file auto-clears selection and falls back to persona asset',
        () async {
      var recExists = true;
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (path) async => !path.contains('peer_'),
        fileExistsProbe: (_) async => recExists,
      );
      addTearDown(provider.dispose);

      provider.selectRecordedVoice(
        scenarioId: 'rec1',
        filePath: '/tmp/voice/rec1.m4a',
      );
      await pumpEventQueue();
      expect(provider.voiceMissing, isFalse);

      recExists = false;
      await provider.refreshAudioReadiness();

      expect(provider.selectedVoiceScenarioId, isNull);
      expect(provider.selectedVoiceFilePath, isNull);
      expect(provider.usesRecordedVoice, isFalse);
      expect(provider.voiceMissing, isTrue);
    });

    test('clearRecordedVoice triggers refreshAudioReadiness', () async {
      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (path) async => !path.contains('peer_'),
        fileExistsProbe: (_) async => true,
      );
      addTearDown(provider.dispose);

      provider.selectRecordedVoice(
        scenarioId: 'rec1',
        filePath: '/tmp/voice/rec1.m4a',
      );
      await pumpEventQueue();
      expect(provider.voiceMissing, isFalse);

      provider.clearRecordedVoice();
      await pumpEventQueue();
      expect(provider.usesRecordedVoice, isFalse);
      expect(provider.voiceMissing, isTrue);
    });
  });

  group('VoiceScriptManagerScreen & StealthTriggerScreen hardening widgets',
      () {
    setUpAll(() async {
      expect(await loadSdkRoboto(), isTrue);
    });

    testWidgets(
        'deleting currently selected scenario clears CallProvider selection',
        (tester) async {
      final storage = FakeRecordingFileStorage()
        ..existing.add('/tmp/voice/s1.m4a');
      final store = VoiceScenarioStore(
        backend: InMemoryMetadataBackend(),
        storage: storage,
      );
      await store.upsert(makeScenario(
        id: 's1',
        name: 'Selected Clip',
        filePath: '/tmp/voice/s1.m4a',
      ));

      final callProvider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (_) async => true,
        fileExistsProbe: (_) async => true,
      );
      addTearDown(callProvider.dispose);
      callProvider.selectRecordedVoice(
        scenarioId: 's1',
        filePath: '/tmp/voice/s1.m4a',
      );

      final controller = VoiceScriptManagerController(
        recorder: _DiskBackedVoiceRecorder(),
        store: store,
        audio: RecordingAudioService(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapApp(
          provider: callProvider,
          home: VoiceScriptManagerScreen(
            controller: controller,
            selectedScenarioId: callProvider.selectedVoiceScenarioId,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(callProvider.selectedVoiceScenarioId, isNull);
      expect(callProvider.selectedVoiceFilePath, isNull);
      expect(callProvider.usesRecordedVoice, isFalse);
    });

    testWidgets(
        'PopScope cleans up active recording and review when Back is pressed',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('gb_pop_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final recorder = _DiskBackedVoiceRecorder();
      final controller = VoiceScriptManagerController(
        recorder: recorder,
        store: VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: FakeRecordingFileStorage(directory: tempDir.path),
        ),
        audio: RecordingAudioService(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        VoiceScriptManagerScreen(controller: controller),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(VoiceScriptManagerScreen), findsOneWidget);

      // Start recording, then press Back -> cancels recording and returns to list.
      await tester.runAsync(() => controller.startRecording());
      await tester.pump();
      expect(controller.phase, ManagerPhase.recording);
      final recPath = recorder.lastStartPath!;
      expect(File(recPath).existsSync(), isTrue);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      for (var i = 0; i < 20 && File(recPath).existsSync(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(VoiceScriptManagerScreen), findsOneWidget);
      expect(controller.phase, ManagerPhase.list);
      expect(File(recPath).existsSync(), isFalse);

      // Move to review, then press Back -> deletes temp file and returns to list.
      await tester.runAsync(() => controller.startRecording());
      await tester.pump();
      await tester.runAsync(() => controller.stopRecording());
      await tester.pump();
      expect(controller.phase, ManagerPhase.review);
      final reviewPath = recorder.lastStartPath!;
      expect(File(reviewPath).existsSync(), isTrue);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      for (var i = 0; i < 20 && File(reviewPath).existsSync(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(VoiceScriptManagerScreen), findsOneWidget);
      expect(controller.phase, ManagerPhase.list);
      expect(File(reviewPath).existsSync(), isFalse);

      // Pressing Back once in list pops VoiceScriptManagerScreen normally.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(VoiceScriptManagerScreen), findsNothing);
    });

    testWidgets(
        '_RecordingView and _ReviewView fit 568x320 landscape at 1.5x text scale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final controller = VoiceScriptManagerController(
        recorder: _DiskBackedVoiceRecorder(),
        store: VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: FakeRecordingFileStorage(),
        ),
        audio: RecordingAudioService(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapApp(home: VoiceScriptManagerScreen(controller: controller)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.runAsync(() => controller.startRecording());
      await tester.pump();
      expect(find.text('Recording...'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => controller.stopRecording());
      await tester.pump();
      expect(find.text('Recording captured'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '_ScenarioNameSheet blocks empty name, saves valid name, and disposes cleanly',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('gb_sheet_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final controller = VoiceScriptManagerController(
        recorder: _DiskBackedVoiceRecorder(),
        store: VoiceScenarioStore(
          backend: InMemoryMetadataBackend(),
          storage: FakeRecordingFileStorage(directory: tempDir.path),
        ),
        audio: RecordingAudioService(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapApp(home: VoiceScriptManagerScreen(controller: controller)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.runAsync(() => controller.startRecording());
      await tester.pump();
      await tester.runAsync(() => controller.stopRecording());
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      // Try saving with whitespace-only name -> validation error, sheet stays open.
      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
      await tester.pump();

      expect(
        find.text('Please enter a name for this recording.'),
        findsOneWidget,
      );
      expect(controller.phase, ManagerPhase.review);

      // Dismiss sheet without saving -> no disposal exception.
      Navigator.of(tester.element(find.byType(TextField).first)).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Reopen sheet and save a valid name.
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Emergency exit');
      await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
      await tester.pumpAndSettle();

      expect(controller.phase, ManagerPhase.list);
      expect(controller.scenarios.single.name, 'Emergency exit');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'StealthTriggerScreen one-tap Clear button clears recorded voice and fits 320x568 @ 2.0x',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final provider = CallProvider(
        audioService: RecordingAudioService(),
        assetProbe: (_) async => true,
        fileExistsProbe: (_) async => true,
      );
      addTearDown(provider.dispose);
      provider.selectRecordedVoice(
        scenarioId: 'rec1',
        filePath: '/tmp/voice/rec1.m4a',
      );

      await tester.pumpWidget(
        _wrapApp(
          provider: provider,
          home: const StealthTriggerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final clearButton =
          find.byKey(const ValueKey<String>('clear_recorded_voice_button'));
      expect(clearButton, findsOneWidget);
      await tester.ensureVisible(clearButton);
      await tester.pump();

      final size = tester.getSize(clearButton);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(clearButton);
      await tester.pumpAndSettle();

      expect(provider.usesRecordedVoice, isFalse);
      expect(provider.selectedVoiceScenarioId, isNull);
      expect(clearButton, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
