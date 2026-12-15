import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/call_state.dart';
import '../models/voice_scenario.dart';
import '../providers/call_provider.dart';
import '../providers/voice_script_manager_controller.dart';
import '../services/audio_service.dart';
import '../services/caller_persona_store.dart';
import '../services/voice_recorder.dart';
import '../services/voice_scenario_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ghost_logo.dart';
import 'voice_script_manager_screen.dart';

class StealthTriggerScreen extends StatefulWidget {
  const StealthTriggerScreen({
    super.key,
    this.onPreviewCountdown,
    this.audioService,
    this.voiceManagerControllerFactory,
  });

  final void Function(int delaySeconds, String script)? onPreviewCountdown;
  final AudioServiceBase? audioService;
  final VoiceScriptManagerController Function()? voiceManagerControllerFactory;

  /// Pure local offline escape script generator supporting English (`en`),
  /// Tagalog (`tl`), and Cebuano (`ceb`) with zero network requests.
  static String generateOfflineScript({
    required String languageCode,
    String situation = '',
    int variantIndex = 0,
  }) {
    final trimmed = situation.trim();
    final lang = switch (languageCode) {
      'tl' || 'ceb' => languageCode,
      _ => 'en',
    };
    final category = _detectSituationCategory(trimmed);

    if (trimmed.isNotEmpty && category == 'generic') {
      final words = trimmed
          .split(RegExp(r'\W+'))
          .where((word) => word.length > 3)
          .toList();
      if (words.isNotEmpty && variantIndex % 2 == 0) {
        return switch (lang) {
          'tl' =>
            'Uy, tungkol doon sa $trimmed... may biglang nangyari! Kailangan mong lumabas at tawagan ako agad.',
          'ceb' =>
            'Uy, bahin atong $trimmed... naay kalit nga nahitabo! Kinahanglan mogawas ka ug tawagan ko dayon.',
          _ =>
            'Hey, regarding $trimmed... something urgent just came up! Please step out and call me right away.',
        };
      }
    }

    final variants = _offlineScriptTemplates[lang]![category]!;
    return variants[variantIndex % variants.length];
  }

  static String _detectSituationCategory(String situation) {
    final text = situation.toLowerCase();
    const partyWords = [
      'party',
      'drink',
      'bar',
      'club',
      'inuman',
      'barkada',
      'tagay',
      'gimik',
    ];
    if (partyWords.any(text.contains)) return 'party';

    const meetingWords = [
      'meeting',
      'work',
      'boss',
      'office',
      'client',
      'trabaho',
      'opisina',
      'pulong',
    ];
    if (meetingWords.any(text.contains)) return 'meeting';

    const dateWords = ['date', 'dinner', 'lunch', 'ka-date'];
    if (dateWords.any(text.contains)) return 'date';

    return 'generic';
  }

  static const _offlineScriptTemplates = <String, Map<String, List<String>>>{
    'en': {
      'party': [
        'Hey! Are you still at that party? A pipe just burst at home and water is leaking everywhere. You need to come back right now!',
        'Hey, sorry to interrupt your night, but something urgent came up at home. Can you head back right away?',
      ],
      'meeting': [
        'Hi, calling from support. A critical alert just went off on the main server and we need you to step out and review it immediately.',
        'Excuse me, dispatch just called about an urgent delivery at the gate that needs your signature right away.',
      ],
      'date': [
        'Hey! Sorry to interrupt, our roommate locked themselves out in the rain without keys. Can you bring the spare keys home ASAP?',
        'Hi! Mom just called and needs a ride right away. Please step outside and call her back as soon as you can.',
      ],
      'generic': [
        'Hey, can you call me? I need a reason to step out.',
        'Hey, sorry to interrupt — something urgent just came up. Can you step outside and call me back right away?',
      ],
    },
    'tl': {
      'party': [
        'Uy! Nandoon ka pa ba sa party? Pumutok ang tubo sa bahay at bumabaha na rito! Kailangan mo nang umuwi agad!',
        'Uy, pasensya na sa abala pero may biglang emergency sa bahay. Puwede ka bang umuwi na ngayon din?',
      ],
      'meeting': [
        'Magandang araw po, tumatawag mula sa opisina. May emergency sa main server natin at kailangan po kayo agad.',
        'Pasensya na sa istorbo, tumawag ang dispatch. May delivery na kailangan ng pirma ninyo agad bago umalis ang courier.',
      ],
      'date': [
        'Uy! Nandiyan ka pa ba? Tumawag si Mama, kailangan niya ng sundo agad. Lumabas ka muna at tawagan mo siya!',
        'Uy, naiwan ko ang susi sa loob ng bahay at umuulan dito sa labas! Puwede mo ba akong buksan saglit?',
      ],
      'generic': [
        'Uy, puwede mo ba akong tawagan? Kailangan ko ng dahilan para makalabas.',
        'Uy, lumabas ka muna saglit — may importanteng balita na kailangan kong sabihin sa iyo agad.',
      ],
    },
    'ceb': {
      'party': [
        'Uy! Naa pa ka sa party? Nibuto ang tubo sa tubig sa balay ug nagbaha na diri! Kinahanglan mouli ka dayon karon!',
        'Uy, pasensya sa distorbo pero naay kalit nga emergency sa balay. Makapauli ba ka karon dayon?',
      ],
      'meeting': [
        'Maayong adlaw, nanawag ko gikan sa opisina. Naay dakong problema sa atong sistema ug kinahanglan ka namo dayon.',
        'Pasensya sa samok, nanawag ang dispatch kay naay delivery nga kinahanglan og pirma nimo karon dayon.',
      ],
      'date': [
        'Uy! Nanawag si Mama, kinahanglan siya og kuyog karon dayon. Gawas una ug tawagi siya inig kahigayon nimo!',
        'Uy, nabilin akong yawe sa sulod unya nag-ulan diri sa gawas! Mahimo bang mouli ka kadiyot para maablihan?',
      ],
      'generic': [
        'Uy, matawagan ko nimo? Kinahanglan kog rason para makagawas.',
        'Uy, gawas sa una kadiyot — naay importanteng butang nga kinahanglan natong istoryahan dayon.',
      ],
    },
  };

  @override
  State<StealthTriggerScreen> createState() => _StealthTriggerScreenState();
}

class _StealthTriggerScreenState extends State<StealthTriggerScreen> {
  GhostPalette get c => GhostPalette.of(context);

  /// Delay presets offered as quick-pick chips (seconds).
  static const List<int> _delayPresets = [10, 30, 60, 180];

  int _selectedDelay = 10;
  String _selectedRingtone = RingtoneOption.defaultId;
  int _selectedRingingTimeout = CallSession.defaultRingingTimeoutSeconds;
  bool _autoEndOnVoiceComplete = false;
  bool _isPreviewingRingtone = false;
  int _previewSeq = 0;
  AudioServiceBase? _activePreviewAudio;
  StreamSubscription<void>? _previewCompleteSub;
  final List<DateTime> _logoTapTimes = <DateTime>[];

