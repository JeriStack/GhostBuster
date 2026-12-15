/// Call lifecycle phases for simulated calls in GhostBuster.
enum CallLifecycleState {
  /// User is configuring simulated call triggers, delay, and persona.
  configuration,

  /// Stealth countdown timer is running before call triggers.
  countdown,

  /// Incoming call screen is displayed and simulated ringing is active.
  ringing,

  /// User answered call; simulated call timer is counting up and dialogue audio plays.
  active,

  /// Call was declined, ended, or timed out.
  ended,
}

/// Representation of a caller persona profile.
class CallerPersona {
  static const String customIdPrefix = 'custom_';
  static final RegExp _customIdPattern =
      RegExp(r'^custom_[A-Za-z0-9_-]{1,64}$');
  static final RegExp _leadingPunctuationPattern =
      RegExp(r'^[\p{P}\p{S}]+', unicode: true);

  /// Curated, high-contrast avatar background colors (ARGB) aligned with
  /// GhostBuster's visual palette (each passes WCAG AA with white foreground).
  static const List<int> avatarColorPalette = [
    0xFF2E7A46, // Ghost Forest Green
    0xFF1F6E7A, // Deep Teal
    0xFF2B5B84, // Slate Blue
    0xFF5B4B8A, // Twilight Indigo
    0xFF8C4A6B, // Plum Rose
    0xFFA65826, // Warm Terracotta
    0xFF9E3B3B, // Crimson Clay
    0xFF4A5D52, // Stealth Moss
  ];

  final String id;
  final String name;
  final String number;
  final String? audioTrackAsset;
  final String? relationship;
  final int? avatarColorValue;
  final String? avatarImagePath;
  final String? avatarBadge;
  final String? defaultRingtoneId;
  final bool isCustom;
  final bool isEasterEgg;
  final String? presetScriptEn;
  final String? presetScriptTl;
  final String? presetScriptCeb;

  const CallerPersona({
    required this.id,
    required this.name,
    required this.number,
    this.audioTrackAsset,
    this.relationship,
    this.avatarColorValue,
    this.avatarImagePath,
    this.avatarBadge,
    this.defaultRingtoneId,
    this.isCustom = false,
    this.isEasterEgg = false,
    this.presetScriptEn,
    this.presetScriptTl,
    this.presetScriptCeb,
  });

  /// Returns [avatarBadge] when non-empty, otherwise 1–2 uppercase initials
  /// extracted cleanly from [name].
  String get displayInitials {
    final badge = avatarBadge?.trim();
    if (badge != null && badge.isNotEmpty) {
      return badge;
    }
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final tokens = trimmed
        .split(RegExp(r'\s+'))
        .map((part) => part.replaceFirst(_leadingPunctuationPattern, ''))
        .where((part) => part.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return '?';
    }
    final first = String.fromCharCode(tokens.first.runes.first);
    if (tokens.length == 1) {
      return first.toUpperCase();
    }
    final second = String.fromCharCode(tokens[1].runes.first);
    return '$first$second'.toUpperCase();
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Returns the preset escape script for [languageCode] (`en`, `tl`, `ceb`),
  /// falling back to English when a locale-specific script is absent, or `null`
  /// if this persona defines no preset scripts.
  String? presetScriptFor(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'tl':
        return _nonEmpty(presetScriptTl) ?? _nonEmpty(presetScriptEn);
      case 'ceb':
        return _nonEmpty(presetScriptCeb) ?? _nonEmpty(presetScriptEn);
      case 'en':
      default:
        return _nonEmpty(presetScriptEn) ??
            _nonEmpty(presetScriptTl) ??
            _nonEmpty(presetScriptCeb);
    }
  }

