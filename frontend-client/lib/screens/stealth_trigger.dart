import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  final _situationController = TextEditingController();
  final _scriptController = TextEditingController();

  /// Delay presets offered as quick-pick chips (seconds).
  static const List<int> _delayPresets = [10, 30, 60, 180];

  int _selectedDelay = 10;
  String _selectedLanguage = 'en';
  String _selectedMode = 'own';
  String _selectedRingtone = RingtoneOption.defaultId;
  String _selectedCallSkin = CallScreenSkin.defaultId;
  int _selectedRingingTimeout = CallSession.defaultRingingTimeoutSeconds;
  bool _autoEndOnVoiceComplete = false;
  bool _hasInitializedScript = false;
  bool _isPreviewingRingtone = false;
  int _previewSeq = 0;
  int _offlineTemplateVariant = 0;
  AudioServiceBase? _activePreviewAudio;
  StreamSubscription<void>? _previewCompleteSub;
  CallProvider? _listeningProvider;
  String? _lastProviderScript;
  final List<DateTime> _logoTapTimes = <DateTime>[];

  /// The provider is optional so the screen still works in preview harnesses.
  CallProvider? _readProvider() {
    try {
      return context.read<CallProvider>();
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _bindPreviewComplete();
    // Restore the previous setup so a finished call doesn't reset everything.
    final provider = _readProvider();
    if (provider != null) {
      _selectedDelay = provider.validateDelay(provider.delaySeconds)
          ? provider.delaySeconds
          : 10;
      _selectedLanguage = provider.languageCode;
      _selectedRingtone = provider.ringtoneId;
      _selectedCallSkin = provider.callSkinId;
      _selectedRingingTimeout = provider.ringingTimeoutSeconds;
      _autoEndOnVoiceComplete = provider.autoEndOnVoiceComplete;
      _situationController.text = provider.situationText;
      _lastProviderScript = provider.voiceScriptText;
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
    _listeningProvider?.removeListener(_handleProviderChanged);
    _listeningProvider = null;
    final previewSub = _previewCompleteSub;
    _previewCompleteSub = null;
    if (previewSub != null) {
      unawaited(previewSub.cancel());
    }
    _stopRingtonePreview(updateState: false);
    _situationController.dispose();
    _scriptController.dispose();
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

  void _handleProviderChanged() {
    final provider = _listeningProvider;
    if (!mounted || provider == null) return;
    if (_selectedLanguage != provider.languageCode) {
      _selectedLanguage = provider.languageCode;
    }
    final currentScript = provider.voiceScriptText;
    if (currentScript == _lastProviderScript) return;
    final previousSynced = _lastProviderScript;
    _lastProviderScript = currentScript;
    if (_scriptController.text == currentScript) return;
    final canOverwriteController = _scriptController.text == previousSynced ||
        CallSession.isDefaultScript(_scriptController.text) ||
        provider.persona.presetScriptFor(provider.languageCode) ==
            currentScript;
    if (canOverwriteController) {
      _scriptController.text = currentScript;
    }
  }

  void _toggleRingtonePreview() {
    if (_readProvider()?.isCallAudioActive ?? false) {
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
        RingtoneOption.assetFor(_selectedRingtone),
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = _readProvider();
    if (!identical(provider, _listeningProvider)) {
      _listeningProvider?.removeListener(_handleProviderChanged);
      _listeningProvider = provider;
      _listeningProvider?.addListener(_handleProviderChanged);
    }
    if (_hasInitializedScript) return;
    if (provider != null) {
      final providerScript = provider.voiceScriptText;
      _scriptController.text = CallSession.isDefaultScript(providerScript)
          ? CallSession.defaultScriptForLanguage(provider.languageCode)
          : providerScript;
      _lastProviderScript = providerScript;
    } else {
      _scriptController.text =
          AppLocalizations.of(context)?.setupScriptExample ??
              CallSession.defaultScriptForLanguage('en');
      _lastProviderScript = null;
    }
    _hasInitializedScript = true;
  }

  String _personaDisplayName(AppLocalizations? l10n, CallerPersona persona) =>
      switch (persona.id) {
        'landlord' => l10n?.personaLandlord ?? persona.name,
        'work_boss' => l10n?.personaOffice ?? persona.name,
        _ => persona.name,
      };

  String _personaRelationship(AppLocalizations? l10n, CallerPersona persona) {
    switch (persona.id) {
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

  String _personaVoiceBadge(AppLocalizations? l10n, CallerPersona persona) {
    if (persona.audioTrackAsset == null || persona.audioTrackAsset!.isEmpty) {
      return l10n?.personaVoiceNone ?? 'SCRIPT ONLY';
    }
    return switch (persona.id) {
      'landlord' => l10n?.personaVoiceUrgent ?? 'VOICE: URGENT',
      _ => l10n?.setupVoicePanicked ?? 'VOICE: PANICKED',
    };
  }

  String _callSkinLabel(AppLocalizations? l10n, String skinId) =>
      switch (skinId) {
        CallScreenSkin.android => l10n?.callSkinAndroid ?? 'Android',
        CallScreenSkin.ios => l10n?.callSkinIos ?? 'iOS',
        _ => l10n?.callSkinGhostBuster ?? 'GhostBuster',
      };

  Widget _buildPersonaAvatar(
    CallerPersona persona, {
    double radius = 20,
    double fontSize = 15,
    GhostPalette? palette,
  }) {
    final effectivePalette = palette ?? c;
    final hasCustomColor = persona.avatarColorValue != null;
    final bgColor = hasCustomColor
        ? Color(persona.avatarColorValue!)
        : effectivePalette.avatarFill;
    final fgColor = hasCustomColor ? Colors.white : effectivePalette.avatarIcon;
    return CircleAvatar(
      radius: radius,
      backgroundColor: bgColor,
      child: Padding(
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
      ),
    );
  }

  Widget _buildTagBadge(String label, {required Color color}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.fromBorderSide(
          BorderSide(color: color.withValues(alpha: 0.7)),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(7)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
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
                backgroundColor: dialogPalette.danger,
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
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final persona in personas)
                            Material(
                              color: persona.id == provider.persona.id
                                  ? sheetPalette.selectedFill
                                      .withValues(alpha: 0.35)
                                  : Colors.transparent,
                              child: InkWell(
                                onTap: () =>
                                    Navigator.of(sheetContext).pop(persona),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      _buildPersonaAvatar(
                                        persona,
                                        radius: 21,
                                        fontSize: 15,
                                        palette: sheetPalette,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _personaDisplayName(
                                                  sheetL10n, persona),
                                              style: TextStyle(
                                                color: sheetPalette.textPrimary,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${_personaRelationship(sheetL10n, persona)} · '
                                              '${_personaVoiceBadge(sheetL10n, persona)}',
                                              style: TextStyle(
                                                color: sheetPalette.muted,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                            if (persona.isCustom ||
                                                persona.isEasterEgg) ...[
                                              const SizedBox(height: 5),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  if (persona.isCustom)
                                                    _buildTagBadge(
                                                      sheetL10n
                                                              ?.callerCustomBadge ??
                                                          'Custom',
                                                      color:
                                                          sheetPalette.accent,
                                                    ),
                                                  if (persona.isEasterEgg)
                                                    _buildTagBadge(
                                                      sheetL10n
                                                              ?.callerComedyBadge ??
                                                          'Cebu Easter Egg',
                                                      color:
                                                          sheetPalette.warning,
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
                                          tooltip: sheetL10n?.callerEditTitle ??
                                              'Edit caller',
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            color: sheetPalette.muted,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _openCustomCallerForm(
                                            provider,
                                            editing: persona,
                                            parentContext: sheetContext,
                                          ),
                                        ),
                                        IconButton(
                                          key: Key(
                                              'delete_caller_${persona.id}'),
                                          tooltip:
                                              sheetL10n?.callerDeleteAction ??
                                                  'Delete',
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            color: sheetPalette.danger,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _confirmDeleteCustomCaller(
                                            provider,
                                            persona,
                                            parentContext: sheetContext,
                                          ),
                                        ),
                                      ],
                                      if (persona.id == provider.persona.id)
                                        Icon(
                                          Icons.check_rounded,
                                          color: sheetPalette.accent,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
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
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: c.surface,
        title: Text(
          l10n?.selectLanguage ?? 'Select Language',
          style: TextStyle(color: c.textPrimary),
        ),
        children: [
          for (final (code, label) in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop((code,)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(color: c.textPrimary),
                      ),
                    ),
                    if (code == current)
                      Icon(Icons.check_rounded, color: c.accent),
                  ],
                ),
              ),
            ),
        ],
      ),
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
        ThemeMode.light => Icons.light_mode_rounded,
        ThemeMode.dark => Icons.dark_mode_rounded,
        ThemeMode.system => Icons.brightness_auto_rounded,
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
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: c.surface,
        title: Text(
          l10n?.theme ?? 'Theme',
          style: TextStyle(color: c.textPrimary),
        ),
        children: [
          for (final (mode, label) in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(mode),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(_themeIcon(mode), color: c.muted, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(color: c.textPrimary),
                      ),
                    ),
                    if (mode == controller.mode)
                      Icon(Icons.check_rounded, color: c.accent),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (picked != null && mounted) await controller.setMode(picked);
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
    final persona = callProvider?.persona ?? CallerPersona.defaultPersona;
    final isCallActive = callProvider?.isCallAudioActive ?? false;
    final selectedCallSkin = callProvider?.callSkinId ?? _selectedCallSkin;
    final selectedRingingTimeout =
        callProvider?.ringingTimeoutSeconds ?? _selectedRingingTimeout;
    final autoEndOnVoiceComplete =
        callProvider?.autoEndOnVoiceComplete ?? _autoEndOnVoiceComplete;
    final useStackedCompactLayout =
        MediaQuery.textScalerOf(context).scale(1) > 1.35;
    if (isCallActive && _isPreviewingRingtone) {
      _stopRingtonePreview(updateState: false);
    }

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(fontFamily: 'Bell MT'),
        primaryTextTheme:
            Theme.of(context).primaryTextTheme.apply(fontFamily: 'Bell MT'),
      ),
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: c.background,
          foregroundColor: c.textPrimary,
          centerTitle: true,
          // Scales the brand title down on very narrow screens with large text
          // instead of cutting it off.
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'PHANTOM '),
                      TextSpan(
                        text: 'EXIT',
                        style: TextStyle(color: c.accent),
                      ),
                    ],
                  ),
                ),
                Text(
                  l10n?.setupTagline ?? 'DISCREET EXITS. BRIGHTER DAYS.',
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
          titleTextStyle: TextStyle(
            color: c.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
          actions: [
            if (callProvider != null)
              IconButton(
                tooltip: l10n?.language ?? 'Language',
                icon: Icon(Icons.translate_rounded, color: c.muted),
                onPressed: () => _chooseAppLanguage(callProvider!),
              ),
            if (themeController != null)
              IconButton(
                tooltip: l10n?.theme ?? 'Theme',
                icon: Icon(_themeIcon(themeController.mode), color: c.muted),
                onPressed: () => _chooseTheme(themeController!),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: GestureDetector(
                        key: const Key('ghost_logo_easter_egg_trigger'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _handleLogoTap(callProvider, l10n),
                        child: const GhostLogo(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'GHOST'),
                              TextSpan(
                                text: 'BUSTER',
                                style: TextStyle(color: c.textPrimary),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                            shadows: [
                              Shadow(color: c.logoGlow, blurRadius: 14),
                              Shadow(color: c.danger, blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    _SectionCard(
                      title: l10n?.setupRingDelay ?? 'RING DELAY',
                      icon: Icons.schedule_rounded,
                      trailing: Text(
                        l10n?.setupRingDelayHelp ??
                            'Set how long until the call comes in.',
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(color: c.muted, fontSize: 11),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (useStackedCompactLayout)
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final seconds in _delayPresets)
                                  _TimeoutChip(
                                    label: _presetLabel(l10n, seconds),
                                    isSelected: _selectedDelay == seconds,
                                    onTap: () {
                                      setState(() => _selectedDelay = seconds);
                                      _readProvider()?.setDelaySeconds(seconds);
                                    },
                                  ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                for (var i = 0;
                                    i < _delayPresets.length;
                                    i++) ...[
                                  if (i > 0) const SizedBox(width: 7),
                                  Expanded(
                                    child: delayOption(
                                      _delayPresets[i],
                                      _presetLabel(l10n, _delayPresets[i]),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          const SizedBox(height: 7),
                          customDelayOption(l10n),
                        ],
                      ),
                    ),
                    _SectionCard(
                      title: l10n?.setupIncomingCall ?? 'INCOMING CALL',
                      icon: Icons.call_rounded,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, color: c.warning, size: 9),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              l10n?.setupPreview ?? 'PREVIEW',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.warning,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            button: callProvider != null,
                            label: l10n?.setupChooseCaller ?? 'Choose caller',
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: callProvider == null
                                    ? null
                                    : () => _choosePersona(callProvider!),
                                child: Ink(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: c.field,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: c.border),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildPersonaAvatar(
                                        persona,
                                        radius: 28,
                                        fontSize: 18,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _personaDisplayName(
                                                  l10n, persona),
                                              style: TextStyle(
                                                color: c.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _personaRelationship(
                                                  l10n, persona),
                                              style: TextStyle(
                                                color: c.muted,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 7),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    border:
                                                        Border.fromBorderSide(
                                                      BorderSide(
                                                          color: c.warning),
                                                    ),
                                                    borderRadius:
                                                        const BorderRadius.all(
                                                      Radius.circular(7),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                    child: Text(
                                                      _personaVoiceBadge(
                                                          l10n, persona),
                                                      style: TextStyle(
                                                        color: c.warning,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: 0.8,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (persona.isCustom)
                                                  _buildTagBadge(
                                                    l10n?.callerCustomBadge ??
                                                        'Custom',
                                                    color: c.accent,
                                                  ),
                                                if (persona.isEasterEgg)
                                                  _buildTagBadge(
                                                    l10n?.callerComedyBadge ??
                                                        'Cebu Easter Egg',
                                                    color: c.warning,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: c.muted,
                                        size: 25,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: c.field,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: c.muted,
                                  size: 21,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    l10n?.setupRingtone ?? 'Ringtone',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  flex: 4,
                                  child: PopupMenuButton<String>(
                                    initialValue: _selectedRingtone,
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
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            ringtoneLabel(
                                                l10n, _selectedRingtone),
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.end,
                                            style: TextStyle(
                                              color: c.muted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: c.muted,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  key: const Key('ringtone_preview_button'),
                                  tooltip: _isPreviewingRingtone
                                      ? (l10n?.setupStopRingtonePreview ??
                                          'Stop ringtone preview')
                                      : (l10n?.setupPreviewRingtone ??
                                          'Preview ringtone'),
                                  onPressed: isCallActive
                                      ? null
                                      : _toggleRingtonePreview,
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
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
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: c.field,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.phone_android_rounded,
                                      color: c.muted,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        l10n?.setupCallSkinLabel ??
                                            'Call screen style',
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    for (final skinId in CallScreenSkin.ids)
                                      _TimeoutChip(
                                        key: Key('call_skin_chip_$skinId'),
                                        label: _callSkinLabel(l10n, skinId),
                                        isSelected: selectedCallSkin == skinId,
                                        onTap: () {
                                          setState(
                                            () => _selectedCallSkin = skinId,
                                          );
                                          callProvider?.setCallSkin(skinId);
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (callProvider != null &&
                              callProvider.easterEggUnlocked) ...[
                            const SizedBox(height: 12),
                            Container(
                              key: const Key('easter_egg_pack_card'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: c.field,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: callProvider.easterEggEnabled
                                      ? c.accent
                                      : c.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.celebration_rounded,
                                    color: c.warning,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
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
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          l10n?.easterEggPackSubtitle ??
                                              'Hacktoberfest Cebu 2026 bonus callers & scripts',
                                          style: TextStyle(
                                            color: c.muted,
                                            fontSize: 11.5,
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
                                    onChanged: (enabled) {
                                      final activeProvider = callProvider!;
                                      final previousScript =
                                          activeProvider.voiceScriptText;
                                      activeProvider
                                          .setEasterEggEnabled(enabled);
                                      if (activeProvider.voiceScriptText !=
                                          previousScript) {
                                        _scriptController.text =
                                            activeProvider.voiceScriptText;
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _VoiceScriptEntry(
                      callProvider: callProvider,
                      onOpen: () => _openVoiceManager(callProvider),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: l10n?.setupScriptLanguage ?? 'SCRIPT LANGUAGE',
                      icon: Icons.language_rounded,
                      child: useStackedCompactLayout
                          ? Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final (code, label) in [
                                  ('en', l10n?.english ?? 'English'),
                                  ('tl', l10n?.tagalog ?? 'Tagalog'),
                                  ('ceb', l10n?.cebuano ?? 'Bisaya'),
                                ])
                                  _TimeoutChip(
                                    label: label,
                                    isSelected: _selectedLanguage == code,
                                    onTap: () => _selectScriptLanguage(code),
                                  ),
                              ],
                            )
                          : IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: languageOption(
                                      'en',
                                      l10n?.english ?? 'English',
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: languageOption(
                                      'tl',
                                      l10n?.tagalog ?? 'Tagalog',
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: languageOption(
                                      'ceb',
                                      l10n?.cebuano ?? 'Bisaya',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: l10n?.setupSituationEvent ?? 'SITUATION / EVENT',
                      icon: Icons.edit_note_rounded,
                      child: TextField(
                        controller: _situationController,
                        minLines: 3,
                        maxLines: 5,
                        style: TextStyle(color: c.textPrimary, fontSize: 14),
                        decoration: fieldDecoration(
                          l10n?.setupSituationHint ??
                              'e.g., At a party and ready to head home',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: l10n?.setupVoiceScript ?? 'VOICE SCRIPT',
                      icon: Icons.notes_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (useStackedCompactLayout) ...[
                            modeOption(
                              'ai',
                              l10n?.setupGenerateWithAI ?? 'Generate with AI',
                            ),
                            const SizedBox(height: 8),
                            modeOption(
                              'own',
                              l10n?.setupWriteMyOwn ?? 'Write my own',
                            ),
                          ] else
                            Row(
                              children: [
                                Expanded(
                                  child: modeOption(
                                    'ai',
                                    l10n?.setupGenerateWithAI ??
                                        'Generate with AI',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: modeOption(
                                    'own',
                                    l10n?.setupWriteMyOwn ?? 'Write my own',
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _scriptController,
                            minLines: 2,
                            maxLines: 5,
                            onChanged: (text) =>
                                callProvider?.setVoiceScriptText(text),
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 14,
                              height: 1.5,
                            ),
                            decoration: fieldDecoration(
                              l10n?.setupScriptHint ?? 'Write your script...',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.edit_outlined,
                                  color: c.accent, size: 16),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  l10n?.setupReviewNote ??
                                      'Review and edit before use.',
                                  style: TextStyle(
                                    color: c.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title:
                          (l10n?.setupRingingTimeoutLabel ?? 'Ringing timeout')
                              .toUpperCase(),
                      icon: Icons.tune_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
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
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: c.field,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.timer_off_outlined,
                                  color: c.muted,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n?.setupAutoEndVoiceLabel ??
                                        'Auto-hang-up when voice ends',
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 13.5,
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
                    if (callProvider != null &&
                        (callProvider.ringtoneMissing ||
                            callProvider.voiceMissing)) ...[
                      const SizedBox(height: 14),
                      _AudioWarning(
                        messages: [
                          if (callProvider.ringtoneMissing)
                            l10n?.setupAudioMissingRingtone ??
                                "Ringtone audio isn't installed. The call screen will appear, but it won't ring out loud.",
                          if (callProvider.voiceMissing)
                            l10n?.setupAudioMissingVoice ??
                                'No voice recording for this caller. Only the on-screen script will be shown.',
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
                    const SizedBox(height: 20),
                    Builder(
                      builder: (armContext) {
                        void handleArmStealthMode() {
                          CallProvider? callProvider;
                          try {
                            callProvider = armContext.read<CallProvider>();
                          } catch (_) {
                            callProvider = null;
                          }

                          if (callProvider != null) {
                            if (!callProvider.validateDelay(_selectedDelay)) {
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
                            callProvider.setDelaySeconds(_selectedDelay);
                            callProvider
                                .setSituationText(_situationController.text);
                            callProvider
                                .setVoiceScriptText(_scriptController.text);
                            callProvider.startCountdown(
                              delaySeconds: _selectedDelay,
                            );
                          } else {
                            _stopRingtonePreview();
                          }

                          widget.onPreviewCountdown?.call(
                            _selectedDelay,
                            _scriptController.text,
                          );
                        }

                        return Semantics(
                          label: l10n?.setupArmButton ?? 'ARM STEALTH MODE',
                          button: true,
                          excludeSemantics: true,
                          onTap: handleArmStealthMode,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 60),
                            child: FilledButton.icon(
                              onPressed: handleArmStealthMode,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(60),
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
                              icon: const Icon(
                                Icons.hearing_rounded,
                              ),
                              label: Text(
                                l10n?.setupArmButton ?? 'ARM STEALTH MODE',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      label: l10n?.setupStealthBlackout ?? 'Stealth Blackout',
                      button: true,
                      child: OutlinedButton(
                        key: const Key('stealth_blackout_button'),
                        onPressed: callProvider == null
                            ? null
                            : () {
                                final provider = callProvider!;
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
                                if (provider.validateDelay(_selectedDelay)) {
                                  provider.setDelaySeconds(_selectedDelay);
                                }
                                provider.setSituationText(
                                    _situationController.text);
                                provider
                                    .setVoiceScriptText(_scriptController.text);
                                provider.enterStealthBlackout();
                              },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          foregroundColor: c.textPrimary,
                          backgroundColor: c.surface,
                          side: BorderSide(color: c.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.visibility_off_rounded,
                              color: c.accent,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                l10n?.setupStealthBlackout ??
                                    'Stealth Blackout',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n?.setupDisclaimer ??
                          'Preview only. No call is scheduled from this screen.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.subtle,
                        fontSize: 11,
                        height: 1.4,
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

  Widget delayOption(int seconds, String label) {
    final isSelected = _selectedDelay == seconds;
    return _SelectionChip(
      label: label,
      isSelected: isSelected,
      onTap: () {
        setState(() => _selectedDelay = seconds);
        _readProvider()?.setDelaySeconds(seconds);
      },
    );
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

  /// The "Custom" chip. Selected whenever the current delay isn't a preset;
  /// shows the chosen value so the user can see what's set.
  Widget customDelayOption(AppLocalizations? l10n) {
    final isCustom = !_delayPresets.contains(_selectedDelay);
    final label = isCustom
        ? '${l10n?.setupDelayCustom ?? 'Custom'} · ${_formatDelay(l10n, _selectedDelay)}'
        : (l10n?.setupDelayCustom ?? 'Custom');
    return _SelectionChip(
      label: label,
      isSelected: isCustom,
      onTap: () => _pickCustomDelay(l10n),
    );
  }

  /// Opens a dialog to choose any delay within the allowed range.
  Future<void> _pickCustomDelay(AppLocalizations? l10n) async {
    const minDelay = CallProvider.minCountdownDelay; // 10
    const maxDelay = CallProvider.maxCountdownDelay; // 180
    var value = _selectedDelay.clamp(minDelay, maxDelay);

    final chosen = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: c.surface,
          title: Text(
            l10n?.setupDelayCustomTitle ?? 'Custom ring delay',
            style: TextStyle(color: c.textPrimary, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatDelay(l10n, value),
                style: TextStyle(
                  color: c.accent,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Slider(
                value: value.toDouble(),
                min: minDelay.toDouble(),
                max: maxDelay.toDouble(),
                divisions: maxDelay - minDelay,
                activeColor: c.accent,
                label: _formatDelay(l10n, value),
                onChanged: (v) => setDialogState(() => value = v.round()),
              ),
              Text(
                l10n?.setupDelayCustomRange ??
                    'Between 10 seconds and 3 minutes.',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n?.countdownCancelButton ?? 'CANCEL'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.accent),
              onPressed: () => Navigator.of(dialogContext).pop(value),
              child: Text(
                l10n?.setupDelaySet ?? 'SET',
                style: TextStyle(color: c.onAccent),
              ),
            ),
          ],
        ),
      ),
    );

    if (chosen != null && mounted) {
      setState(() => _selectedDelay = chosen);
      _readProvider()?.setDelaySeconds(chosen);
    }
  }

  void _selectScriptLanguage(String code) {
    final provider = _readProvider();
    setState(() => _selectedLanguage = code);
    if (provider != null) {
      provider.setScriptLanguage(code);
    } else if (CallSession.isDefaultScript(_scriptController.text)) {
      _scriptController.text = CallSession.defaultScriptForLanguage(code);
    }
  }

  Widget languageOption(String code, String label) {
    final isSelected = _selectedLanguage == code;
    return _SelectionChip(
      label: label,
      isSelected: isSelected,
      onTap: () => _selectScriptLanguage(code),
    );
  }

  String ringtoneLabel(AppLocalizations? l10n, String ringtone) =>
      switch (ringtone) {
        'ringing' => l10n?.ringtoneRinging ?? 'Classic Ring',
        'classic' => l10n?.ringtoneClassic ?? 'Classic Phone',
        'modern1' => l10n?.ringtoneModern1 ?? 'Modern 1',
        'modern2' => l10n?.ringtoneModern2 ?? 'Modern 2',
        _ => l10n?.ringtoneTelephone ?? 'Telephone',
      };

  Widget modeOption(String mode, String label) {
    final isSelected = _selectedMode == mode;
    return InkWell(
      onTap: () {
        String? generated;
        setState(() {
          _selectedMode = mode;
          if (mode == 'ai') {
            generated = StealthTriggerScreen.generateOfflineScript(
              languageCode: _selectedLanguage,
              situation: _situationController.text,
              variantIndex: _offlineTemplateVariant++,
            );
            _scriptController.text = generated!;
          }
        });
        if (generated != null) {
          _readProvider()?.setVoiceScriptText(generated!);
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? c.selectedFill : c.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? c.accent : c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (mode == 'ai') ...[
              Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: isSelected ? c.accent : c.muted,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? c.textPrimary : c.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration fieldDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: c.hint, fontSize: 13),
        filled: true,
        fillColor: c.field,
        contentPadding: const EdgeInsets.all(14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.accent, width: 1.2),
        ),
      );
}

/// Tappable setup row that opens the Voice Script Manager and shows whether a
/// user recording is currently selected for the call.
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
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: c.field,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: usesRecorded ? c.accent : c.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: l10n?.voiceManagerTitle ?? 'Voice Script Manager',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          color: usesRecorded ? c.accent : c.muted,
                          size: 21,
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
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                usesRecorded
                                    ? (l10n?.voiceSelectedForCall ??
                                        'Selected for call')
                                    : (l10n?.voiceCreateRecording ??
                                        'Create Recording'),
                                style: TextStyle(
                                  color: usesRecorded ? c.accent : c.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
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
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: c.accent, size: 17),
              const SizedBox(width: 8),
              Expanded(
                flex: trailing != null ? 4 : 1,
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: trailing!,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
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
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.warningSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.warning.withValues(alpha: 0.6)),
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
                          borderRadius: BorderRadius.circular(8),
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
                  fontSize: 12,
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minWidth: 0, minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? c.selectedFill : c.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? c.accent : c.border),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? c.textPrimary : c.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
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
  late int _selectedColor;
  String? _nameError;
  String? _saveError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    _nameController = TextEditingController(text: editing?.name ?? '');
    _numberController = TextEditingController(text: editing?.number ?? '');
    _relationshipController =
        TextEditingController(text: editing?.relationship ?? '');
    _selectedColor =
        editing?.avatarColorValue ?? CallerPersona.avatarColorPalette.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(GhostPalette c, String hint) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: c.hint, fontSize: 13),
        filled: true,
        fillColor: c.field,
        contentPadding: const EdgeInsets.all(14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.accent, width: 1.2),
        ),
      );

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
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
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
              maxLength: CallerPersonaStore.maxNumberLength,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              onChanged: (_) {
                if (_saveError != null) {
                  setState(() => _saveError = null);
                }
              },
              decoration: _fieldDecoration(
                c,
                l10n?.callerNumberHint ?? 'e.g. +63 917 555 0100',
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
              ).copyWith(
                labelText: l10n?.callerRelationshipLabel ??
                    'Label / relationship (optional)',
                labelStyle: TextStyle(color: c.muted),
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n?.callerAvatarColorLabel ?? 'Avatar color',
              style: TextStyle(
                color: c.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var index = 0;
                    index < CallerPersona.avatarColorPalette.length;
                    index++)
                  Builder(
                    builder: (_) {
                      final colorValue =
                          CallerPersona.avatarColorPalette[index];
                      final isSelected = _selectedColor == colorValue;
                      return Semantics(
                        button: true,
                        selected: isSelected,
                        label:
                            '${l10n?.callerAvatarColorLabel ?? 'Avatar color'} ${index + 1}',
                        child: InkWell(
                          key: Key('avatar_color_$colorValue'),
                          onTap: () => setState(() {
                            _selectedColor = colorValue;
                            _saveError = null;
                          }),
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Color(colorValue),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? c.textPrimary
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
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
                          setState(() {
                            _isSaving = true;
                            _saveError = null;
                          });
                          final trimmedRelationship =
                              _relationshipController.text.trim();
                          final candidate = CallerPersona(
                            id: editing?.id ?? '',
                            name: trimmedName,
                            number: _numberController.text.trim(),
                            relationship: trimmedRelationship.isEmpty
                                ? null
                                : trimmedRelationship,
                            avatarColorValue: _selectedColor,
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
                            Navigator.of(context).pop(true);
                          } else {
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
