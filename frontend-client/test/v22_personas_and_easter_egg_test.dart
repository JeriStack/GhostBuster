import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend_client/models/call_state.dart';
import 'package:frontend_client/services/caller_persona_store.dart';
import 'package:frontend_client/services/setup_preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryCallerBackend implements CallerPersonaBackend {
  final Map<String, String> values = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  int writeCount = 0;
  Completer<void>? readGate;

  @override
  Future<String?> read(String key) async {
    final gate = readGate;
    if (gate != null) {
      readGate = null;
      await gate.future;
    }
    if (throwOnRead) {
      throw StateError('simulated read failure');
    }
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writeCount++;
    if (throwOnWrite) {
      throw StateError('simulated write failure');
    }
    values[key] = value;
  }
}

class _InMemorySetupBackend implements SetupPreferencesBackend {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  group('CallScreenSkin & CallSession skin support', () {
    test('defines expected skin IDs and default', () {
      expect(CallScreenSkin.ghostbuster, 'ghostbuster');
      expect(CallScreenSkin.android, 'android');
      expect(CallScreenSkin.ios, 'ios');
      expect(CallScreenSkin.defaultId, CallScreenSkin.ghostbuster);
      expect(
        CallScreenSkin.ids,
        const [
          CallScreenSkin.ghostbuster,
          CallScreenSkin.android,
          CallScreenSkin.ios,
        ],
      );
    });

    test('validates known and unknown skin IDs', () {
      expect(CallScreenSkin.isValid('ghostbuster'), isTrue);
      expect(CallScreenSkin.isValid('android'), isTrue);
      expect(CallScreenSkin.isValid('ios'), isTrue);
      expect(CallScreenSkin.isValid(''), isFalse);
      expect(CallScreenSkin.isValid('IOS'), isFalse);
      expect(CallScreenSkin.isValid('material'), isFalse);
    });

    test('CallSession defaults callSkinId and supports copyWith', () {
      const session = CallSession();
      expect(session.callSkinId, CallScreenSkin.defaultId);

      final iosSession = session.copyWith(callSkinId: CallScreenSkin.ios);
      expect(iosSession.callSkinId, CallScreenSkin.ios);

      final unchanged = iosSession.copyWith(isMuted: true);
      expect(unchanged.callSkinId, CallScreenSkin.ios);
      expect(unchanged.isMuted, isTrue);
    });
  });