  CallerPersona copyWith({
    String? id,
    String? name,
    String? number,
    String? audioTrackAsset,
    bool clearAudioTrackAsset = false,
    String? relationship,
    bool clearRelationship = false,
    int? avatarColorValue,
    bool clearAvatarColorValue = false,
    String? avatarImagePath,
    bool clearAvatarImagePath = false,
    String? avatarBadge,
    bool clearAvatarBadge = false,
    String? defaultRingtoneId,
    bool clearDefaultRingtoneId = false,
    bool? isCustom,
    bool? isEasterEgg,
    String? presetScriptEn,
    bool clearPresetScriptEn = false,
    String? presetScriptTl,
    bool clearPresetScriptTl = false,
    String? presetScriptCeb,
    bool clearPresetScriptCeb = false,
  }) {
    return CallerPersona(
      id: id ?? this.id,
      name: name ?? this.name,
      number: number ?? this.number,
      audioTrackAsset: clearAudioTrackAsset
          ? null
          : (audioTrackAsset ?? this.audioTrackAsset),
      relationship:
          clearRelationship ? null : (relationship ?? this.relationship),
      avatarColorValue: clearAvatarColorValue
          ? null
          : (avatarColorValue ?? this.avatarColorValue),
      avatarImagePath: clearAvatarImagePath
          ? null
          : (avatarImagePath ?? this.avatarImagePath),
      avatarBadge: clearAvatarBadge ? null : (avatarBadge ?? this.avatarBadge),
      defaultRingtoneId: clearDefaultRingtoneId
          ? null
          : (defaultRingtoneId ?? this.defaultRingtoneId),
      isCustom: isCustom ?? this.isCustom,
      isEasterEgg: isEasterEgg ?? this.isEasterEgg,
      presetScriptEn:
          clearPresetScriptEn ? null : (presetScriptEn ?? this.presetScriptEn),
      presetScriptTl:
          clearPresetScriptTl ? null : (presetScriptTl ?? this.presetScriptTl),
      presetScriptCeb: clearPresetScriptCeb
          ? null
          : (presetScriptCeb ?? this.presetScriptCeb),
    );
  }

  static const String noContactId = 'no_contact';

  static const CallerPersona noContactPersona = CallerPersona(
    id: noContactId,
    name: '',
    number: '',
  );

  static const CallerPersona defaultPersona = CallerPersona(
    id: 'riley_morgan',
    name: 'Riley Morgan',
    number: '+1 (555) 234-5678',
    audioTrackAsset: 'assets/audio/peer_mom.mp3',
  );

  static const List<CallerPersona> defaultPersonas = [
    defaultPersona,
    CallerPersona(
      id: 'landlord',
      name: 'Landlord (Maintenance)',
      number: '+1 (555) 876-5432',
      audioTrackAsset: 'assets/audio/peer_landlord.mp3',
    ),
    CallerPersona(
      id: 'work_boss',
      name: 'Office Dispatch',
      number: '+1 (555) 432-1098',
      audioTrackAsset: null,
    ),
  ];

  /// Unlockable Hacktoberfest Cebu 2026 comedy presets (clearly fictional,
  /// non-impersonating callers using reserved `555` subscriber numbers).
  static const List<CallerPersona> easterEggPersonas = [
    CallerPersona(
      id: 'tita_marites',
      name: 'Tita Marites',
      number: '+63 917 555 0199',
      relationship: 'Neighborhood Intel',
      avatarColorValue: 0xFF8C4A6B,
      avatarBadge: '☕',
      isEasterEgg: true,
      presetScriptEn:
          "Hold everything—stop what you're doing! I need you outside right now for an urgent barangay update. Tell everyone you have to take this!",
      presetScriptTl:
          'Uy, saglit lang! Lumabas ka muna ngayon na—may breaking news ako mula sa kanto na hindi pwedeng i-chat. Sabihin mo emergency!',
      presetScriptCeb:
          'Oy, gawas sa kadiyot bi! Naa koy init kaayo nga balita gikan sa silingan nga di gyud pwede i-message. Ingna sila nga urgent gyud ni!',
    ),
    CallerPersona(
      id: 'lechon_express',
      name: 'Lechon Delivery',
      number: '+63 932 555 0144',
      relationship: 'Cebu Priority',
      avatarColorValue: 0xFFA65826,
      avatarBadge: '🍖',
      isEasterEgg: true,
      presetScriptEn:
          "Sir/Ma'am, I'm right outside the gate with your crispy Carcar lechon! The skin is still crackling—please come claim it before it gets cold!",
      presetScriptTl:
          'Boss, nandito na ako sa gate dala ang mainit at malutong na lechon Cebu! Kunin mo na agad bago mawala ang lutong ng balat!',
      presetScriptCeb:
          'Boss, naa na ko diri sa gawas dala ang init ug kagumkom nga lechon gikan Carcar! Gawas na dayon kay hapit na mabugnaw ang panit!',
    ),
    CallerPersona(
      id: 'sinulog_rescue',
      name: 'Cebu Traffic Rescue',
      number: '+63 928 555 0177',
      relationship: 'Banilad Gridlock',
      avatarColorValue: 0xFF1F6E7A,
      avatarBadge: '🚕',
      isEasterEgg: true,
      presetScriptEn:
          "Your ride just beat the Banilad-Talamban traffic and I'm double-parked right outside! Step out now before the enforcer waves me away!",
      presetScriptTl:
          'Nakalusot na ako sa traffic ng Banilad at naka-hazard na ako sa labas! Lumabas ka na ngayon bago pa ako paalisin dito!',
      presetScriptCeb:
          'Nakalusot na gyud ko sa traffic sa Banilad ug nag-hazard na ko diri sa gawas! Gawas na dayon kay basin sitahon ta sa enforcer!',
    ),
  ];