  /// The provider is optional so the screen still works in preview harnesses.
  CallProvider? _readProvider() {
    try {
      return context.read<CallProvider>();
    } catch (_) {
      return null;
    }
  }

  int _activeDelay(CallProvider? provider) {
    if (provider != null && provider.validateDelay(provider.delaySeconds)) {
      return provider.delaySeconds;
    }
    return _selectedDelay;
  }

  String _activeRingtone(CallProvider? provider) =>
      provider?.ringtoneId ?? _selectedRingtone;

  @override
  void initState() {
    super.initState();
    _bindPreviewComplete();
    final provider = _readProvider();
    if (provider != null) {
      _selectedDelay = provider.validateDelay(provider.delaySeconds)
          ? provider.delaySeconds
          : 10;
      _selectedRingtone = provider.ringtoneId;
      _selectedRingingTimeout = provider.ringingTimeoutSeconds;
      _autoEndOnVoiceComplete = provider.autoEndOnVoiceComplete;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _readProvider()?.refreshAudioReadiness();
      });
    }
  }

  @override
  void didUpdateWidget(covariant StealthTriggerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.audioService, oldWidget.audioService)) {
      _bindPreviewComplete();
    }
  }

  @override
  void dispose() {
    final previewSub = _previewCompleteSub;
    _previewCompleteSub = null;
    if (previewSub != null) {
      unawaited(previewSub.cancel());
    }
    _stopRingtonePreview(updateState: false);
    super.dispose();
  }

  void _bindPreviewComplete() {
    final oldSub = _previewCompleteSub;
    _previewCompleteSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    final audio = widget.audioService ?? AudioService();
    try {
      _previewCompleteSub = audio.onPreviewComplete.listen(
        (_) {
          if (!mounted || !_isPreviewingRingtone) return;
          _activePreviewAudio = null;
          setState(() => _isPreviewingRingtone = false);
        },
        onError: (Object _) {},
      );
    } catch (_) {}
  }

  void _toggleRingtonePreview(CallProvider? provider) {
    if (provider?.isCallAudioActive ?? false) {
      _stopRingtonePreview();
      return;
    }
    if (_isPreviewingRingtone) {
      _stopRingtonePreview();
      return;
    }
    final audio = widget.audioService ?? AudioService();
    final seq = ++_previewSeq;
    _activePreviewAudio = audio;
    setState(() => _isPreviewingRingtone = true);
    unawaited(
      _playRingtonePreview(
        audio,
        RingtoneOption.assetFor(_activeRingtone(provider)),
        seq,
      ),
    );
  }

  Future<void> _playRingtonePreview(
    AudioServiceBase audio,
    String assetPath,
    int seq,
  ) async {
    try {
      await audio.playPreviewAsset(assetPath);
    } catch (_) {
      if (mounted && seq == _previewSeq) {
        setState(() => _isPreviewingRingtone = false);
      }
      return;
    }
    if (!mounted || seq != _previewSeq) return;
    if (!audio.isPreviewPlaying && _isPreviewingRingtone) {
      setState(() => _isPreviewingRingtone = false);
    }
  }

  void _stopRingtonePreview({bool updateState = true}) {
    _previewSeq++;
    final audio = _activePreviewAudio;
    _activePreviewAudio = null;
    if (_isPreviewingRingtone) {
      if (updateState && mounted) {
        setState(() => _isPreviewingRingtone = false);
      } else {
        _isPreviewingRingtone = false;
      }
    }
    if (audio != null) {
      unawaited(audio.stopPreview().catchError((Object _) {}));
    }
  }

  String _personaDisplayName(AppLocalizations? l10n, CallerPersona persona) =>
      switch (persona.id) {
        CallerPersona.noContactId =>
          l10n?.setupNoCallerSelected ?? 'No contact selected',
        'landlord' => l10n?.personaLandlord ?? persona.name,
        'work_boss' => l10n?.personaOffice ?? persona.name,
        _ => persona.name,
      };

  String _personaRelationship(AppLocalizations? l10n, CallerPersona persona) {
    switch (persona.id) {
      case CallerPersona.noContactId:
        return l10n?.setupNoCallerHint ?? 'Add a custom caller to get started.';
      case 'landlord':
        return l10n?.personaRelationshipLandlord ?? 'Property manager';
      case 'work_boss':
        return l10n?.personaRelationshipOffice ?? 'Workplace support';
      case 'tita_marites':
        return l10n?.easterEggRelMarites ??
            persona.relationship ??
            'Neighborhood Intel';
      case 'lechon_express':
        return l10n?.easterEggRelLechon ??
            persona.relationship ??
            'Cebu Priority';
      case 'sinulog_rescue':
        return l10n?.easterEggRelTraffic ??
            persona.relationship ??
            'Banilad Gridlock';
    }
    final customRel = persona.relationship?.trim();
    if (customRel != null && customRel.isNotEmpty) return customRel;
    return l10n?.setupEmergencyContact ?? 'Emergency contact';
  }

  String _personaSubtitle(AppLocalizations? l10n, CallerPersona persona) {
    final relationship = _personaRelationship(l10n, persona);
    final number = persona.number.trim();
    return number.isEmpty ? relationship : '$relationship · $number';
  }

  Widget _buildPersonaAvatar(
    CallerPersona persona, {
    double radius = 23,
    double fontSize = 16,
    GhostPalette? palette,
  }) {
    final effectivePalette = palette ?? c;
    final hasCustomColor = persona.avatarColorValue != null;
    final bgColor = hasCustomColor
        ? Color(persona.avatarColorValue!)
        : effectivePalette.avatarFill;
    final fgColor = hasCustomColor ? Colors.white : effectivePalette.avatarIcon;
    final imagePath = persona.avatarImagePath?.trim();
    final hasImage = imagePath != null && imagePath.isNotEmpty;
    final initials = Padding(
      padding: const EdgeInsets.all(4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          persona.displayInitials,
          maxLines: 1,
          style: TextStyle(
            color: fgColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor: bgColor,
      child: persona.id == CallerPersona.noContactId
          ? Icon(Icons.person_add_alt_1_rounded, color: fgColor, size: fontSize)
          : hasImage
              ? ClipOval(
                  child: Image.file(
                    File(imagePath),
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => initials,
                  ),
                )
              : initials,
    );
  }

  Widget _buildTagPill(String label, {required Color color}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.fromBorderSide(
          BorderSide(color: color.withValues(alpha: 0.55)),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  void _handleLogoTap(CallProvider? provider, AppLocalizations? l10n) {
    final now = DateTime.now();
    _logoTapTimes.removeWhere(
      (tap) => now.difference(tap) > const Duration(milliseconds: 2500),
    );
    _logoTapTimes.add(now);
    if (_logoTapTimes.length < 5) return;
    _logoTapTimes.clear();

    unawaited(HapticFeedback.heavyImpact());
    final unlocked = provider?.unlockEasterEgg() ?? false;
    if (unlocked && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l10n?.easterEggUnlockedToast ?? 'Cebu Easter Egg Pack unlocked!',
            ),
          ),
        );
    }
  }

  Future<void> _openCustomCallerForm(
    CallProvider provider, {
    CallerPersona? editing,
    BuildContext? parentContext,
  }) async {
    final hostContext = parentContext ?? context;
    final hostPalette = GhostPalette.of(hostContext);
    final saved = await showModalBottomSheet<bool>(
      context: hostContext,
      isScrollControlled: true,
      backgroundColor: hostPalette.surface,
      showDragHandle: true,
      builder: (_) => _CustomCallerFormSheet(
        provider: provider,
        editing: editing,
      ),
    );
    if (saved == true &&
        editing == null &&
        parentContext != null &&
        parentContext.mounted) {
      Navigator.of(parentContext).pop();
    }
  }

  Future<void> _confirmDeleteCustomCaller(
    CallProvider provider,
    CallerPersona persona, {
    BuildContext? parentContext,
  }) async {
    final hostContext = parentContext ?? context;
    final l10n = AppLocalizations.of(hostContext);
    final confirmed = await showDialog<bool>(
      context: hostContext,
      builder: (dialogContext) {
        final dialogPalette = GhostPalette.of(dialogContext);
        return AlertDialog(
          backgroundColor: dialogPalette.surface,
          title: Text(
            l10n?.callerDeleteConfirmTitle ?? 'Delete custom caller?',
            style: TextStyle(color: dialogPalette.textPrimary),
          ),
          content: Text(
            l10n?.callerDeleteConfirmBody(persona.name) ??
                'Remove ${persona.name} from your saved callers?',
            style: TextStyle(color: dialogPalette.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n?.voiceCancel ?? 'Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_delete_caller_button'),
              style: FilledButton.styleFrom(
                backgroundColor:
                    Theme.of(dialogContext).brightness == Brightness.dark
                        ? const Color(0xFFC5221F)
                        : dialogPalette.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n?.callerDeleteAction ?? 'Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      await provider.deleteCustomPersona(persona.id);
    }
  }

  Future<void> _choosePersona(CallProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showModalBottomSheet<CallerPersona>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
          ),
          child: ListenableBuilder(
            listenable: provider,
            builder: (builderContext, _) {
              final sheetPalette = GhostPalette.of(builderContext);
              final sheetL10n = AppLocalizations.of(builderContext) ?? l10n;
              final personas = provider.availablePersonas;
              final canAddMore = provider.customPersonas.length <
                  CallerPersonaStore.maxCustomCallers;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      sheetL10n?.setupChooseCaller ?? 'Choose caller',
                      style: TextStyle(
                        color: sheetPalette.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: sheetPalette.field,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: sheetPalette.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (personas.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    sheetL10n?.setupNoCallersAvailable ??
                                        "You haven't added any callers yet.",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: sheetPalette.muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              for (var i = 0; i < personas.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    indent: 68,
                                    color: sheetPalette.border,
                                  ),
                                _buildPersonaSheetRow(
                                  sheetContext: sheetContext,
                                  provider: provider,
                                  persona: personas[i],
                                  palette: sheetPalette,
                                  l10n: sheetL10n,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: OutlinedButton.icon(
                      key: const Key('add_custom_caller_button'),
                      onPressed: canAddMore
                          ? () => _openCustomCallerForm(
                                provider,
                                parentContext: sheetContext,
                              )
                          : null,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: sheetPalette.accent,
                        side: BorderSide(color: sheetPalette.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: Text(
                        sheetL10n?.callerAddNew ?? 'Add custom caller',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (chosen != null && mounted) {
      provider.setPersona(chosen);
    }
  }

  Widget _buildPersonaSheetRow({
    required BuildContext sheetContext,
    required CallProvider provider,
    required CallerPersona persona,
    required GhostPalette palette,
    required AppLocalizations? l10n,
  }) {
    final isSelected = persona.id == provider.persona.id;
    return Material(
      color: isSelected
          ? palette.selectedFill.withValues(alpha: 0.65)
          : Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(sheetContext).pop(persona),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _buildPersonaAvatar(
                persona,
                radius: 21,
                fontSize: 15,
                palette: palette,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _personaDisplayName(l10n, persona),
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _personaSubtitle(l10n, persona),
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12.5,
                      ),
                    ),
                    if (persona.isEasterEgg) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildTagPill(
                            l10n?.callerComedyBadge ?? 'Cebu Easter Egg',
                            color: palette.warning,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (persona.isCustom) ...[
                IconButton(
                  key: Key('edit_caller_${persona.id}'),
                  tooltip: l10n?.callerEditTitle ?? 'Edit caller',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.edit_outlined,
                    color: palette.muted,
                    size: 20,
                  ),
                  onPressed: () => _openCustomCallerForm(
                    provider,
                    editing: persona,
                    parentContext: sheetContext,
                  ),
                ),
                IconButton(
                  key: Key('delete_caller_${persona.id}'),
                  tooltip: l10n?.callerDeleteAction ?? 'Delete',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: palette.danger,
                    size: 20,
                  ),
                  onPressed: () => _confirmDeleteCustomCaller(
                    provider,
                    persona,
                    parentContext: sheetContext,
                  ),
                ),
              ],
              if (isSelected)
                Icon(
                  Icons.check_rounded,
                  color: palette.accent,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the Voice Script Manager. A returned scenario is selected as the
  /// voice for the next call; recording is blocked while a call is active.
  Future<void> _openVoiceManager(CallProvider? provider) async {
    _stopRingtonePreview();
    final controller = widget.voiceManagerControllerFactory?.call() ??
        VoiceScriptManagerController(
          recorder: VoiceRecorder(),
          store: VoiceScenarioStore(),
          audio: widget.audioService ?? AudioService(),
        );
    final chosen = await Navigator.of(context).push<VoiceScenario>(
      MaterialPageRoute(
        builder: (_) => VoiceScriptManagerScreen(
          controller: controller,
          selectedScenarioId: provider?.selectedVoiceScenarioId,
          recordingBlocked: provider?.isCallAudioActive ?? false,
        ),
      ),
    );
    controller.dispose();
    if (chosen != null && mounted) {
      provider?.selectRecordedVoice(
        scenarioId: chosen.id,
        filePath: chosen.filePath,
        scenarioName: chosen.name,
      );
    }
  }

  Future<void> _chooseAppLanguage(CallProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final current = provider.localeOverride?.languageCode;
    final options = <(String?, String)>[
      (null, l10n?.languageSystem ?? 'Device language'),
      ('en', l10n?.english ?? 'English'),
      ('tl', l10n?.tagalog ?? 'Tagalog'),
      ('ceb', l10n?.cebuano ?? 'Cebuano / Bisaya'),
    ];
    final picked = await showDialog<(String?,)>(
      context: context,
      builder: (dialogContext) {
        final dialogPalette = GhostPalette.of(dialogContext);
        return SimpleDialog(
          backgroundColor: dialogPalette.surface,
          title: Text(
            l10n?.selectLanguage ?? 'Select Language',
            style: TextStyle(color: dialogPalette.textPrimary),
          ),
          children: [
            for (final (code, label) in options)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop((code,)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(color: dialogPalette.textPrimary),
                        ),
                      ),
                      if (code == current)
                        Icon(Icons.check_rounded, color: dialogPalette.accent),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (picked == null || !mounted) return;
    final code = picked.$1;
    if (code == null) {
      provider.useSystemLocale();
    } else {
      provider.setLocale(Locale(code));
    }
  }

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
        ThemeMode.system => Icons.brightness_auto_outlined,
      };

  Future<void> _chooseTheme(ThemeController controller) async {
    final l10n = AppLocalizations.of(context);
    final options = <(ThemeMode, String)>[
      (ThemeMode.system, l10n?.themeSystem ?? 'Device setting'),
      (ThemeMode.light, l10n?.themeLight ?? 'Light'),
      (ThemeMode.dark, l10n?.themeDark ?? 'Dark'),
    ];
    final picked = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) {
        final dialogPalette = GhostPalette.of(dialogContext);
        return SimpleDialog(
          backgroundColor: dialogPalette.surface,
          title: Text(
            l10n?.theme ?? 'Theme',
            style: TextStyle(color: dialogPalette.textPrimary),
          ),
          children: [
            for (final (mode, label) in options)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(mode),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Icon(
                        _themeIcon(mode),
                        color: dialogPalette.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(color: dialogPalette.textPrimary),
                        ),
                      ),
                      if (mode == controller.mode)
                        Icon(Icons.check_rounded, color: dialogPalette.accent),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (picked != null && mounted) await controller.setMode(picked);
  }

  void _armStealthMode(BuildContext armContext) {
    final l10n = AppLocalizations.of(armContext);
    CallProvider? callProvider;
    try {
      callProvider = armContext.read<CallProvider>();
    } catch (_) {
      callProvider = null;
    }

    if (callProvider != null && !callProvider.hasCaller) {
      ScaffoldMessenger.of(armContext).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.setupCallerRequired ??
                'Add a caller before starting a simulated call.',
          ),
        ),
      );
      return;
    }

    final delay = _activeDelay(callProvider);
    if (callProvider != null) {
      if (!callProvider.validateDelay(delay)) {
        ScaffoldMessenger.of(armContext).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.errorInvalidDelay ??
                  'Invalid delay. Delay must be between 10 and 180 seconds.',
            ),
          ),
        );
        return;
      }
      if (!callProvider.canEditConfiguration) {
        ScaffoldMessenger.of(armContext).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.errorSimulationActive ??
                  'A simulation is already active. Please wait or cancel the current call.',
            ),
          ),
        );
        return;
      }
      _stopRingtonePreview();
      callProvider.setDelaySeconds(delay);
      callProvider.startCountdown(delaySeconds: delay);
    } else {
      _stopRingtonePreview();
    }

    widget.onPreviewCountdown?.call(
      delay,
      callProvider?.voiceScriptText ??
          l10n?.setupScriptExample ??
          CallSession.defaultScriptForLanguage('en'),
    );
  }

  void _enterStealthBlackout(CallProvider provider) {
    final l10n = AppLocalizations.of(context);
    if (!provider.hasCaller) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.setupCallerRequired ??
                'Add a caller before starting a simulated call.',
          ),
        ),
      );
      return;
    }
    if (!provider.canEditConfiguration) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n?.errorSimulationActive ??
                'A simulation is already active. Please wait or cancel the current call.',
          ),
        ),
      );
      return;
    }
    _stopRingtonePreview();
    final delay = _activeDelay(provider);
    if (provider.validateDelay(delay)) {
      provider.setDelaySeconds(delay);
    }
    provider.enterStealthBlackout();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    CallProvider? callProvider;
    try {
      callProvider = context.watch<CallProvider>();
    } catch (_) {
      callProvider = null;
    }
    ThemeController? themeController;
    try {
      themeController = context.watch<ThemeController>();
    } catch (_) {
      themeController = null;
    }

    final persona = callProvider?.hasCaller == true
        ? callProvider!.persona
        : CallerPersona.noContactPersona;
    final isCallActive = callProvider?.isCallAudioActive ?? false;
    final isArmed = callProvider?.isCountdownActive ?? false;
    final selectedDelay = _activeDelay(callProvider);
    final selectedRingtone = _activeRingtone(callProvider);
    final selectedRingingTimeout =
        callProvider?.ringingTimeoutSeconds ?? _selectedRingingTimeout;
    final autoEndOnVoiceComplete =
        callProvider?.autoEndOnVoiceComplete ?? _autoEndOnVoiceComplete;
    final useStackedCompactLayout =
        MediaQuery.textScalerOf(context).scale(1) > 1.35 ||
            MediaQuery.sizeOf(context).width < 350;

    if (isCallActive && _isPreviewingRingtone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isPreviewingRingtone) return;
        _stopRingtonePreview();
      });
    }

    final armLabel = isArmed
        ? (l10n?.setupArmedStatus ?? 'STEALTH MODE ARMED')
        : (l10n?.setupArmButton ?? 'ARM STEALTH MODE');
    final blackoutLabel = l10n?.setupStealthBlackout ?? 'Stealth Blackout';
    final isCustomDelay = !_delayPresets.contains(selectedDelay);

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Compact Header Row
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            key: const Key('ghost_logo_easter_egg_trigger'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _handleLogoTap(callProvider, l10n),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const GhostLogo(width: 26),
                                  const SizedBox(width: 9),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'GhostBuster',
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.3,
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
                      if (callProvider != null)
                        IconButton(
                          tooltip: l10n?.language ?? 'Language',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.translate_rounded,
                            color: c.muted,
                            size: 22,
                          ),
                          onPressed: () => _chooseAppLanguage(callProvider!),
                        ),
                      if (themeController != null)
                        IconButton(
                          tooltip: l10n?.theme ?? 'Theme',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            _themeIcon(themeController.mode),
                            color: c.muted,
                            size: 22,
                          ),
                          onPressed: () => _chooseTheme(themeController!),
                        ),
                    ],
                  ),

                  // 2. CALLER Group
                  _SectionHeader(
                    title: l10n?.setupIncomingCall ?? 'INCOMING CALL',
                    topPadding: 12,
                  ),
                  _GroupedCard(
                    child: Semantics(
                      button: callProvider != null,
                      label: l10n?.setupChooseCaller ?? 'Choose caller',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: callProvider == null
                              ? null
                              : () => _choosePersona(callProvider!),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                _buildPersonaAvatar(
                                  persona,
                                  radius: 23,
                                  fontSize: 16,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _personaDisplayName(l10n, persona),
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _personaSubtitle(l10n, persona),
                                        style: TextStyle(
                                          color: c.muted,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if (persona.isEasterEgg) ...[
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            _buildTagPill(
                                              l10n?.callerComedyBadge ??
                                                  'Cebu Easter Egg',
                                              color: c.warning,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: c.muted,
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 3. DELAY Section
                  _SectionHeader(
                    title: l10n?.setupRingDelay ?? 'RING DELAY',
                  ),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: useStackedCompactLayout
                        ? Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final seconds in _delayPresets)
                                _TimeoutChip(
                                  label: _presetLabel(l10n, seconds),
                                  isSelected: selectedDelay == seconds,
                                  onTap: () => _selectDelay(seconds),
                                ),
                              _TimeoutChip(
                                label: _customDelayLabel(l10n, selectedDelay),
                                isSelected: isCustomDelay,
                                onTap: () =>
                                    _pickCustomDelay(l10n, selectedDelay),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              for (var i = 0;
                                  i < _delayPresets.length;
                                  i++) ...[
                                if (i > 0) const SizedBox(width: 5),
                                Expanded(
                                  child: _SelectionChip(
                                    label: _presetLabel(l10n, _delayPresets[i]),
                                    isSelected:
                                        selectedDelay == _delayPresets[i],
                                    onTap: () => _selectDelay(_delayPresets[i]),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 5),
                              Expanded(
                                flex: isCustomDelay ? 2 : 1,
                                child: _SelectionChip(
                                  label: _customDelayLabel(l10n, selectedDelay),
                                  isSelected: isCustomDelay,
                                  onTap: () =>
                                      _pickCustomDelay(l10n, selectedDelay),
                                ),
                              ),
                            ],
                          ),
                  ),

                  // 4. AUDIO Group
                  _SectionHeader(
                    title:
                        '${l10n?.setupRingtone ?? 'Ringtone'} · ${l10n?.voiceManagerEntry ?? 'Voice scripts'}'
                            .toUpperCase(),
                  ),
                  _GroupedCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Ringtone Row
                        Row(
                          children: [
                            Expanded(
                              child: PopupMenuButton<String>(
                                initialValue: selectedRingtone,
                                tooltip: l10n?.setupRingtone ?? 'Ringtone',
                                onSelected: (value) {
                                  _stopRingtonePreview();
                                  setState(() => _selectedRingtone = value);
                                  callProvider?.setRingtone(value);
                                },
                                color: c.surfaceRaised,
                                itemBuilder: (context) => [
                                  for (final id in RingtoneOption.ids)
                                    PopupMenuItem(
                                      value: id,
                                      child: Text(ringtoneLabel(l10n, id)),
                                    ),
                                ],
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      4,
                                      12,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.notifications_none_rounded,
                                          color: c.muted,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: useStackedCompactLayout
                                              ? Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      l10n?.setupRingtone ??
                                                          'Ringtone',
                                                      style: TextStyle(
                                                        color: c.textPrimary,
                                                        fontSize: 14.5,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      ringtoneLabel(
                                                        l10n,
                                                        selectedRingtone,
                                                      ),
                                                      style: TextStyle(
                                                        color: c.muted,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        l10n?.setupRingtone ??
                                                            'Ringtone',
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: c.textPrimary,
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Flexible(
                                                      child: Text(
                                                        ringtoneLabel(
                                                          l10n,
                                                          selectedRingtone,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        textAlign:
                                                            TextAlign.end,
                                                        style: TextStyle(
                                                          color: c.muted,
                                                          fontSize: 13.5,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: c.muted,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: IconButton(
                                key: const Key('ringtone_preview_button'),
                                tooltip: _isPreviewingRingtone
                                    ? (l10n?.setupStopRingtonePreview ??
                                        'Stop ringtone preview')
                                    : (l10n?.setupPreviewRingtone ??
                                        'Preview ringtone'),
                                onPressed: isCallActive
                                    ? null
                                    : () => _toggleRingtonePreview(
                                          callProvider,
                                        ),
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                icon: Icon(
                                  _isPreviewingRingtone
                                      ? Icons.stop_circle_outlined
                                      : Icons.play_circle_outline_rounded,
                                  color: isCallActive
                                      ? c.muted.withValues(alpha: 0.4)
                                      : (_isPreviewingRingtone
                                          ? c.accent
                                          : c.muted),
                                  size: 22,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 48,
                          color: c.border,
                        ),
                        // Voice Recording Row
                        _VoiceScriptEntry(
                          callProvider: callProvider,
                          onOpen: () => _openVoiceManager(callProvider),
                        ),
                        // Conditional Easter Egg Row
                        if (callProvider != null &&
                            callProvider.easterEggUnlocked) ...[
                          Divider(
                            height: 1,
                            thickness: 1,
                            indent: 48,
                            color: c.border,
                          ),
                          Padding(
                            key: const Key('easter_egg_pack_card'),
                            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.celebration_rounded,
                                  color: c.warning,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n?.easterEggPackTitle ??
                                            'Cebu Comedy Pack',
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        l10n?.easterEggPackSubtitle ??
                                            'Hacktoberfest Cebu 2026 bonus callers & scripts',
                                        style: TextStyle(
                                          color: c.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Switch(
                                  key: const Key('easter_egg_pack_switch'),
                                  value: callProvider.easterEggEnabled,
                                  activeTrackColor: c.accent,
                                  thumbColor: WidgetStateProperty.resolveWith(
                                    (states) {
                                      if (states
                                          .contains(WidgetState.selected)) {
                                        return c.onAccent;
                                      }
                                      return c.muted;
                                    },
                                  ),
                                  onChanged: (enabled) =>
                                      callProvider!.setEasterEggEnabled(
                                    enabled,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 5. Inline Audio Readiness Notice (conditional)
                  if (callProvider != null &&
                      (callProvider.ringtoneMissing ||
                          callProvider.voiceMissing)) ...[
                    const SizedBox(height: 12),
                    _AudioWarning(
                      messages: [
                        if (callProvider.ringtoneMissing)
                          l10n?.setupAudioMissingRingtone ??
                              "Ringtone audio isn't installed. The call screen will appear, but it won't ring out loud.",
                        if (callProvider.voiceMissing)
                          l10n?.setupAudioMissingVoice ??
                              'No voice recording selected yet. Record a short clip so you hear a real voice when you answer.',
                      ],
                      actionLabel: callProvider.voiceMissing
                          ? (l10n?.setupRecordVoiceCta ??
                              'Record a voice script')
                          : null,
                      onAction: callProvider.voiceMissing
                          ? () => _openVoiceManager(callProvider)
                          : null,
                    ),
                  ],

                  // 6. CALL BEHAVIOR Group
                  _SectionHeader(
                    title: (l10n?.setupRingingTimeoutLabel ?? 'Ringing timeout')
                        .toUpperCase(),
                  ),
                  _GroupedCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final preset
                                  in CallSession.ringingTimeoutPresets)
                                _TimeoutChip(
                                  key: Key('ringing_timeout_chip_$preset'),
                                  label: _ringingTimeoutLabel(l10n, preset),
                                  isSelected: selectedRingingTimeout == preset,
                                  onTap: () {
                                    setState(
                                      () => _selectedRingingTimeout = preset,
                                    );
                                    callProvider
                                        ?.setRingingTimeoutSeconds(preset);
                                  },
                                ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: c.border,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                          child: Row(
                            children: [
                              Icon(
                                Icons.timer_off_outlined,
                                color: c.muted,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  l10n?.setupAutoEndVoiceLabel ??
                                      'Auto-hang-up when voice ends',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Switch(
                                key: const Key('auto_end_voice_switch'),
                                value: autoEndOnVoiceComplete,
                                activeTrackColor: c.accent,
                                thumbColor:
                                    WidgetStateProperty.resolveWith((states) {
                                  if (states.contains(WidgetState.selected)) {
                                    return c.onAccent;
                                  }
                                  return c.muted;
                                }),
                                onChanged: (enabled) {
                                  setState(
                                    () => _autoEndOnVoiceComplete = enabled,
                                  );
                                  callProvider
                                      ?.setAutoEndOnVoiceComplete(enabled);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 7. Subtle Offline Footer
                  const SizedBox(height: 16),
                  Text(
                    l10n?.setupDisclaimer ??
                        'Simulated call only. Nothing is dialed and no phone network is used. Keep the app open until the call rings.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.subtle,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.background,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (armContext) => Semantics(
                          label: armLabel,
                          button: true,
                          enabled:
                              callProvider == null || callProvider.hasCaller,
                          excludeSemantics: true,
                          onTap: callProvider != null && !callProvider.hasCaller
                              ? null
                              : () => _armStealthMode(armContext),
                          child: FilledButton(
                            onPressed:
                                callProvider != null && !callProvider.hasCaller
                                    ? null
                                    : () => _armStealthMode(armContext),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              backgroundColor: c.accent,
                              foregroundColor: c.onAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              armLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Semantics(
                      label: blackoutLabel,
                      button: true,
                      enabled: callProvider != null && callProvider.hasCaller,
                      excludeSemantics: true,
                      onTap: callProvider == null || !callProvider.hasCaller
                          ? null
                          : () => _enterStealthBlackout(callProvider!),
                      child: Tooltip(
                        message: blackoutLabel,
                        excludeFromSemantics: true,
                        child: OutlinedButton(
                          key: const Key('stealth_blackout_button'),
                          onPressed:
                              callProvider == null || !callProvider.hasCaller
                                  ? null
                                  : () => _enterStealthBlackout(callProvider!),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(52, 52),
                            padding: EdgeInsets.zero,
                            foregroundColor: c.textPrimary,
                            backgroundColor: c.surface,
                            side: BorderSide(color: c.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Icon(
                            Icons.visibility_off_outlined,
                            color: c.textPrimary,
                            size: 22,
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
    );
  }

  void _selectDelay(int seconds) {
    setState(() => _selectedDelay = seconds);
    _readProvider()?.setDelaySeconds(seconds);
  }

  String _ringingTimeoutLabel(AppLocalizations? l10n, int seconds) {
    if (seconds == 0) {
      return l10n?.setupRingingTimeoutOff ?? 'Never';
    }
    return '${seconds}s';
  }

  /// Localized label for a preset delay value.
  String _presetLabel(AppLocalizations? l10n, int seconds) => switch (seconds) {
        10 => l10n?.setupDelay10Seconds ?? '10 sec',
        30 => l10n?.setupDelay30Seconds ?? '30 sec',
        60 => l10n?.setupDelay1Minute ?? '1 min',
        180 => l10n?.setupDelay3Minutes ?? '3 min',
        _ => _formatDelay(l10n, seconds),
      };

  /// Human label for any delay, e.g. "45 sec" or "1:30 min".
  String _formatDelay(AppLocalizations? l10n, int seconds) {
    final secUnit = l10n?.unitSecondsShort ?? 'sec';
    final minUnit = l10n?.unitMinutesShort ?? 'min';
    if (seconds < 60) return '$seconds $secUnit';
    final minutes = seconds ~/ 60;
    final rem = seconds % 60;
    return rem == 0
        ? '$minutes $minUnit'
        : '$minutes:${rem.toString().padLeft(2, '0')} $minUnit';
  }

  String _customDelayLabel(AppLocalizations? l10n, int selectedDelay) {
    final isCustom = !_delayPresets.contains(selectedDelay);
    return isCustom
        ? '${l10n?.setupDelayCustom ?? 'Custom'} · ${_formatDelay(l10n, selectedDelay)}'
        : (l10n?.setupDelayCustom ?? 'Custom');
  }

  /// Opens a dialog to choose any delay within the allowed range.
  Future<void> _pickCustomDelay(
    AppLocalizations? l10n,
    int currentDelay,
  ) async {
    const minDelay = CallProvider.minCountdownDelay; // 10
    const maxDelay = CallProvider.maxCountdownDelay; // 180
    var value = currentDelay.clamp(minDelay, maxDelay);

    final chosen = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        final dialogPalette = GhostPalette.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: dialogPalette.surface,
            title: Text(
              l10n?.setupDelayCustomTitle ?? 'Custom ring delay',
              style: TextStyle(color: dialogPalette.textPrimary, fontSize: 18),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDelay(l10n, value),
                  style: TextStyle(
                    color: dialogPalette.accent,
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Slider(
                  value: value.toDouble(),
                  min: minDelay.toDouble(),
                  max: maxDelay.toDouble(),
                  divisions: maxDelay - minDelay,
                  activeColor: dialogPalette.accent,
                  label: _formatDelay(l10n, value),
                  onChanged: (v) => setDialogState(() => value = v.round()),
                ),
                Text(
                  l10n?.setupDelayCustomRange ??
                      'Between 10 seconds and 3 minutes.',
                  style: TextStyle(color: dialogPalette.muted, fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n?.countdownCancelButton ?? 'CANCEL'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: dialogPalette.accent,
                  foregroundColor: dialogPalette.onAccent,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(value),
                child: Text(l10n?.setupDelaySet ?? 'SET'),
              ),
            ],
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      _selectDelay(chosen);
    }
  }

  String ringtoneLabel(AppLocalizations? l10n, String ringtone) =>
      switch (ringtone) {
        'ringing' => l10n?.ringtoneRinging ?? 'Classic Ring',
        'classic' => l10n?.ringtoneClassic ?? 'Classic Phone',
        'modern1' => l10n?.ringtoneModern1 ?? 'Modern 1',
        'modern2' => l10n?.ringtoneModern2 ?? 'Modern 2',
        _ => l10n?.ringtoneTelephone ?? 'Telephone',
      };
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.topPadding = 18,
  });

  final String title;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(4, topPadding, 4, 8),
      child: Text(
        title,
        style: TextStyle(
          color: c.muted,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: child,
      ),
    );
  }
}

/// Tappable setup row inside the Audio group that opens the Voice Script
/// Manager and shows the selected recording name or a prompt when empty.
class _VoiceScriptEntry extends StatelessWidget {
  const _VoiceScriptEntry({
    required this.callProvider,
    required this.onOpen,
  });

  final CallProvider? callProvider;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final l10n = AppLocalizations.of(context);
    final usesRecorded = callProvider?.usesRecordedVoice ?? false;
    final selectedName = callProvider?.selectedVoiceScenarioName?.trim();
    final subtitle = usesRecorded
        ? ((selectedName != null && selectedName.isNotEmpty)
            ? selectedName
            : (l10n?.voiceSelectedForCall ?? 'Selected for call'))
        : (l10n?.voiceCreateRecording ?? 'Create Recording');

    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: l10n?.voiceManagerTitle ?? 'Voice Script Manager',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.mic_none_rounded,
                        color: usesRecorded ? c.accent : c.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n?.voiceManagerEntry ?? 'Voice scripts',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                color: usesRecorded ? c.accent : c.muted,
                                fontSize: 12.5,
                                fontWeight: usesRecorded
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: c.muted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (usesRecorded)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton(
              key: const ValueKey<String>('clear_recorded_voice_button'),
              style: TextButton.styleFrom(
                foregroundColor: c.muted,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: callProvider?.clearRecordedVoice,
              child: Text(l10n?.setupClearRecordedVoice ?? 'Clear'),
            ),
          ),
      ],
    );
  }
}

/// Non-blocking notice shown when bundled call audio is missing.
class _AudioWarning extends StatelessWidget {
  const _AudioWarning({
    required this.messages,
    this.actionLabel,
    this.onAction,
  });

  final List<String> messages;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.warningSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.warning.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.volume_off_rounded, color: c.warning, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final message in messages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        message,
                        style: TextStyle(
                          color: c.warningText,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('audio_warning_record_voice_cta'),
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: c.warningText,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        backgroundColor: c.warning.withValues(alpha: 0.14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: c.warning.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.mic_rounded, size: 16),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              actionLabel!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeoutChip extends StatelessWidget {
  const _TimeoutChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? c.selectedFill : c.surfaceRaised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSelected ? c.accent : c.border),
            ),
            child: Center(
              widthFactor: 1.0,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? c.textPrimary : c.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionChip extends StatelessWidget {
  const _SelectionChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          decoration: BoxDecoration(
            color: isSelected ? c.selectedFill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? c.accent : Colors.transparent,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 0, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected ? c.textPrimary : c.muted,
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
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

/// Modal bottom sheet form for creating or editing a user custom caller.
///
/// Owns its [TextEditingController] instances so they are disposed in
/// [State.dispose] after the modal route's exit transition finishes.
class _CustomCallerFormSheet extends StatefulWidget {
  const _CustomCallerFormSheet({
    required this.provider,
    this.editing,
  });

  final CallProvider provider;
  final CallerPersona? editing;

  @override
  State<_CustomCallerFormSheet> createState() => _CustomCallerFormSheetState();
}

class _CustomCallerFormSheetState extends State<_CustomCallerFormSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _numberController;
  late final TextEditingController _relationshipController;
  late final int _avatarColorValue;
  XFile? _pendingPhoto;
  bool _removePhoto = false;
  String? _nameError;
  String? _numberError;
  String? _saveError;
  String? _photoError;
  bool _isSaving = false;

  static const int _phoneNumberLength = 11;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    _nameController = TextEditingController(text: editing?.name ?? '');
    _numberController = TextEditingController(
      text: _localPhoneNumberForEditor(editing?.number),
    );
    _relationshipController =
        TextEditingController(text: editing?.relationship ?? '');
    const palette = CallerPersona.avatarColorPalette;
    _avatarColorValue = editing?.avatarColorValue ??
        palette[widget.provider.customPersonas.length % palette.length];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  static String _localPhoneNumberForEditor(String? number) {
    final digits = number?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.length == 12 && digits.startsWith('63')) {
      return '0${digits.substring(2)}';
    }
    return digits.length == _phoneNumberLength ? digits : '';
  }

  InputDecoration _fieldDecoration(
    GhostPalette c,
    String hint, {
    IconData? icon,
    String? errorText,
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: c.hint, fontSize: 13),
        errorText: errorText,
        prefixIcon: icon == null ? null : Icon(icon, size: 19, color: c.muted),
        filled: true,
        fillColor: c.field,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.accent, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.danger),
        ),
      );

  Future<void> _pickCallerPhoto() async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 86,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (photo == null || !mounted) return;
      setState(() {
        _pendingPhoto = photo;
        _removePhoto = false;
        _photoError = null;
        _saveError = null;
      });
    } on Exception catch (error) {
      debugPrint('[CustomCallerForm] Failed to pick caller photo: $error');
      if (!context.mounted) return;
      setState(() {
        _photoError = AppLocalizations.of(context)?.callerPhotoPickFailed ??
            "Couldn't open photos. Please try again.";
      });
    }
  }

  Future<String> _persistCallerPhoto(XFile photo) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final photoDirectory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}caller_photos',
    );
    await photoDirectory.create(recursive: true);
    final extension = photo.name.contains('.')
        ? photo.name.split('.').last.toLowerCase()
        : 'jpg';
    const supportedExtensions = {'jpg', 'jpeg', 'png', 'webp', 'heic'};
    final safeExtension =
        supportedExtensions.contains(extension) ? extension : 'jpg';
    final destination = File(
      '${photoDirectory.path}${Platform.pathSeparator}'
      'caller_${DateTime.now().microsecondsSinceEpoch}.$safeExtension',
    );
    await File(photo.path).copy(destination.path);
    return destination.path;
  }

  Future<void> _deleteCallerPhoto(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      final photoDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}caller_photos',
      ).absolute;
      final photoFile = File(path).absolute;
      if (photoFile.parent.path != photoDirectory.path) return;
      if (await photoFile.exists()) await photoFile.delete();
    } on FileSystemException catch (error) {
      debugPrint('[CustomCallerForm] Failed to clean up caller photo: $error');
    }
  }

  Widget _buildPhotoPicker(GhostPalette c, AppLocalizations? l10n) {
    final photoPath = _pendingPhoto?.path ??
        (_removePhoto ? null : widget.editing?.avatarImagePath);
    final hasPhoto = photoPath != null && photoPath.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipOval(
                child: Container(
                  width: 54,
                  height: 54,
                  color: Color(_avatarColorValue),
                  child: hasPhoto
                      ? Image.file(
                          File(photoPath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.person_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.surface, width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: 12,
                      color: c.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.callerPhotoTitle ?? 'Caller photo',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n?.callerPhotoSubtitle ?? 'Add a photo from your gallery',
                  style: TextStyle(color: c.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                key: const Key('pick_caller_photo_button'),
                onPressed: _isSaving ? null : _pickCallerPhoto,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: Icon(
                  hasPhoto
                      ? Icons.edit_outlined
                      : Icons.add_photo_alternate_outlined,
                  size: 17,
                ),
                label: Text(
                  hasPhoto
                      ? (l10n?.callerPhotoChangeAction ?? 'Change')
                      : (l10n?.callerPhotoAddAction ?? 'Add photo'),
                ),
              ),
              if (hasPhoto)
                TextButton(
                  key: const Key('remove_caller_photo_button'),
                  onPressed: _isSaving
                      ? null
                      : () => setState(() {
                            _pendingPhoto = null;
                            _removePhoto = true;
                            _photoError = null;
                          }),
                  style: TextButton.styleFrom(
                    foregroundColor: c.muted,
                    minimumSize: const Size(44, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    l10n?.callerPhotoRemoveAction ?? 'Remove',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final l10n = AppLocalizations.of(context);
    final editing = widget.editing;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              editing == null
                  ? (l10n?.callerCreateTitle ?? 'New custom caller')
                  : (l10n?.callerEditTitle ?? 'Edit caller'),
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 18),
            _buildPhotoPicker(c, l10n),
            if (_photoError != null) ...[
              const SizedBox(height: 8),
              Text(
                _photoError!,
                key: const Key('caller_photo_error'),
                style: TextStyle(color: c.danger, fontSize: 12),
              ),
            ],
            const SizedBox(height: 18),
            TextField(
              key: const Key('caller_name_field'),
              controller: _nameController,
              maxLength: CallerPersonaStore.maxNameLength,
              textInputAction: TextInputAction.next,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              onChanged: (_) {
                if (_nameError != null || _saveError != null) {
                  setState(() {
                    _nameError = null;
                    _saveError = null;
                  });
                }
              },
              decoration: _fieldDecoration(
                c,
                l10n?.callerNameHint ?? 'e.g. Ate Grace',
                icon: Icons.person_outline_rounded,
              ).copyWith(
                labelText: l10n?.callerNameLabel ?? 'Caller name',
                labelStyle: TextStyle(color: c.muted),
                errorText: _nameError,
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('caller_number_field'),
              controller: _numberController,
              maxLength: _phoneNumberLength,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              textInputAction: TextInputAction.next,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              onChanged: (_) {
                if (_saveError != null || _numberError != null) {
                  setState(() {
                    _saveError = null;
                    _numberError = null;
                  });
                }
              },
              decoration: _fieldDecoration(
                c,
                l10n?.callerNumberHint ?? '09534672896',
                icon: Icons.phone_iphone_rounded,
                errorText: _numberError,
              ).copyWith(
                labelText: l10n?.callerNumberLabel ?? 'Phone number',
                labelStyle: TextStyle(color: c.muted),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('caller_relationship_field'),
              controller: _relationshipController,
              maxLength: CallerPersonaStore.maxRelationshipLength,
              textInputAction: TextInputAction.done,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              onChanged: (_) {
                if (_saveError != null) {
                  setState(() => _saveError = null);
                }
              },
              decoration: _fieldDecoration(
                c,
                l10n?.callerRelationshipHint ?? 'e.g. Family, Work, Neighbor',
                icon: Icons.label_outline_rounded,
              ).copyWith(
                labelText:
                    l10n?.callerRelationshipLabel ?? 'Relationship (optional)',
                labelStyle: TextStyle(color: c.muted),
                counterText: '',
              ),
            ),
            if (_saveError != null) ...[
              const SizedBox(height: 12),
              Text(
                _saveError!,
                key: const Key('caller_save_error'),
                style: TextStyle(
                  color: c.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed:
                      _isSaving ? null : () => Navigator.of(context).pop(),
                  child: Text(l10n?.voiceCancel ?? 'Cancel'),
                ),
                FilledButton(
                  key: const Key('save_caller_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                  ),
                  onPressed: _isSaving
                      ? null
                      : () async {
                          final trimmedName = _nameController.text.trim();
                          if (trimmedName.isEmpty) {
                            setState(() {
                              _nameError = l10n?.callerNameRequired ??
                                  'Enter a caller name';
                            });
                            return;
                          }
                          final trimmedNumber = _numberController.text.trim();
                          if (!RegExp(r'^\d{11}$').hasMatch(trimmedNumber)) {
                            setState(() {
                              _numberError = l10n?.callerNumberInvalid ??
                                  'Enter exactly 11 digits (e.g. 09534672896).';
                            });
                            return;
                          }
                          setState(() {
                            _isSaving = true;
                            _saveError = null;
                            _photoError = null;
                          });
                          final trimmedRelationship =
                              _relationshipController.text.trim();
                          var nextImagePath =
                              _removePhoto ? null : editing?.avatarImagePath;
                          String? copiedImagePath;
                          if (_pendingPhoto != null) {
                            try {
                              copiedImagePath =
                                  await _persistCallerPhoto(_pendingPhoto!);
                              nextImagePath = copiedImagePath;
                            } on Exception catch (error) {
                              debugPrint(
                                '[CustomCallerForm] Failed to save caller photo: $error',
                              );
                              if (!context.mounted) return;
                              setState(() {
                                _isSaving = false;
                                _photoError = l10n?.callerPhotoSaveFailed ??
                                    "Couldn't save the selected photo. Please try again.";
                              });
                              return;
                            }
                          }
                          final candidate = CallerPersona(
                            id: editing?.id ?? '',
                            name: trimmedName,
                            number: trimmedNumber,
                            relationship: trimmedRelationship.isEmpty
                                ? null
                                : trimmedRelationship,
                            avatarColorValue: _avatarColorValue,
                            avatarImagePath: nextImagePath,
                            avatarBadge: editing?.avatarBadge,
                            defaultRingtoneId: editing?.defaultRingtoneId,
                            audioTrackAsset: editing?.audioTrackAsset,
                            isCustom: true,
                            isEasterEgg: false,
                            presetScriptEn: editing?.presetScriptEn,
                            presetScriptTl: editing?.presetScriptTl,
                            presetScriptCeb: editing?.presetScriptCeb,
                          );
                          bool saved = false;
                          try {
                            saved = await widget.provider
                                .saveCustomPersona(candidate);
                          } catch (_) {
                            saved = false;
                          }
                          if (!context.mounted) return;
                          if (saved) {
                            if (editing?.avatarImagePath != nextImagePath) {
                              await _deleteCallerPhoto(
                                editing?.avatarImagePath,
                              );
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pop(true);
                          } else {
                            if (copiedImagePath != null) {
                              await _deleteCallerPhoto(copiedImagePath);
                            }
                            if (!mounted) return;
                            setState(() {
                              _isSaving = false;
                              _saveError = !widget.provider.canEditConfiguration
                                  ? (l10n?.errorSimulationActive ??
                                      'A simulation is already active. Please wait or cancel the current call.')
                                  : (l10n?.customCallerSaveFailed ??
                                      'Could not save caller. Please try again.');
                            });
                          }
                        },
                  child: Text(l10n?.callerSaveAction ?? 'Save caller'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