  group('CallerPersona extensions & Hacktoberfest Cebu 2026 Easter Eggs', () {
    test('curated avatarColorPalette contains 6-8 distinct opaque ARGB colors',
        () {
      expect(CallerPersona.avatarColorPalette.length, inInclusiveRange(6, 8));
      expect(
        CallerPersona.avatarColorPalette.toSet().length,
        CallerPersona.avatarColorPalette.length,
      );
      for (final colorValue in CallerPersona.avatarColorPalette) {
        expect(colorValue & 0xFF000000, 0xFF000000);
      }
    });

    test('displayInitials returns avatarBadge when non-empty, else initials',
        () {
      const withBadge = CallerPersona(
        id: 'custom_1',
        name: 'Tita Marites',
        number: '+63 917 555 0199',
        avatarBadge: '☕',
      );
      expect(withBadge.displayInitials, '☕');

      const withBlankBadge = CallerPersona(
        id: 'custom_2',
        name: 'Ate Grace',
        number: '+63 917 555 0100',
        avatarBadge: '   ',
      );
      expect(withBlankBadge.displayInitials, 'AG');

      expect(CallerPersona.defaultPersona.displayInitials, 'RM');
      expect(CallerPersona.defaultPersonas[1].displayInitials, 'LM');
      expect(CallerPersona.defaultPersonas[2].displayInitials, 'OD');

      const singleWord = CallerPersona(
        id: 'custom_3',
        name: '  mama  ',
        number: '',
      );
      expect(singleWord.displayInitials, 'M');

      const blankName = CallerPersona(
        id: 'custom_4',
        name: '   ',
        number: '',
      );
      expect(blankName.displayInitials, '?');

      const punctuationOnly = CallerPersona(
        id: 'custom_5',
        name: '--- ()',
        number: '',
      );
      expect(punctuationOnly.displayInitials, '?');
    });

    test('presetScriptFor resolves en/tl/ceb with English fallback', () {
      const fullScripts = CallerPersona(
        id: 'custom_scripts',
        name: 'Kuya Ben',
        number: '+63 917 555 0111',
        presetScriptEn: 'English escape script',
        presetScriptTl: 'Tagalog escape script',
        presetScriptCeb: 'Cebuano escape script',
      );
      expect(fullScripts.presetScriptFor('en'), 'English escape script');
      expect(fullScripts.presetScriptFor('tl'), 'Tagalog escape script');
      expect(fullScripts.presetScriptFor('ceb'), 'Cebuano escape script');
      expect(fullScripts.presetScriptFor('CEB'), 'Cebuano escape script');
      expect(fullScripts.presetScriptFor('fr'), 'English escape script');

      const enOnly = CallerPersona(
        id: 'custom_en_only',
        name: 'Alex',
        number: '',
        presetScriptEn: 'Fallback English',
      );
      expect(enOnly.presetScriptFor('tl'), 'Fallback English');
      expect(enOnly.presetScriptFor('ceb'), 'Fallback English');

      expect(CallerPersona.defaultPersona.presetScriptFor('en'), isNull);
      expect(CallerPersona.defaultPersona.presetScriptFor('tl'), isNull);
      expect(CallerPersona.defaultPersona.presetScriptFor('ceb'), isNull);
    });

    test('copyWith updates and clears optional fields', () {
      const base = CallerPersona(
        id: 'custom_10',
        name: 'Ate Grace',
        number: '+63 917 555 0100',
        relationship: 'Family',
        avatarColorValue: 0xFF2E7A46,
        avatarBadge: '🌿',
        defaultRingtoneId: 'classic',
        isCustom: true,
        presetScriptEn: 'Come outside',
      );

      final updated = base.copyWith(
        name: 'Kuya Marco',
        clearRelationship: true,
        clearAvatarBadge: true,
        clearDefaultRingtoneId: true,
      );
      expect(updated.id, 'custom_10');
      expect(updated.name, 'Kuya Marco');
      expect(updated.number, '+63 917 555 0100');
      expect(updated.relationship, isNull);
      expect(updated.avatarBadge, isNull);
      expect(updated.defaultRingtoneId, isNull);
      expect(updated.avatarColorValue, 0xFF2E7A46);
      expect(updated.isCustom, isTrue);
      expect(updated.presetScriptEn, 'Come outside');
    });

    test('easterEggPersonas exposes the 3 Hacktoberfest Cebu 2026 presets', () {
      const presets = CallerPersona.easterEggPersonas;
      expect(presets.length, 3);
      expect(
        presets.map((p) => p.id).toList(),
        const ['tita_marites', 'lechon_express', 'sinulog_rescue'],
      );

      final marites = presets[0];
      expect(marites.name, 'Tita Marites');
      expect(marites.number, '+63 917 555 0199');
      expect(marites.relationship, 'Neighborhood Intel');
      expect(marites.avatarBadge, '☕');
      expect(marites.displayInitials, '☕');

      final lechon = presets[1];
      expect(lechon.name, 'Lechon Delivery');
      expect(lechon.number, '+63 932 555 0144');
      expect(lechon.relationship, 'Cebu Priority');
      expect(lechon.avatarBadge, '🍖');
      expect(lechon.displayInitials, '🍖');

      final traffic = presets[2];
      expect(traffic.name, 'Cebu Traffic Rescue');
      expect(traffic.number, '+63 928 555 0177');
      expect(traffic.relationship, 'Banilad Gridlock');
      expect(traffic.avatarBadge, '🚕');
      expect(traffic.displayInitials, '🚕');

      for (final preset in presets) {
        expect(preset.isEasterEgg, isTrue);
        expect(preset.isCustom, isFalse);
        expect(preset.number, contains('555'));
        expect(preset.presetScriptFor('en'), isNotNull);
        expect(preset.presetScriptFor('tl'), isNotNull);
        expect(preset.presetScriptFor('ceb'), isNotNull);
        expect(
            preset.presetScriptFor('en'), isNot(preset.presetScriptFor('tl')));
        expect(
          preset.presetScriptFor('tl'),
          isNot(preset.presetScriptFor('ceb')),
        );
      }
    });
  });

