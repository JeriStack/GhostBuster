import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/voice_scenario.dart';
import '../providers/call_provider.dart';
import '../providers/voice_script_manager_controller.dart';
import '../services/voice_recorder.dart';
import '../theme/app_theme.dart';

/// Full-screen Voice Script Manager. Returns the [VoiceScenario] the user chose
/// to use for a call (via "Use for call"), or null if none was selected.
class VoiceScriptManagerScreen extends StatefulWidget {
  const VoiceScriptManagerScreen({
    super.key,
    required this.controller,
    this.selectedScenarioId,
    this.recordingBlocked = false,
    this.onOpenSettings,
  });

  final VoiceScriptManagerController controller;

  /// Currently selected scenario id (highlighted in the list).
  final String? selectedScenarioId;

  /// When true, recording is disabled because a simulated call is active.
  final bool recordingBlocked;

  /// Optional settings launcher override for testing permanently denied state.
  final Future<bool> Function()? onOpenSettings;

  @override
  State<VoiceScriptManagerScreen> createState() =>
      _VoiceScriptManagerScreenState();
}

class _VoiceScriptManagerScreenState extends State<VoiceScriptManagerScreen> {
  GhostPalette get c => GhostPalette.of(context);

  VoiceScriptManagerController get _c => widget.controller;

