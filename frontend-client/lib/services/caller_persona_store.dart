import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/call_state.dart';

/// Result of a serialized [CallerPersonaStore.upsertDetailed] mutation.
@immutable
class CallerPersonaUpsertResult {
  final List<CallerPersona> personas;
  final CallerPersona? saved;
  final bool created;

  const CallerPersonaUpsertResult({
    required this.personas,
    this.saved,
    this.created = false,
  });

  bool get didSave => saved != null;
}

/// Result of a serialized [CallerPersonaStore.deleteDetailed] mutation.
@immutable
class CallerPersonaDeleteResult {
  final List<CallerPersona> personas;
  final bool deleted;

  const CallerPersonaDeleteResult({
    required this.personas,
    required this.deleted,
  });
}

/// Abstract key/value backend for persisted custom caller personas.
///
/// Injectable so unit tests can supply an in-memory map instead of real
/// `shared_preferences` platform channels.
abstract class CallerPersonaBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Default backend backed by `shared_preferences`.
class SharedPreferencesCallerPersonaBackend implements CallerPersonaBackend {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
}

/// Corruption-tolerant local store for user-created custom [CallerPersona]s.
///
/// Custom callers are persisted as a JSON array under [storageKey]. Built-in
/// and Easter Egg presets are never stored here and cannot be overwritten or
/// deleted through this store. All operations degrade gracefully on corrupt
/// payloads or backend failures rather than throwing.
class CallerPersonaStore {
  static const String storageKey = 'ghostbuster.custom_callers.v1';

  /// Maximum number of custom caller personas that may be persisted.
  static const int maxCustomCallers = 20;

  static const int maxNameLength = 60;
  static const int maxNumberLength = 32;
  static const int maxRelationshipLength = 40;
  static const int maxAvatarImagePathLength = 2048;
  static const int maxBadgeLength = 8;
  static const int maxScriptLength = 500;

  static final RegExp _stripControlCharsPattern =
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');
  static final RegExp _whitespaceControlPattern = RegExp(r'[\r\n\t]+');
  static final RegExp _multiSpacePattern = RegExp(r' {2,}');

  final CallerPersonaBackend _backend;
  final DateTime Function() _clock;
  Future<void> _mutationTail = Future<void>.value();

  CallerPersonaStore({
    CallerPersonaBackend? backend,
    DateTime Function()? clock,
  })  : _backend = backend ?? SharedPreferencesCallerPersonaBackend(),
        _clock = clock ?? DateTime.now;