  /// Whether [id] matches one of [defaultPersonas].
  static bool isBuiltInId(String id) {
    for (final persona in defaultPersonas) {
      if (persona.id == id) return true;
    }
    return false;
  }

  /// Whether [id] matches one of [easterEggPersonas].
  static bool isEasterEggId(String id) {
    for (final persona in easterEggPersonas) {
      if (persona.id == id) return true;
    }
    return false;
  }

  /// Whether [id] belongs to a built-in or easter-egg preset that cannot be
  /// overwritten or deleted as a custom caller.
  static bool isProtectedId(String id) => isBuiltInId(id) || isEasterEggId(id);

  /// Whether [id] is a well-formed custom caller ID (`custom_<alnum/_/- >`).
  static bool isValidCustomId(String? id) =>
      id != null && _customIdPattern.hasMatch(id);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CallerPersona &&
          other.id == id &&
          other.name == name &&
          other.number == number &&
          other.audioTrackAsset == audioTrackAsset &&
          other.relationship == relationship &&
          other.avatarColorValue == avatarColorValue &&
          other.avatarImagePath == avatarImagePath &&
          other.avatarBadge == avatarBadge &&
          other.defaultRingtoneId == defaultRingtoneId &&
          other.isCustom == isCustom &&
          other.isEasterEgg == isEasterEgg &&
          other.presetScriptEn == presetScriptEn &&
          other.presetScriptTl == presetScriptTl &&
          other.presetScriptCeb == presetScriptCeb;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        number,
        audioTrackAsset,
        relationship,
        avatarColorValue,
        avatarImagePath,
        avatarBadge,
        defaultRingtoneId,
        isCustom,
        isEasterEgg,
        presetScriptEn,
        presetScriptTl,
        presetScriptCeb,
      );
}

/// Visual style choices for the simulated incoming and active call screens.
class CallScreenSkin {
  CallScreenSkin._();

  static const String ghostbuster = 'ghostbuster';
  static const String android = 'android';
  static const String ios = 'ios';
  static const String defaultId = ghostbuster;

  /// Stable display order for the call screen style picker.
  static const List<String> ids = [
    ghostbuster,
    android,
    ios,
  ];

  /// Whether [id] is a supported call screen skin identifier.
  static bool isValid(String id) => ids.contains(id);
}

/// Ringtone choices offered on the setup screen, mapped to bundled asset paths.
///
/// Only licensed audio may be placed at these paths (see assets/audio/README.md).
/// A missing file is handled safely: the call screen still appears, silently.
class RingtoneOption {
  RingtoneOption._();

  static const String defaultId = 'telephone';

  static const Map<String, String> assetPaths = {
    'telephone': 'assets/audio/ringtone_telephone.mp3',
    'ringing': 'assets/audio/ringtone_ringing.mp3',
    'classic': 'assets/audio/ringtone_classic.mp3',
    'modern1': 'assets/audio/ringtone_modern1.mp3',
    'modern2': 'assets/audio/ringtone_modern2.mp3',
  };

  /// Stable display order for the ringtone picker.
  static const List<String> ids = [
    'telephone',
    'ringing',
    'classic',
    'modern1',
    'modern2',
  ];

  /// Asset path for [id], falling back to the default ringtone.
  static String assetFor(String id) => assetPaths[id] ?? assetPaths[defaultId]!;
}

/// State model tracking the current simulated call session.
class CallSession {
  final CallLifecycleState state;
  final CallerPersona persona;
  final int countdownSeconds;
  final int remainingCountdown;
  final String languageCode;
  final String situationText;
  final String voiceScriptText;
  final int activeDurationSeconds;
  final bool isMuted;
  final bool isSpeakerOn;
  final String ringtoneId;

  /// Id of the selected user-recorded voice scenario, or null to use the
  /// persona's bundled [CallerPersona.audioTrackAsset].
  final String? selectedVoiceScenarioId;

  /// Absolute device file path of the selected recording, when one is chosen.
  /// Takes precedence over the persona's bundled asset during a call.
  final String? selectedVoiceFilePath;

  /// Display name of the selected user-recorded voice scenario, if known.
  final String? selectedVoiceScenarioName;

  /// Seconds before an unanswered incoming call automatically times out.
  ///
  /// `0` disables automatic timeout ("Never"). Valid non-zero values fall in
  /// `[minRingingTimeoutSeconds, maxRingingTimeoutSeconds]`.
  final int ringingTimeoutSeconds;

  /// Whether an active call automatically ends when peer/recorded voice audio
  /// completes naturally.
  final bool autoEndOnVoiceComplete;

  /// Visual call screen skin identifier (`ghostbuster`, `android`, `ios`).
  final String callSkinId;