  group('CallerPersonaStore CRUD & guardrails', () {
    late _InMemoryCallerBackend backend;
    late DateTime fixedNow;
    late CallerPersonaStore store;

    setUp(() {
      backend = _InMemoryCallerBackend();
      fixedNow = DateTime.utc(2026, 10, 15, 12, 0, 0);
      store = CallerPersonaStore(
        backend: backend,
        clock: () => fixedNow,
      );
    });

    test('starts empty when storage has no entries', () async {
      expect(await store.load(), isEmpty);
    });

    test(
        'creates custom caller with generated unique custom_<timestamp> ID when blank',
        () async {
      final afterFirst = await store.upsert(
        const CallerPersona(
          id: '',
          name: '  Ate Grace  ',
          number: '  +63 917 555 0100  ',
          relationship: '  Family  ',
          avatarColorValue: 0xFF2E7A46,
          defaultRingtoneId: 'classic',
          isCustom: false, // must be forced true
          isEasterEgg: true, // must be forced false
        ),
      );

      expect(afterFirst.length, 1);
      final first = afterFirst.single;
      expect(
        first.id,
        'custom_${fixedNow.millisecondsSinceEpoch}',
      );
      expect(first.name, 'Ate Grace');
      expect(first.number, '+63 917 555 0100');
      expect(first.relationship, 'Family');
      expect(first.avatarColorValue, 0xFF2E7A46);
      expect(first.defaultRingtoneId, 'classic');
      expect(first.isCustom, isTrue);
      expect(first.isEasterEgg, isFalse);

      // Creating another caller within the same millisecond still gets a unique ID.
      final afterSecond = await store.upsert(
        const CallerPersona(
          id: '   ',
          name: 'Kuya Jun',
          number: '+63 917 555 0101',
        ),
      );
      expect(afterSecond.length, 2);
      expect(afterSecond[1].id, isNot(first.id));
      expect(afterSecond[1].id, startsWith('custom_'));
      expect(CallerPersona.isValidCustomId(afterSecond[1].id), isTrue);
    });

    test('edits an existing custom caller in place via upsert', () async {
      final created = await store.upsert(
        const CallerPersona(
          id: 'custom_ate_grace',
          name: 'Ate Grace',
          number: '+63 917 555 0100',
          relationship: 'Family',
        ),
      );
      expect(created.length, 1);

      final updated = await store.upsert(
        created.single.copyWith(
          name: '  Ate Grace (Office)  ',
          number: '+63 917 555 0200',
          relationship: 'Work',
          defaultRingtoneId: 'modern1',
        ),
      );

      expect(updated.length, 1);
      expect(updated.single.id, 'custom_ate_grace');
      expect(updated.single.name, 'Ate Grace (Office)');
      expect(updated.single.number, '+63 917 555 0200');
      expect(updated.single.relationship, 'Work');
      expect(updated.single.defaultRingtoneId, 'modern1');
      expect(updated.single.isCustom, isTrue);
      expect(updated.single.isEasterEgg, isFalse);

      final reopened = CallerPersonaStore(backend: backend);
      expect(await reopened.load(), updated);
    });

    test('deletes a custom caller and ignores unknown IDs', () async {
      await store.upsert(
        const CallerPersona(
          id: 'custom_a',
          name: 'Caller A',
          number: '+63 917 555 0101',
        ),
      );
      await store.upsert(
        const CallerPersona(
          id: 'custom_b',
          name: 'Caller B',
          number: '+63 917 555 0102',
        ),
      );

      final writesBeforeUnknown = backend.writeCount;
      final afterUnknown = await store.delete('custom_does_not_exist');
      expect(afterUnknown.length, 2);
      expect(backend.writeCount, writesBeforeUnknown);

      final afterDelete = await store.delete('custom_a');
      expect(afterDelete.map((p) => p.id).toList(), const ['custom_b']);
      expect(
          (await store.load()).map((p) => p.id).toList(), const ['custom_b']);
    });

    test('refuses deleting or overwriting built-in and easter-egg personas',
        () async {
      await store.upsert(
        const CallerPersona(
          id: 'custom_keep',
          name: 'Keep Me',
          number: '+63 917 555 0110',
        ),
      );
      final writesBefore = backend.writeCount;

      final protectedIds = [
        ...CallerPersona.defaultPersonas.map((p) => p.id),
        ...CallerPersona.easterEggPersonas.map((p) => p.id),
      ];

      for (final protectedId in protectedIds) {
        final afterDelete = await store.delete(protectedId);
        expect(afterDelete.map((p) => p.id).toList(), const ['custom_keep']);

        final afterUpsert = await store.upsert(
          CallerPersona(
            id: protectedId,
            name: 'Spoofed',
            number: '+63 917 555 0999',
            isCustom: true,
          ),
        );
        expect(afterUpsert.map((p) => p.id).toList(), const ['custom_keep']);
      }

      expect(backend.writeCount, writesBefore);
    });

    test('enforces max 20 custom callers while still allowing edits at the cap',
        () async {
      for (var i = 1; i <= CallerPersonaStore.maxCustomCallers; i++) {
        final list = await store.upsert(
          CallerPersona(
            id: 'custom_$i',
            name: 'Caller $i',
            number: '+63 917 555 ${i.toString().padLeft(4, '0')}',
          ),
        );
        expect(list.length, i);
      }

      // 21st distinct caller must be rejected.
      final writesAtCap = backend.writeCount;
      final after21 = await store.upsert(
        const CallerPersona(
          id: 'custom_21',
          name: 'Caller 21',
          number: '+63 917 555 0021',
        ),
      );
      expect(after21.length, CallerPersonaStore.maxCustomCallers);
      expect(after21.any((p) => p.id == 'custom_21'), isFalse);
      expect(backend.writeCount, writesAtCap);

      // Editing an existing caller while at the cap must still succeed.
      final afterEdit = await store.upsert(
        const CallerPersona(
          id: 'custom_1',
          name: 'Caller 1 Renamed',
          number: '+63 917 555 9999',
        ),
      );
      expect(afterEdit.length, CallerPersonaStore.maxCustomCallers);
      expect(afterEdit.first.name, 'Caller 1 Renamed');
    });

    test('rejects blank names and drops invalid defaultRingtoneId', () async {
      final afterBlank = await store.upsert(
        const CallerPersona(
          id: 'custom_blank',
          name: '   ',
          number: '+63 917 555 0100',
        ),
      );
      expect(afterBlank, isEmpty);
      expect(backend.writeCount, 0);

      final saved = await store.upsert(
        const CallerPersona(
          id: 'custom_ring',
          name: 'Valid Name',
          number: '+63 917 555 0100',
          defaultRingtoneId: 'nonexistent_ringtone',
        ),
      );
      expect(saved.single.defaultRingtoneId, isNull);
    });

    test(
        'recovers valid entries from corrupt JSON and skips malformed/protected items',
        () async {
      backend.values[CallerPersonaStore.storageKey] = '{not valid json';
      expect(await store.load(), isEmpty);

      backend.values[CallerPersonaStore.storageKey] = '{"not": "a list"}';
      expect(await store.load(), isEmpty);

      backend.values[CallerPersonaStore.storageKey] = jsonEncode([
        'not a map',
        {'id': 'custom_missing_name'},
        {'id': '', 'name': 'Blank ID'},
        {'id': 'custom_blank_name', 'name': '   '},
        {'id': 'riley_morgan', 'name': 'Injected Built-In'},
        {'id': 'tita_marites', 'name': 'Injected Easter Egg'},
        {
          'id': 'custom_valid_1',
          'name': '  Ate Bea  ',
          'number': ' +63 917 555 0123 ',
          'relationship': 'Sister',
          'avatar_color_value': 0xFF1F6E7A,
          'avatar_image_path': 'local/caller-photos/ate-bea.jpg',
          'is_custom': false,
          'is_easter_egg': true,
        },
        {
          'id': 'custom_valid_1', // duplicate ID must be skipped
          'name': 'Duplicate Should Be Ignored',
          'number': '',
        },
        {
          'id': 'custom_valid_2',
          'name': 'Kuya Carlo',
          'number': 12345, // wrong type degrades safely to empty string
          'avatar_color_value': 'not-an-int', // wrong type degrades to null
          'default_ringtone_id': 'classic',
        },
      ]);

      final loaded = await store.load();
      expect(loaded.length, 2);
      expect(loaded[0].id, 'custom_valid_1');
      expect(loaded[0].name, 'Ate Bea');
      expect(loaded[0].number, '+63 917 555 0123');
      expect(loaded[0].relationship, 'Sister');
      expect(loaded[0].avatarColorValue, 0xFF1F6E7A);
      expect(loaded[0].avatarImagePath, 'local/caller-photos/ate-bea.jpg');
      expect(loaded[0].isCustom, isTrue);
      expect(loaded[0].isEasterEgg, isFalse);

      expect(loaded[1].id, 'custom_valid_2');
      expect(loaded[1].name, 'Kuya Carlo');
      expect(loaded[1].number, '');
      expect(loaded[1].avatarColorValue, isNull);
      expect(loaded[1].defaultRingtoneId, 'classic');
      expect(loaded[1].isCustom, isTrue);
      expect(loaded[1].isEasterEgg, isFalse);
    });

    test('swallows backend read and write errors safely', () async {
      backend.throwOnRead = true;
      expect(await store.load(), isEmpty);

      backend.throwOnRead = false;
      backend.throwOnWrite = true;
      await expectLater(
        store.saveAll(const [
          CallerPersona(
            id: 'custom_err',
            name: 'Grace',
            number: '+63 917 555 0100',
          ),
        ]),
        completes,
      );
    });

    test('round-trips end-to-end with SharedPreferencesCallerPersonaBackend',
        () async {
      SharedPreferences.setMockInitialValues({});
      final realStore = CallerPersonaStore();

      final saved = await realStore.upsert(
        const CallerPersona(
          id: 'custom_cebu_friend',
          name: 'Ate Joy',
          number: '+63 917 555 0188',
          relationship: 'Cebu Friend',
          avatarColorValue: 0xFF2B5B84,
          avatarBadge: '✨',
          defaultRingtoneId: 'modern2',
          presetScriptEn: 'Hey, I am outside the cafe!',
          presetScriptTl: 'Nandito na ako sa labas!',
          presetScriptCeb: 'Naa na ko diri sa gawas!',
        ),
      );

      final reloaded = await CallerPersonaStore().load();
      expect(reloaded, saved);
      expect(reloaded.single.isCustom, isTrue);
      expect(reloaded.single.isEasterEgg, isFalse);
      expect(
          reloaded.single.presetScriptFor('ceb'), 'Naa na ko diri sa gawas!');
    });

    test(
        'transient read failure in upsert and delete aborts without wiping saved callers',
        () async {
      await store.upsert(
        const CallerPersona(
          id: 'custom_existing',
          name: 'Ate Grace',
          number: '+63 917 555 0100',
        ),
      );
      final rawBefore = backend.values[CallerPersonaStore.storageKey];
      final writesBefore = backend.writeCount;

      backend.throwOnRead = true;
      await expectLater(
        store.upsert(
          const CallerPersona(
            id: 'custom_new',
            name: 'Kuya Jun',
            number: '+63 917 555 0101',
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        store.delete('custom_existing'),
        throwsStateError,
      );
      expect(backend.writeCount, writesBefore);
      expect(backend.values[CallerPersonaStore.storageKey], rawBefore);

      // Once read recovers, previously saved callers remain completely intact.
      backend.throwOnRead = false;
      final intact = await store.load();
      expect(intact.map((p) => p.id).toList(), const ['custom_existing']);
    });

    test('enforces valid custom_* IDs across load, saveAll, upsert, and delete',
        () async {
      final overlongId = 'custom_${'a' * 65}';
      final invalidIds = [
        'not_custom',
        'custom_',
        'custom_with space',
        'custom_bad\nid',
        overlongId,
      ];

      // upsert rejects non-conforming IDs without writing.
      for (final badId in invalidIds) {
        final result = await store.upsert(
          CallerPersona(
            id: badId,
            name: 'Invalid Caller',
            number: '+63 917 555 0100',
          ),
        );
        expect(result, isEmpty, reason: 'upsert must reject "$badId"');
      }
      expect(backend.writeCount, 0);

      // saveAll filters out invalid IDs, deduplicates, and enforces max 20 cap.
      final mixed = <CallerPersona>[
        for (final badId in invalidIds)
          CallerPersona(id: badId, name: 'Bad $badId', number: ''),
        const CallerPersona(id: 'riley_morgan', name: 'Protected', number: ''),
        for (var i = 1; i <= 25; i++)
          CallerPersona(id: 'custom_ok_$i', name: 'Valid $i', number: ''),
      ];
      await store.saveAll(mixed);
      final saved = await store.load();
      expect(saved.length, CallerPersonaStore.maxCustomCallers);
      expect(saved.every((p) => CallerPersona.isValidCustomId(p.id)), isTrue);

      // decodeList / load drops injected non-custom_* IDs from raw JSON.
      backend.values[CallerPersonaStore.storageKey] = jsonEncode([
        {'id': 'arbitrary_id', 'name': 'Injected', 'number': ''},
        {'id': 'custom_with space', 'name': 'Space ID', 'number': ''},
        {'id': overlongId, 'name': 'Too Long ID', 'number': ''},
        {'id': 'custom_valid_99', 'name': 'Legit Caller', 'number': ''},
      ]);
      final loaded = await store.load();
      expect(loaded.map((p) => p.id).toList(), const ['custom_valid_99']);

      // delete ignores non-custom_* IDs without writing.
      final writesBeforeDelete = backend.writeCount;
      final afterBadDelete = await store.delete('arbitrary_id');
      expect(
          afterBadDelete.map((p) => p.id).toList(), const ['custom_valid_99']);
      expect(backend.writeCount, writesBeforeDelete);
    });

    test(
        'strips control chars/newlines, clamps Unicode runes, and requires opaque avatarColorValue',
        () async {
      // Name consisting solely of control characters is rejected.
      final rejected = await store.upsert(
        const CallerPersona(
          id: 'custom_ctrl_only',
          name: '\x00\r\n\t\x1F\x7F',
          number: '+63 917 555 0100',
        ),
      );
      expect(rejected, isEmpty);

      // Control chars stripped, newlines/tabs collapsed, transparent color dropped.
      final saved = await store.upsert(
        const CallerPersona(
          id: 'custom_ctrl_clean',
          name: 'Ate\x00\r\n  Grace\t\x1B\x7F',
          number: '+63\n917\r\n555\x070100',
          relationship: 'Close\n\tFamily\x00',
          avatarColorValue: 0x002E7A46, // transparent -> must be dropped
        ),
      );
      expect(saved.length, 1);
      expect(saved.single.name, 'Ate Grace');
      expect(saved.single.number, '+63 917 5550100');
      expect(saved.single.relationship, 'Close Family');
      expect(saved.single.avatarColorValue, isNull);

      // Semi-transparent color (alpha < 0xFF) is also dropped; opaque is kept.
      final semiTransparent = await store.upsert(
        const CallerPersona(
          id: 'custom_semi',
          name: 'Kuya Ben',
          number: '',
          avatarColorValue: 0x802E7A46,
        ),
      );
      expect(
        semiTransparent
            .firstWhere((p) => p.id == 'custom_semi')
            .avatarColorValue,
        isNull,
      );

      // Unicode rune-clamping (>60 name runes, >32 number runes) preserves valid runes.
      final longName = '✨' * 75;
      final longNumber = '📞' * 40;
      final clamped = await store.upsert(
        CallerPersona(
          id: 'custom_unicode',
          name: longName,
          number: longNumber,
          avatarColorValue: 0xFF2E7A46,
        ),
      );
      final unicodeEntry = clamped.firstWhere((p) => p.id == 'custom_unicode');
      expect(unicodeEntry.name.runes.length, CallerPersonaStore.maxNameLength);
      expect(
          unicodeEntry.number.runes.length, CallerPersonaStore.maxNumberLength);
      expect(unicodeEntry.avatarColorValue, 0xFF2E7A46);
    });

    test('overlapping upsert calls serialize without lost updates', () async {
      final gate = Completer<void>();
      backend.readGate = gate;

      final first = store.upsert(
        const CallerPersona(
          id: 'custom_first',
          name: 'First Caller',
          number: '+63 917 555 0101',
        ),
      );
      final second = store.upsert(
        const CallerPersona(
          id: 'custom_second',
          name: 'Second Caller',
          number: '+63 917 555 0102',
        ),
      );

      gate.complete();
      await Future.wait([first, second]);

      final persisted = await store.load();
      expect(
        persisted.map((p) => p.id).toList(),
        const ['custom_first', 'custom_second'],
      );
    });
  });

  group('SetupPreferencesStore v2.2 persistence & backwards compatibility', () {
    test('defaults include v2.2 callSkinId and easterEgg flags', () {
      const prefs = SetupPreferences.defaults;
      expect(prefs.callSkinId, CallScreenSkin.defaultId);
      expect(prefs.easterEggUnlocked, isFalse);
      expect(prefs.easterEggEnabled, isFalse);
    });

    test(
        'persists callSkinId, easterEgg flags, custom and easter-egg personaIds',
        () async {
      final backend = _InMemorySetupBackend();
      final store = SetupPreferencesStore(backend: backend);

      const customPrefs = SetupPreferences(
        personaId: 'custom_1760529600000',
        ringtoneId: 'modern1',
        delaySeconds: 30,
        scriptLanguage: 'ceb',
        localeOverride: 'ceb',
        ringingTimeoutSeconds: 35,
        autoEndOnVoiceComplete: true,
        callSkinId: CallScreenSkin.ios,
        easterEggUnlocked: true,
        easterEggEnabled: true,
      );

      await store.save(customPrefs);
      expect(await SetupPreferencesStore(backend: backend).load(), customPrefs);

      const easterPrefs = SetupPreferences(
        personaId: 'tita_marites',
        callSkinId: CallScreenSkin.android,
        easterEggUnlocked: true,
        easterEggEnabled: true,
      );
      await store.save(easterPrefs);
      expect(await SetupPreferencesStore(backend: backend).load(), easterPrefs);
    });

    test('validates custom_* IDs strictly and rejects invalid v2.2 values', () {
      expect(SetupPreferences.isValidPersonaId('riley_morgan'), isTrue);
      expect(SetupPreferences.isValidPersonaId('tita_marites'), isTrue);
      expect(SetupPreferences.isValidPersonaId('lechon_express'), isTrue);
      expect(SetupPreferences.isValidPersonaId('sinulog_rescue'), isTrue);
      expect(SetupPreferences.isValidPersonaId('custom_1760529600000'), isTrue);
      expect(SetupPreferences.isValidPersonaId('custom_ate-grace_1'), isTrue);

      expect(SetupPreferences.isValidPersonaId(null), isFalse);
      expect(SetupPreferences.isValidPersonaId(''), isFalse);
      expect(SetupPreferences.isValidPersonaId('custom_'), isFalse);
      expect(SetupPreferences.isValidPersonaId('custom_   '), isFalse);
      expect(SetupPreferences.isValidPersonaId('custom_with space'), isFalse);
      expect(SetupPreferences.isValidPersonaId('unknown_id'), isFalse);

      final decoded = SetupPreferences.decode(
        jsonEncode({
          'persona_id': 'custom_',
          'call_skin_id': 'invalid_skin',
          'easter_egg_unlocked': 'yes',
          'easter_egg_enabled': 1,
        }),
      );
      expect(decoded.personaId, SetupPreferences.defaultPersonaId);
      expect(decoded.callSkinId, CallScreenSkin.defaultId);
      expect(decoded.easterEggUnlocked, isFalse);
      expect(decoded.easterEggEnabled, isFalse);

      // Corrupt JSON with easter_egg_unlocked: false and easter_egg_enabled: true
      // must clamp easterEggEnabled to false in both fromJson and sanitized().
      final clampedJson = SetupPreferences.decode(
        jsonEncode({
          'easter_egg_unlocked': false,
          'easter_egg_enabled': true,
        }),
      );
      expect(clampedJson.easterEggUnlocked, isFalse);
      expect(clampedJson.easterEggEnabled, isFalse);

      final clampedSanitized = const SetupPreferences(
        easterEggUnlocked: false,
        easterEggEnabled: true,
      ).sanitized();
      expect(clampedSanitized.easterEggUnlocked, isFalse);
      expect(clampedSanitized.easterEggEnabled, isFalse);
    });

    test('decodes legacy v1/v2 JSON payloads cleanly with v2.2 defaults', () {
      final legacyV1 = jsonEncode({
        'persona_id': 'landlord',
        'ringtone_id': 'classic',
        'delay_seconds': 60,
        'script_language': 'tl',
        'locale_override': 'tl',
      });
      final decodedV1 = SetupPreferences.decode(legacyV1);
      expect(decodedV1.personaId, 'landlord');
      expect(decodedV1.ringtoneId, 'classic');
      expect(decodedV1.delaySeconds, 60);
      expect(decodedV1.scriptLanguage, 'tl');
      expect(decodedV1.localeOverride, 'tl');
      expect(decodedV1.ringingTimeoutSeconds, 0);
      expect(decodedV1.autoEndOnVoiceComplete, isFalse);
      expect(decodedV1.callSkinId, CallScreenSkin.ghostbuster);
      expect(decodedV1.easterEggUnlocked, isFalse);
      expect(decodedV1.easterEggEnabled, isFalse);

      final legacyV2 = jsonEncode({
        'persona_id': 'work_boss',
        'ringtone_id': 'modern2',
        'delay_seconds': 180,
        'script_language': 'ceb',
        'locale_override': null,
        'ringing_timeout_seconds': 60,
        'auto_end_on_voice_complete': true,
      });
      final decodedV2 = SetupPreferences.decode(legacyV2);
      expect(decodedV2.personaId, 'work_boss');
      expect(decodedV2.ringingTimeoutSeconds, 60);
      expect(decodedV2.autoEndOnVoiceComplete, isTrue);
      expect(decodedV2.callSkinId, CallScreenSkin.ghostbuster);
      expect(decodedV2.easterEggUnlocked, isFalse);
      expect(decodedV2.easterEggEnabled, isFalse);
    });

    test('personaForId resolves built-in, easter-egg, and custom personas', () {
      expect(SetupPreferences.personaForId('landlord').id, 'landlord');
      expect(
          SetupPreferences.personaForId('lechon_express').id, 'lechon_express');

      const custom = CallerPersona(
        id: 'custom_42',
        name: 'Ate Lyn',
        number: '+63 917 555 0142',
        isCustom: true,
      );
      expect(
        SetupPreferences.personaForId('custom_42',
            customPersonas: const [custom]),
        custom,
      );
      expect(
        SetupPreferences.personaForId('custom_missing',
            customPersonas: const [custom]).id,
        CallerPersona.defaultPersona.id,
      );
    });

    test('round-trips v2.2 preferences via SharedPreferencesSetupBackend',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = SetupPreferencesStore();
      const prefs = SetupPreferences(
        personaId: 'custom_999',
        callSkinId: CallScreenSkin.android,
        easterEggUnlocked: true,
        easterEggEnabled: false,
      );

      await store.save(prefs);
      final reloaded = await SetupPreferencesStore().load();
      expect(reloaded, prefs);
    });
  });
}