  Future<T> _enqueueMutation<T>(Future<T> Function() action) {
    final previous = _mutationTail;
    final completer = Completer<void>();
    _mutationTail = completer.future;
    return previous.then((_) async {
      try {
        return await action();
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });
  }

  Future<List<CallerPersona>> _readStrict() async {
    final raw = await _backend.read(storageKey);
    return List<CallerPersona>.of(decodeList(raw));
  }

  Future<List<CallerPersona>> _writeStrict(
    List<CallerPersona> personas,
  ) async {
    final sanitized = _sanitizeList(personas);
    await _backend.write(storageKey, encodeList(sanitized));
    return sanitized;
  }

  /// Loads all valid custom caller personas from storage.
  ///
  /// Corrupt payloads or malformed individual entries are skipped safely so
  /// valid custom callers remain intact. Returns an empty list on read errors.
  Future<List<CallerPersona>> load() async {
    try {
      return await _readStrict();
    } catch (error) {
      debugPrint('[CallerPersonaStore] Failed to load custom callers: $error');
      return <CallerPersona>[];
    }
  }

  /// Sanitizes and persists [personas], enforcing all store guardrails:
  /// - drops entries with blank names, invalid IDs, or protected built-in/Easter Egg IDs
  /// - generates unique `custom_<timestamp>` IDs for blank IDs
  /// - trims/sanitizes text fields and forces `isCustom: true, isEasterEgg: false`
  /// - deduplicates by ID and caps at [maxCustomCallers]
  ///
  /// Never throws on backend write failures.
  Future<void> saveAll(List<CallerPersona> personas) async {
    try {
      await _writeStrict(personas);
    } catch (error) {
      debugPrint('[CallerPersonaStore] Failed to save custom callers: $error');
    }
  }

  /// Serialized create/update returning the persisted list plus mutation status.
  ///
  /// Rethrows backend read/write failures without overwriting existing storage.
  Future<CallerPersonaUpsertResult> upsertDetailed(CallerPersona persona) {
    return _enqueueMutation<CallerPersonaUpsertResult>(() async {
      final all = await _readStrict();
      final trimmedName = sanitizeSingleLine(persona.name, maxNameLength);
      if (trimmedName.isEmpty) {
        return CallerPersonaUpsertResult(personas: all);
      }

      final rawId = persona.id.trim();
      if (rawId.isNotEmpty &&
          (CallerPersona.isProtectedId(rawId) ||
              !CallerPersona.isValidCustomId(rawId))) {
        return CallerPersonaUpsertResult(personas: all);
      }

      final existingIds = all.map((p) => p.id).toSet();
      final resolvedId = rawId.isEmpty ? _generateUniqueId(existingIds) : rawId;
      final sanitized = sanitizeCustomPersona(persona, resolvedId: resolvedId);
      if (sanitized == null) {
        return CallerPersonaUpsertResult(personas: all);
      }

      final index = all.indexWhere((p) => p.id == sanitized.id);
      final created = index < 0;
      if (index >= 0) {
        all[index] = sanitized;
      } else {
        if (all.length >= maxCustomCallers) {
          return CallerPersonaUpsertResult(personas: all);
        }
        all.add(sanitized);
      }

      final persisted = await _writeStrict(all);
      return CallerPersonaUpsertResult(
        personas: persisted,
        saved: sanitized,
        created: created,
      );
    });
  }

  /// Creates or updates a custom caller persona and persists the updated list.
  ///
  /// Guardrails:
  /// - Refuses blank names, invalid IDs, or protected built-in/Easter Egg IDs
  ///   (returns the existing list unchanged without writing).
  /// - Generates a unique `custom_<timestamp>` ID when [persona.id] is blank.
  /// - Allows updating an existing custom caller even when at
  ///   [maxCustomCallers], but refuses adding a new caller beyond the limit.
  /// - Always forces `isCustom: true, isEasterEgg: false` on persisted entries.
  /// - Aborts and rethrows on backend read/write errors so existing persisted
  ///   callers are never overwritten by a transient failure.
  Future<List<CallerPersona>> upsert(CallerPersona persona) async =>
      (await upsertDetailed(persona)).personas;

  /// Serialized delete returning the persisted list plus whether [id] existed.
  ///
  /// Rethrows backend read/write failures without overwriting existing storage.
  Future<CallerPersonaDeleteResult> deleteDetailed(String id) {
    return _enqueueMutation<CallerPersonaDeleteResult>(() async {
      final trimmedId = id.trim();
      final all = await _readStrict();
      if (trimmedId.isEmpty ||
          CallerPersona.isProtectedId(trimmedId) ||
          !CallerPersona.isValidCustomId(trimmedId)) {
        return CallerPersonaDeleteResult(personas: all, deleted: false);
      }
      final index = all.indexWhere((p) => p.id == trimmedId);
      if (index < 0) {
        return CallerPersonaDeleteResult(personas: all, deleted: false);
      }
      all.removeAt(index);
      final persisted = await _writeStrict(all);
      return CallerPersonaDeleteResult(personas: persisted, deleted: true);
    });
  }

  /// Deletes a custom caller persona by [id] and persists the updated list.
  ///
  /// Refuses to delete built-in or Easter Egg personas (and ignores blank,
  /// invalid, or unknown IDs), returning the existing list unchanged without
  /// writing. Aborts and rethrows on backend read/write errors.
  Future<List<CallerPersona>> delete(String id) async =>
      (await deleteDetailed(id)).personas;

  String _generateUniqueId(Set<String> existingIds) {
    final base =
        '${CallerPersona.customIdPrefix}${_clock().millisecondsSinceEpoch}';
    if (!existingIds.contains(base)) return base;
    var suffix = 1;
    while (existingIds.contains('${base}_$suffix')) {
      suffix++;
    }
    return '${base}_$suffix';
  }

  List<CallerPersona> _sanitizeList(List<CallerPersona> personas) {
    final result = <CallerPersona>[];
    final seenIds = <String>{};
    for (final persona in personas) {
      if (result.length >= maxCustomCallers) break;
      final rawId = persona.id.trim();
      if (rawId.isNotEmpty &&
          (CallerPersona.isProtectedId(rawId) ||
              !CallerPersona.isValidCustomId(rawId))) {
        continue;
      }
      final resolvedId = rawId.isEmpty ? _generateUniqueId(seenIds) : rawId;
      if (seenIds.contains(resolvedId)) continue;
      final sanitized = sanitizeCustomPersona(persona, resolvedId: resolvedId);
      if (sanitized != null) {
        seenIds.add(sanitized.id);
        result.add(sanitized);
      }
    }
    return result;
  }

  /// Sanitizes a single-line text field by stripping non-whitespace control
  /// characters (`\x00-\x08`, `\x0B`, `\x0C`, `\x0E-\x1F`, `\x7F`), collapsing
  /// newlines/tabs (`\r`, `\n`, `\t`) into single spaces, trimming, and
  /// clamping to [maxRunes] Unicode scalar values.
  static String sanitizeSingleLine(String value, int maxRunes) {
    final cleaned = value
        .replaceAll(_stripControlCharsPattern, '')
        .replaceAll(_whitespaceControlPattern, ' ')
        .replaceAll(_multiSpacePattern, ' ')
        .trim();
    return _clampRunes(cleaned, maxRunes).trim();
  }

  /// Validates and sanitizes a custom [CallerPersona] under [resolvedId].
  ///
  /// Enforces [CallerPersona.isValidCustomId], strips control characters and
  /// newlines on single-line fields, requires opaque `avatarColorValue`
  /// (`0xFF000000..0xFFFFFFFF`) or `null`, and forces `isCustom: true,
  /// isEasterEgg: false`.
  static CallerPersona? sanitizeCustomPersona(
    CallerPersona persona, {
    required String resolvedId,
  }) {
    final id = resolvedId.trim();
    if (id.isEmpty ||
        CallerPersona.isProtectedId(id) ||
        !CallerPersona.isValidCustomId(id)) {
      return null;
    }
    final name = sanitizeSingleLine(persona.name, maxNameLength);
    if (name.isEmpty) {
      return null;
    }
    final number = sanitizeSingleLine(persona.number, maxNumberLength);
    final relationship =
        _optionalSingleLine(persona.relationship, maxRelationshipLength);
    final avatarBadge =
        _optionalSingleLine(persona.avatarBadge, maxBadgeLength);
    final rawRingtone = persona.defaultRingtoneId?.trim();
    final defaultRingtoneId = rawRingtone != null &&
            RingtoneOption.assetPaths.containsKey(rawRingtone)
        ? rawRingtone
        : null;
    final avatarColorValue = _validColorValue(persona.avatarColorValue);
    final avatarImagePath =
        _optionalSingleLine(persona.avatarImagePath, maxAvatarImagePathLength);
    final audioTrackAsset = _optionalSingleLine(persona.audioTrackAsset, 256);
    final presetScriptEn =
        _optionalTrimmed(persona.presetScriptEn, maxScriptLength);
    final presetScriptTl =
        _optionalTrimmed(persona.presetScriptTl, maxScriptLength);
    final presetScriptCeb =
        _optionalTrimmed(persona.presetScriptCeb, maxScriptLength);

    return CallerPersona(
      id: id,
      name: name,
      number: number,
      audioTrackAsset: audioTrackAsset,
      relationship: relationship,
      avatarColorValue: avatarColorValue,
      avatarImagePath: avatarImagePath,
      avatarBadge: avatarBadge,
      defaultRingtoneId: defaultRingtoneId,
      isCustom: true,
      isEasterEgg: false,
      presetScriptEn: presetScriptEn,
      presetScriptTl: presetScriptTl,
      presetScriptCeb: presetScriptCeb,
    );
  }

  static String _clampRunes(String value, int maxRunes) {
    final runes = value.runes;
    if (runes.length <= maxRunes) return value;
    return String.fromCharCodes(runes.take(maxRunes));
  }

  static String? _optionalSingleLine(String? value, int maxRunes) {
    if (value == null) return null;
    final cleaned = sanitizeSingleLine(value, maxRunes);
    return cleaned.isEmpty ? null : cleaned;
  }

  static String? _optionalTrimmed(String? value, int maxRunes) {
    if (value == null) return null;
    final cleaned = value.replaceAll(_stripControlCharsPattern, '').trim();
    final trimmed = _clampRunes(cleaned, maxRunes).trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _validColorValue(int? value) {
    if (value == null) return null;
    if (value < 0xFF000000 || value > 0xFFFFFFFF) return null;
    return value;
  }

  /// Serializes a custom [CallerPersona] to a JSON-compatible map.
  static Map<String, dynamic> toJson(CallerPersona persona) => {
        'id': persona.id,
        'name': persona.name,
        'number': persona.number,
        'audio_track_asset': persona.audioTrackAsset,
        'relationship': persona.relationship,
        'avatar_color_value': persona.avatarColorValue,
        'avatar_image_path': persona.avatarImagePath,
        'avatar_badge': persona.avatarBadge,
        'default_ringtone_id': persona.defaultRingtoneId,
        'is_custom': true,
        'is_easter_egg': false,
        'preset_script_en': persona.presetScriptEn,
        'preset_script_tl': persona.presetScriptTl,
        'preset_script_ceb': persona.presetScriptCeb,
      };

  /// Parses a single JSON object into a sanitized custom [CallerPersona], or
  /// returns `null` if required fields (`id`, `name`) are missing/invalid or
  /// collide with a protected built-in/Easter Egg ID.
  static CallerPersona? fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawName = json['name'];
    if (rawId is! String || rawName is! String) {
      return null;
    }

    final rawNumber = json['number'];
    final rawAudio = json['audio_track_asset'];
    final rawRelationship = json['relationship'];
    final rawColor = json['avatar_color_value'];
    final rawImagePath = json['avatar_image_path'];
    final rawBadge = json['avatar_badge'];
    final rawRingtone = json['default_ringtone_id'];
    final rawScriptEn = json['preset_script_en'];
    final rawScriptTl = json['preset_script_tl'];
    final rawScriptCeb = json['preset_script_ceb'];

    final candidate = CallerPersona(
      id: rawId,
      name: rawName,
      number: rawNumber is String ? rawNumber : '',
      audioTrackAsset: rawAudio is String ? rawAudio : null,
      relationship: rawRelationship is String ? rawRelationship : null,
      avatarColorValue: rawColor is int ? rawColor : null,
      avatarImagePath: rawImagePath is String ? rawImagePath : null,
      avatarBadge: rawBadge is String ? rawBadge : null,
      defaultRingtoneId: rawRingtone is String ? rawRingtone : null,
      isCustom: true,
      isEasterEgg: false,
      presetScriptEn: rawScriptEn is String ? rawScriptEn : null,
      presetScriptTl: rawScriptTl is String ? rawScriptTl : null,
      presetScriptCeb: rawScriptCeb is String ? rawScriptCeb : null,
    );

    return sanitizeCustomPersona(candidate, resolvedId: rawId.trim());
  }

  /// Encodes a list of custom personas to a JSON array string.
  static String encodeList(List<CallerPersona> personas) =>
      jsonEncode(personas.map(toJson).toList());

  /// Decodes a persisted JSON array string, skipping corrupt/protected entries,
  /// deduplicating IDs, and enforcing [maxCustomCallers].
  static List<CallerPersona> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <CallerPersona>[];
      final seenIds = <String>{};
      for (final item in decoded) {
        if (result.length >= maxCustomCallers) break;
        if (item is! Map<String, dynamic>) continue;
        try {
          final parsed = fromJson(item);
          if (parsed != null && seenIds.add(parsed.id)) {
            result.add(parsed);
          }
        } catch (_) {
          // Skip a single malformed entry; keep remaining valid callers.
        }
      }
      return result;
    } catch (_) {
      return const [];
    }
  }
}