  static const String _defaultScriptEn =
      'Hey, can you call me? I need a reason to step out.';
  static const String _defaultScriptTl =
      'Uy, puwede mo ba akong tawagan? Kailangan ko ng dahilan para makalabas.';
  static const String _defaultScriptCeb =
      'Uy, matawagan ko nimo? Kinahanglan kog rason para makagawas.';

  /// Default escape scripts keyed by supported script language code.
  static const Map<String, String> defaultScriptsByLanguage = {
    'en': _defaultScriptEn,
    'tl': _defaultScriptTl,
    'ceb': _defaultScriptCeb,
  };

  /// Returns the default escape script for [languageCode] (`en`, `tl`, `ceb`),
  /// falling back to English for unknown codes.
  static String defaultScriptForLanguage(String languageCode) =>
      defaultScriptsByLanguage[languageCode.toLowerCase()] ?? _defaultScriptEn;

  /// Whether [text] matches any of the built-in localized default scripts.
  static bool isDefaultScript(String text) {
    final trimmed = text.trim();
    return defaultScriptsByLanguage.values.any(
      (script) => script == text || script == trimmed,
    );
  }

  static const int defaultRingingTimeoutSeconds = 0;
  static const int minRingingTimeoutSeconds = 15;
  static const int maxRingingTimeoutSeconds = 120;
  static const List<int> ringingTimeoutPresets = [0, 20, 35, 60];

  /// Whether [seconds] is `0` (Never) or within `[15, 120]`.
  static bool isValidRingingTimeout(int? seconds) =>
      seconds != null &&
      (seconds == 0 ||
          (seconds >= minRingingTimeoutSeconds &&
              seconds <= maxRingingTimeoutSeconds));

  const CallSession({
    this.state = CallLifecycleState.configuration,
    this.persona = CallerPersona.defaultPersona,
    this.countdownSeconds = 10,
    this.remainingCountdown = 10,
    this.languageCode = 'en',
    this.situationText = '',
    this.voiceScriptText = _defaultScriptEn,
    this.activeDurationSeconds = 0,
    this.isMuted = false,
    this.isSpeakerOn = false,
    this.ringtoneId = RingtoneOption.defaultId,
    this.selectedVoiceScenarioId,
    this.selectedVoiceFilePath,
    this.selectedVoiceScenarioName,
    this.ringingTimeoutSeconds = defaultRingingTimeoutSeconds,
    this.autoEndOnVoiceComplete = false,
    this.callSkinId = CallScreenSkin.defaultId,
  });

  CallSession copyWith({
    CallLifecycleState? state,
    CallerPersona? persona,
    int? countdownSeconds,
    int? remainingCountdown,
    String? languageCode,
    String? situationText,
    String? voiceScriptText,
    int? activeDurationSeconds,
    bool? isMuted,
    bool? isSpeakerOn,
    String? ringtoneId,
    String? selectedVoiceScenarioId,
    String? selectedVoiceFilePath,
    String? selectedVoiceScenarioName,
    bool clearSelectedVoiceScenarioName = false,
    bool clearSelectedVoice = false,
    int? ringingTimeoutSeconds,
    bool? autoEndOnVoiceComplete,
    String? callSkinId,
  }) {
    return CallSession(
      state: state ?? this.state,
      persona: persona ?? this.persona,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      remainingCountdown: remainingCountdown ?? this.remainingCountdown,
      languageCode: languageCode ?? this.languageCode,
      situationText: situationText ?? this.situationText,
      voiceScriptText: voiceScriptText ?? this.voiceScriptText,
      activeDurationSeconds:
          activeDurationSeconds ?? this.activeDurationSeconds,
      isMuted: isMuted ?? this.isMuted,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      ringtoneId: ringtoneId ?? this.ringtoneId,
      selectedVoiceScenarioId: clearSelectedVoice
          ? null
          : (selectedVoiceScenarioId ?? this.selectedVoiceScenarioId),
      selectedVoiceFilePath: clearSelectedVoice
          ? null
          : (selectedVoiceFilePath ?? this.selectedVoiceFilePath),
      selectedVoiceScenarioName:
          (clearSelectedVoice || clearSelectedVoiceScenarioName)
              ? null
              : (selectedVoiceScenarioName ?? this.selectedVoiceScenarioName),
      ringingTimeoutSeconds:
          ringingTimeoutSeconds ?? this.ringingTimeoutSeconds,
      autoEndOnVoiceComplete:
          autoEndOnVoiceComplete ?? this.autoEndOnVoiceComplete,
      callSkinId: callSkinId ?? this.callSkinId,
    );
  }
}

/// Architectural alias for CallLifecycleState.
typedef CallState = CallLifecycleState;