  bool _showSettingsBanner = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.load();
    });
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (_c.phase == ManagerPhase.recording && _showSettingsBanner) {
      _showSettingsBanner = false;
    }
    _maybeShowError();
    if (mounted) setState(() {});
  }

  AppLocalizations? get _l10n => AppLocalizations.of(context);

  void _maybeShowError() {
    final error = _c.error;
    if (error == RecordingError.none) return;
    final l10n = _l10n;
    if (error == RecordingError.permissionPermanentlyDenied) {
      _showSettingsBanner = true;
      _c.clearError();
      return;
    }
    final message = switch (error) {
      RecordingError.permissionDenied =>
        l10n?.voiceMicDenied ?? 'Microphone permission is required to record.',
      RecordingError.startFailed =>
        l10n?.voiceRecordFailed ?? 'Recording failed. Please try again.',
      RecordingError.saveFailed =>
        l10n?.voiceSaveFailed ?? 'Could not save the recording.',
      RecordingError.emptyRecording =>
        l10n?.voiceEmptyRecording ?? 'The recording file is missing or empty.',
      RecordingError.permissionPermanentlyDenied || RecordingError.none => '',
    };
    _c.clearError();
    if (!mounted || message.isEmpty) return;
    _toast(message);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: c.textPrimary)),
        backgroundColor: c.surfaceRaised,
      ),
    );
  }

  Future<void> _openSettings() async {
    final launcher =
        widget.onOpenSettings ?? VoiceRecorder.openPermissionSettings;
    await launcher();
  }

  CallProvider? _maybeCallProvider() {
    try {
      return context.read<CallProvider>();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final canPop =
        _c.phase != ManagerPhase.recording && _c.phase != ManagerPhase.review;
    return PopScope<Object?>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_c.phase != ManagerPhase.recording &&
            _c.phase != ManagerPhase.review) {
          return;
        }
        unawaited(_c.cancelRecording());
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          backgroundColor: c.background,
          foregroundColor: c.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            l10n?.voiceManagerTitle ?? 'Voice Script Manager',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: c.border),
          ),
        ),
        body: SafeArea(child: _buildBody()),
        floatingActionButton: _buildFab(),
      ),
    );
  }

  Widget? _buildFab() {
    if (_c.phase != ManagerPhase.list) return null;
    final l10n = _l10n;
    final blocked = widget.recordingBlocked;
    final label = l10n?.voiceCreateRecording ?? 'Create Recording';
    return Semantics(
      button: true,
      label: label,
      child: FloatingActionButton.extended(
        elevation: 0,
        highlightElevation: 0,
        backgroundColor: blocked ? c.surfaceRaised : c.accent,
        foregroundColor: blocked ? c.muted : c.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: blocked
            ? () => _toast(l10n?.voiceRecordBlocked ??
                'Finish the current call before recording.')
            : _c.startRecording,
        icon: const Icon(Icons.mic_rounded),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return switch (_c.phase) {
      ManagerPhase.loading =>
        Center(child: CircularProgressIndicator(color: c.accent)),
      ManagerPhase.recording => _RecordingView(controller: _c, l10n: _l10n),
      ManagerPhase.review => _ReviewView(
          controller: _c,
          l10n: _l10n,
          onSave: _promptSave,
        ),
      ManagerPhase.list => _buildListPhase(),
    };
  }

  Widget _buildListPhase() {
    final content = _c.isEmpty ? _buildEmpty() : _buildList();
    if (!_showSettingsBanner) return content;
    final l10n = _l10n;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                Icon(Icons.mic_off_rounded, color: c.warning, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.voiceMicDeniedForever ??
                            'Microphone access is blocked. Enable it in system settings.',
                        style: TextStyle(
                          color: c.warningText,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        key: const ValueKey<String>('open_settings_button'),
                        style: TextButton.styleFrom(
                          foregroundColor: c.accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        onPressed: _openSettings,
                        child: Text(
                          l10n?.voiceOpenSettings ?? 'Open Settings',
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n?.voiceCancel ?? 'Dismiss',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => setState(() => _showSettingsBanner = false),
                  icon: Icon(Icons.close_rounded, color: c.muted, size: 18),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: content),
      ],
    );
  }

  Widget _buildEmpty() {
    final l10n = _l10n;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 32, 28, 104),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: (constraints.maxWidth - 56).clamp(0.0, double.infinity),
            minHeight:
                (constraints.maxHeight - 136).clamp(0.0, double.infinity),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: c.surfaceRaised,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mic_none_rounded,
                      color: c.muted,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n?.voiceEmptyTitle ?? 'No voice scripts yet',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n?.voiceEmptyBody ??
                        'Record your own emergency voice script to play during a simulated call.',
                    style: TextStyle(
                      color: c.muted,
                      fontSize: 14,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    final l10n = _l10n;
    final scenarios = _c.scenarios;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
          itemCount: scenarios.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final scenario = scenarios[index];
            final isSelected = scenario.id == widget.selectedScenarioId;
            final isPreviewing = _c.previewingId == scenario.id;
            return _ScenarioTile(
              scenario: scenario,
              isSelected: isSelected,
              isPreviewing: isPreviewing,
              l10n: l10n,
              onPreviewToggle: () async {
                if (isPreviewing) {
                  await _c.stopPreview();
                } else {
                  await _c.previewScenario(scenario);
                }
              },
              onUse: () => Navigator.of(context).pop(scenario),
              onRename: () => _promptRename(scenario),
              onDelete: () => _confirmDelete(scenario),
            );
          },
        ),
      ),
    );
  }

  Future<void> _promptSave() async {
    final l10n = _l10n;
    final result = await _showNameSheet(
      title: l10n?.voiceSaveTitle ?? 'Save recording',
      saveLabel: l10n?.voiceSave ?? 'Save',
    );
    if (result == null) return;
    final saved = await _c.save(name: result.$1, description: result.$2);
    if (saved != null && mounted) {
      _toast(l10n?.voiceSavedSuccess ?? 'Voice script saved.');
    }
  }

  Future<void> _promptRename(VoiceScenario scenario) async {
    final l10n = _l10n;
    final result = await _showNameSheet(
      title: l10n?.voiceRenameTitle ?? 'Rename',
      saveLabel: l10n?.voiceSave ?? 'Save',
      initialName: scenario.name,
      initialDescription: scenario.description,
    );
    if (result == null) return;
    await _c.rename(scenario.id, name: result.$1, description: result.$2);
    if (!mounted) return;
    final callProvider = _maybeCallProvider();
    if (callProvider != null &&
        (callProvider.selectedVoiceScenarioId == scenario.id ||
            widget.selectedScenarioId == scenario.id)) {
      callProvider.updateRecordedVoiceName(scenario.id, result.$1);
    }
  }

  Future<void> _confirmDelete(VoiceScenario scenario) async {
    final l10n = _l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(
          l10n?.voiceDeleteTitle ?? 'Delete recording?',
          style: TextStyle(color: c.textPrimary),
        ),
        content: Text(
          l10n?.voiceDeleteBody ??
              'This permanently removes the recording from this device.',
          style: TextStyle(color: c.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n?.voiceCancel ?? 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              l10n?.voiceDelete ?? 'Delete',
              style: TextStyle(color: c.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _c.delete(scenario.id);
      if (mounted) {
        final callProvider = _maybeCallProvider();
        if (callProvider != null &&
            callProvider.selectedVoiceScenarioId == scenario.id) {
          callProvider.clearRecordedVoice();
        }
        _toast(l10n?.voiceDeletedSuccess ?? 'Recording deleted.');
      }
    }
  }

  /// Returns (name, description) or null if cancelled.
  Future<(String, String)?> _showNameSheet({
    required String title,
    required String saveLabel,
    String initialName = '',
    String initialDescription = '',
  }) {
    final l10n = _l10n;
    return showModalBottomSheet<(String, String)>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ScenarioNameSheet(
        title: title,
        saveLabel: saveLabel,
        initialName: initialName,
        initialDescription: initialDescription,
        nameLabel: l10n?.voiceNameLabel ?? 'Scenario name',
        descriptionLabel:
            l10n?.voiceDescriptionLabel ?? 'Description (optional)',
        emptyNameError: l10n?.voiceNameRequired ??
            'Please enter a name for this recording.',
      ),
    );
  }
}

