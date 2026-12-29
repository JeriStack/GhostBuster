import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/l10n/app_localizations.dart';
import 'package:frontend_client/providers/voice_script_manager_controller.dart';
import 'package:frontend_client/screens/voice_script_manager_screen.dart';
import 'package:frontend_client/services/voice_scenario_store.dart';
import 'package:frontend_client/theme/app_theme.dart';

import 'helpers/audio_fakes.dart';
import 'helpers/voice_fakes.dart';

Widget _wrapScaled(
  VoiceScriptManagerController controller, {
  required ThemeData theme,
  double textScale = 2.0,
}) {
  return MaterialApp(
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      );
    },
    home: VoiceScriptManagerScreen(controller: controller),
  );
}

void main() {
  late FakeVoiceRecorder recorder;
  late FakeRecordingFileStorage storage;
  late InMemoryMetadataBackend backend;
  late VoiceScenarioStore store;
  late RecordingAudioService audio;

  VoiceScriptManagerController build() {
    var n = 0;
    return VoiceScriptManagerController(
      recorder: recorder,
      store: store,
      audio: audio,
      idFactory: () => 'id${n++}',
      clock: () => DateTime.utc(2026, 1, 1),
    );
  }

  void expectMinHitTarget(WidgetTester tester, Finder finder) {
    final size = tester.getSize(finder);
    expect(size.width, greaterThanOrEqualTo(48.0),
        reason: '$finder width ${size.width} < 48dp');
    expect(size.height, greaterThanOrEqualTo(48.0),
        reason: '$finder height ${size.height} < 48dp');
  }

  setUp(() {
    recorder = FakeVoiceRecorder();
    storage = FakeRecordingFileStorage();
    backend = InMemoryMetadataBackend();
    store = VoiceScenarioStore(backend: backend, storage: storage);
    audio = RecordingAudioService();
  });

  for (final entry in <String, ThemeData>{
    'light': GhostTheme.light(),
    'dark': GhostTheme.dark(),
  }.entries) {
    group('VoiceScriptManagerScreen a11y (${entry.key})', () {
      testWidgets('empty state has no overflow at 2.0x text scale',
          (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final controller = build();
          await tester.pumpWidget(_wrapScaled(controller, theme: entry.value));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);
          expect(find.text('No voice scripts yet'), findsOneWidget);

          final recordFab = find.byType(FloatingActionButton);
          expect(recordFab, findsOneWidget);
          expectMinHitTarget(tester, recordFab);
          expect(find.bySemanticsLabel('Create Recording'), findsOneWidget);

          controller.dispose();
        } finally {
          semantics.dispose();
        }
      });

      testWidgets(
          'recording state has no overflow at 2.0x scale and accessible pause/resume',
          (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = build();
        await tester.pumpWidget(_wrapScaled(controller, theme: entry.value));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.runAsync(() => controller.startRecording());
        await tester.pump();

        expect(tester.takeException(), isNull);
        final pauseBtn = find.widgetWithText(FilledButton, 'Pause');
        expect(pauseBtn, findsOneWidget);
        expectMinHitTarget(tester, pauseBtn);
        expect(tester.getSemantics(pauseBtn).label, contains('Pause'));

        final stopBtn = find.widgetWithText(FilledButton, 'Stop');
        expect(stopBtn, findsOneWidget);
        expectMinHitTarget(tester, stopBtn);
        expect(tester.getSemantics(stopBtn).label, contains('Stop'));

        await tester.runAsync(() => controller.pauseRecording());
        await tester.pump();

        expect(tester.takeException(), isNull);
        final resumeBtn = find.widgetWithText(FilledButton, 'Resume');
        expect(resumeBtn, findsOneWidget);
        expectMinHitTarget(tester, resumeBtn);
        expect(tester.getSemantics(resumeBtn).label, contains('Resume'));

        await tester.runAsync(() => controller.cancelRecording());
        await tester.pump();
        controller.dispose();
      });

      testWidgets(
          'populated state has no overflow at 2.0x scale and exposes preview/rename/delete labels',
          (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          storage.existing.add('/tmp/voice/s1.m4a');
          await store.upsert(
            makeScenario(
              id: 's1',
              name: 'Urgent meeting call',
              description: 'Need to leave the room quickly',
              filePath: '/tmp/voice/s1.m4a',
            ),
          );

          final controller = build();
          await tester.pumpWidget(_wrapScaled(controller, theme: entry.value));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);
          expect(find.text('Urgent meeting call'), findsOneWidget);

          final previewBtn = find.byTooltip('Preview');
          expect(previewBtn, findsOneWidget);
          expectMinHitTarget(tester, previewBtn);
          final previewNode = tester.getSemantics(previewBtn);
          expect(
            previewNode.tooltip == 'Preview' ||
                previewNode.label.contains('Preview'),
            isTrue,
            reason:
                'Expected Preview semantic label or tooltip, got label="${previewNode.label}", tooltip="${previewNode.tooltip}"',
          );

          final menuBtn = find.byIcon(Icons.more_vert_rounded);
          expect(menuBtn, findsOneWidget);
          await tester.tap(menuBtn);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final renameItem =
              find.widgetWithText(PopupMenuItem<String>, 'Rename');
          final deleteItem =
              find.widgetWithText(PopupMenuItem<String>, 'Delete');
          expect(renameItem, findsOneWidget);
          expect(deleteItem, findsOneWidget);
          expectMinHitTarget(tester, renameItem);
          expectMinHitTarget(tester, deleteItem);
          expect(find.bySemanticsLabel('Rename'), findsOneWidget);
          expect(find.bySemanticsLabel('Delete'), findsOneWidget);

          controller.dispose();
        } finally {
          semantics.dispose();
        }
      });
    });
  }
}