class _ScenarioNameSheet extends StatefulWidget {
  const _ScenarioNameSheet({
    required this.title,
    required this.saveLabel,
    required this.initialName,
    required this.initialDescription,
    required this.nameLabel,
    required this.descriptionLabel,
    required this.emptyNameError,
  });

  final String title;
  final String saveLabel;
  final String initialName;
  final String initialDescription;
  final String nameLabel;
  final String descriptionLabel;
  final String emptyNameError;

  @override
  State<_ScenarioNameSheet> createState() => _ScenarioNameSheetState();
}

class _ScenarioNameSheetState extends State<_ScenarioNameSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _descController = TextEditingController(text: widget.initialDescription);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _nameError = widget.emptyNameError);
      return;
    }
    Navigator.of(context).pop((trimmed, _descController.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 4,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              autofocus: true,
              style: TextStyle(color: c.textPrimary),
              onChanged: (value) {
                if (_nameError != null && value.trim().isNotEmpty) {
                  setState(() => _nameError = null);
                }
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: widget.nameLabel,
                labelStyle: TextStyle(color: c.muted),
                errorText: _nameError,
                errorStyle: TextStyle(color: c.danger),
                filled: true,
                fillColor: c.field,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.accent),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.danger),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.danger),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              style: TextStyle(color: c.textPrimary),
              maxLines: 2,
              decoration: InputDecoration(
                labelText: widget.descriptionLabel,
                labelStyle: TextStyle(color: c.muted),
                filled: true,
                fillColor: c.field,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: c.accent),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _submit,
              child: Text(
                widget.saveLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioTile extends StatelessWidget {
  const _ScenarioTile({
    required this.scenario,
    required this.isSelected,
    required this.isPreviewing,
    required this.l10n,
    required this.onPreviewToggle,
    required this.onUse,
    required this.onRename,
    required this.onDelete,
  });

  final VoiceScenario scenario;
  final bool isSelected;
  final bool isPreviewing;
  final AppLocalizations? l10n;
  final VoidCallback onPreviewToggle;
  final VoidCallback onUse;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final previewLabel = isPreviewing
        ? (l10n?.voiceStopPreview ?? 'Stop preview')
        : (l10n?.voicePreview ?? 'Preview');
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isSelected ? c.accent : c.border),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Semantics(
                button: true,
                label: previewLabel,
                child: IconButton(
                  tooltip: previewLabel,
                  onPressed: onPreviewToggle,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor:
                        isPreviewing ? c.selectedFill : c.surfaceRaised,
                    foregroundColor: isPreviewing ? c.accent : c.textPrimary,
                    shape: const CircleBorder(),
                  ),
                  icon: Icon(
                    isPreviewing
                        ? Icons.stop_rounded
                        : Icons.play_arrow_rounded,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      scenario.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (scenario.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        scenario.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: c.surfaceRaised,
                icon: Icon(Icons.more_vert_rounded, color: c.muted),
                onSelected: (value) {
                  switch (value) {
                    case 'rename':
                      onRename();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'rename',
                    child: Text(l10n?.voiceRename ?? 'Rename'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(l10n?.voiceDelete ?? 'Delete'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceRaised,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    scenario.formattedDuration,
                    style: TextStyle(
                      color: c.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (isSelected)
                  TextButton.icon(
                    onPressed: onUse,
                    style: TextButton.styleFrom(
                      backgroundColor: c.selectedFill,
                      foregroundColor: c.accent,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      l10n?.voiceSelectedForCall ?? 'Selected for call',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: onUse,
                    style: TextButton.styleFrom(
                      foregroundColor: c.accent,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.call_rounded, size: 17),
                    label: Text(
                      l10n?.voiceUseForCall ?? 'Use for call',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordingView extends StatelessWidget {
  const _RecordingView({required this.controller, required this.l10n});

  final VoiceScriptManagerController controller;
  final AppLocalizations? l10n;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final paused = controller.isPaused;
    final statusText = paused
        ? (l10n?.voicePaused ?? 'Paused')
        : (l10n?.voiceRecordingNow ?? 'Recording...');

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: (constraints.maxWidth - 48).clamp(0.0, double.infinity),
            minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: paused ? c.muted : c.danger,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            statusText,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      controller.formattedElapsed,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 52,
                        fontWeight: FontWeight.w300,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _AmplitudeLevelMeter(
                    level: paused ? 0.0 : controller.level,
                    isPaused: paused,
                  ),
                  const SizedBox(height: 36),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: controller.cancelRecording,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: c.surface,
                          foregroundColor: c.textPrimary,
                          minimumSize: const Size(48, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          side: BorderSide(color: c.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        label: Text(l10n?.voiceCancel ?? 'Cancel'),
                      ),
                      FilledButton.icon(
                        onPressed: paused
                            ? controller.resumeRecording
                            : controller.pauseRecording,
                        style: FilledButton.styleFrom(
                          backgroundColor: c.surfaceRaised,
                          foregroundColor: c.textPrimary,
                          minimumSize: const Size(48, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: Icon(
                          paused ? Icons.mic_rounded : Icons.pause_rounded,
                          size: 20,
                        ),
                        label: Text(
                          paused
                              ? (l10n?.voiceResume ?? 'Resume')
                              : (l10n?.voicePause ?? 'Pause'),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: controller.stopRecording,
                        style: FilledButton.styleFrom(
                          backgroundColor: c.danger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.stop_rounded, size: 20),
                        label: Text(
                          l10n?.voiceStop ?? 'Stop',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deterministic 11-bar symmetric studio amplitude visualizer.
class _AmplitudeLevelMeter extends StatelessWidget {
  const _AmplitudeLevelMeter({
    required this.level,
    required this.isPaused,
  });

  static const _barWeights = <double>[
    0.24,
    0.40,
    0.58,
    0.76,
    0.90,
    1.0,
    0.90,
    0.76,
    0.58,
    0.40,
    0.24,
  ];

  final double level;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final clamped = level.clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: SizedBox(
        key: const Key('voice_recording_level_meter'),
        height: 60,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < _barWeights.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Container(
                width: 6,
                height: isPaused
                    ? 8.0 + (8.0 * _barWeights[i])
                    : 8.0 + (48.0 * _barWeights[i] * (0.18 + 0.82 * clamped)),
                decoration: BoxDecoration(
                  color: isPaused ? c.border : c.accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({
    required this.controller,
    required this.l10n,
    required this.onSave,
  });

  final VoiceScriptManagerController controller;
  final AppLocalizations? l10n;
  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) {
    final c = GhostPalette.of(context);
    final isPreviewing = controller.previewingId == '__pending__';
    final scaledText = MediaQuery.textScalerOf(context).scale(14);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackActions = constraints.maxWidth < 340 || scaledText > 20;
        final retakeButton = OutlinedButton.icon(
          onPressed: controller.retake,
          style: OutlinedButton.styleFrom(
            backgroundColor: c.surface,
            foregroundColor: c.textPrimary,
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            side: BorderSide(color: c.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: Text(l10n?.voiceRetake ?? 'Retake'),
        );
        final saveButton = FilledButton.icon(
          onPressed: () => onSave(),
          style: FilledButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: c.onAccent,
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.save_rounded, size: 20),
          label: Text(
            l10n?.voiceSave ?? 'Save',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (constraints.maxWidth - 48).clamp(0.0, double.infinity),
              minHeight:
                  (constraints.maxHeight - 48).clamp(0.0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: c.selectedFill,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.graphic_eq_rounded,
                                color: c.accent,
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n?.voiceReviewTitle ?? 'Recording captured',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              controller.formattedElapsed,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 32,
                                fontWeight: FontWeight.w300,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () => isPreviewing
                                ? controller.stopPreview()
                                : controller.previewPending(),
                            style: FilledButton.styleFrom(
                              backgroundColor: isPreviewing
                                  ? c.selectedFill
                                  : c.surfaceRaised,
                              foregroundColor:
                                  isPreviewing ? c.accent : c.textPrimary,
                              minimumSize: const Size.fromHeight(48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: Icon(
                              isPreviewing
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                              size: 22,
                            ),
                            label: Text(
                              isPreviewing
                                  ? (l10n?.voiceStopPreview ?? 'Stop preview')
                                  : (l10n?.voicePreview ?? 'Preview'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (stackActions) ...[
                      saveButton,
                      const SizedBox(height: 10),
                      retakeButton,
                    ] else
                      Row(
                        children: [
                          Expanded(child: retakeButton),
                          const SizedBox(width: 12),
                          Expanded(child: saveButton),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: controller.cancelRecording,
                        style: TextButton.styleFrom(
                          foregroundColor: c.muted,
                          minimumSize: const Size(48, 48),
                        ),
                        child: Text(l10n?.voiceCancel ?? 'Cancel'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
