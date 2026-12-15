import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Colors used by the setup, countdown and voice script manager screens.
///
/// The dark palette is the original GhostBuster design. The light palette keeps
/// the same green identity with darker accents so text stays readable on white.
/// The call screens (incoming, active, ended) always use the dark call-screen
/// palette in `call_screen_components.dart`, because they imitate a real phone.
@immutable
class GhostPalette extends ThemeExtension<GhostPalette> {
  const GhostPalette({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.field,
    required this.border,
    required this.accent,
    required this.onAccent,
    required this.textPrimary,
    required this.muted,
    required this.subtle,
    required this.hint,
    required this.selectedFill,
    required this.avatarFill,
    required this.avatarIcon,
    required this.warning,
    required this.warningSurface,
    required this.warningText,
    required this.danger,
    required this.amber,
    required this.logoGlow,
  });

  final Color background;
  final Color surface;
  final Color surfaceRaised;

  /// Fill for inputs and tappable rows inside a card.
  final Color field;
  final Color border;
  final Color accent;

  /// Text and icons drawn on top of [accent].
  final Color onAccent;
  final Color textPrimary;
  final Color muted;

  /// Footnote text (disclaimer).
  final Color subtle;
  final Color hint;

  /// Fill for a selected chip.
  final Color selectedFill;
  final Color avatarFill;
  final Color avatarIcon;
  final Color warning;
  final Color warningSurface;
  final Color warningText;
  final Color danger;

  /// Countdown "live audio" indicator.
  final Color amber;

  /// Glow behind the GHOSTBUSTER logo.
  final Color logoGlow;

  static const dark = GhostPalette(
    background: Color(0xFF0B0D0F),
    surface: Color(0xFF15181B),
    surfaceRaised: Color(0xFF1D2126),
    field: Color(0xFF1B1F24),
    border: Color(0xFF262B31),
    accent: Color(0xFF34C759),
    onAccent: Color(0xFF061A0C),
    textPrimary: Color(0xFFF4F6F8),
    muted: Color(0xFF9099A3),
    subtle: Color(0xFF6B747E),
    hint: Color(0xFF6B747E),
    selectedFill: Color(0xFF1A2E20),
    avatarFill: Color(0xFF20262C),
    avatarIcon: Color(0xFFD4DCE4),
    warning: Color(0xFFE5A038),
    warningSurface: Color(0xFF261E12),
    warningText: Color(0xFFF5DCB0),
    danger: Color(0xFFEA4335),
    amber: Color(0xFFF5B041),
    logoGlow: Colors.transparent,
  );

  static const light = GhostPalette(
    background: Color(0xFFF3F4F6),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFEAEDF0),
    field: Color(0xFFF7F8FA),
    border: Color(0xFFDFE3E8),
    accent: Color(0xFF1B7F42),
    onAccent: Colors.white,
    textPrimary: Color(0xFF111418),
    muted: Color(0xFF555F6B),
    subtle: Color(0xFF687380),
    hint: Color(0xFF76818E),
    selectedFill: Color(0xFFE4F4EA),
    avatarFill: Color(0xFFE7ECEF),
    avatarIcon: Color(0xFF1B7F42),
    warning: Color(0xFF9A5500),
    warningSurface: Color(0xFFFFF4E5),
    warningText: Color(0xFF5E3700),
    danger: Color(0xFFD93025),
    amber: Color(0xFFA66D00),
    logoGlow: Colors.transparent,
  );

  /// The palette for the current theme. Falls back on the theme's brightness
  /// when a test harness builds a plain `MaterialApp` without the extension.
  static GhostPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<GhostPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  GhostPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? field,
    Color? border,
    Color? accent,
    Color? onAccent,
    Color? textPrimary,
    Color? muted,
    Color? subtle,
    Color? hint,
    Color? selectedFill,
    Color? avatarFill,
    Color? avatarIcon,
    Color? warning,
    Color? warningSurface,
    Color? warningText,
    Color? danger,
    Color? amber,
    Color? logoGlow,
  }) {
    return GhostPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      field: field ?? this.field,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      muted: muted ?? this.muted,
      subtle: subtle ?? this.subtle,
      hint: hint ?? this.hint,
      selectedFill: selectedFill ?? this.selectedFill,
      avatarFill: avatarFill ?? this.avatarFill,
      avatarIcon: avatarIcon ?? this.avatarIcon,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      warningText: warningText ?? this.warningText,
      danger: danger ?? this.danger,
      amber: amber ?? this.amber,
      logoGlow: logoGlow ?? this.logoGlow,
    );
  }

  @override
  GhostPalette lerp(ThemeExtension<GhostPalette>? other, double t) {
    if (other is! GhostPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return GhostPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      field: mix(field, other.field),
      border: mix(border, other.border),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      textPrimary: mix(textPrimary, other.textPrimary),
      muted: mix(muted, other.muted),
      subtle: mix(subtle, other.subtle),
      hint: mix(hint, other.hint),
      selectedFill: mix(selectedFill, other.selectedFill),
      avatarFill: mix(avatarFill, other.avatarFill),
      avatarIcon: mix(avatarIcon, other.avatarIcon),
      warning: mix(warning, other.warning),
      warningSurface: mix(warningSurface, other.warningSurface),
      warningText: mix(warningText, other.warningText),
      danger: mix(danger, other.danger),
      amber: mix(amber, other.amber),
      logoGlow: mix(logoGlow, other.logoGlow),
    );
  }
}

/// App-wide [ThemeData] for each brightness.
abstract final class GhostTheme {
  static ThemeData light() {
    const p = GhostPalette.light;
    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: p.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: p.accent,
        onPrimary: p.onAccent,
        surface: p.surface,
        onSurface: p.textPrimary,
        error: p.danger,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: p.background,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      extensions: const [p],
    );
  }

  static ThemeData dark() {
    const p = GhostPalette.dark;
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: p.background,
      colorScheme: ColorScheme.dark(
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.accent,
        surface: p.surface,
        onSurface: p.textPrimary,
        error: p.danger,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: p.background,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      extensions: const [p],
    );
  }
}

/// Where the theme choice is saved between launches.
abstract interface class ThemeModeStore {
  Future<ThemeMode?> read();
  Future<void> write(ThemeMode mode);
}

/// Saves the theme choice on the device with `shared_preferences`.
class SharedPreferencesThemeModeStore implements ThemeModeStore {
  static const _key = 'ghostbuster.themeMode';

  @override
  Future<ThemeMode?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_key);
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return null;
  }

  @override
  Future<void> write(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

/// Holds the user's light/dark/system choice. Without a [store] the choice is
/// kept in memory only, which is what tests use.
class ThemeController extends ChangeNotifier {
  ThemeController(
      {ThemeModeStore? store, ThemeMode initialMode = ThemeMode.system})
      : _store = store,
        _mode = initialMode;

  final ThemeModeStore? _store;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// Restores the saved choice. A storage failure keeps the current mode.
  Future<void> load() async {
    final store = _store;
    if (store == null) return;
    try {
      final saved = await store.read();
      if (saved != null && saved != _mode) {
        _mode = saved;
        notifyListeners();
      }
    } catch (error) {
      debugPrint('ThemeController: could not read theme mode: $error');
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      await _store?.write(mode);
    } catch (error) {
      debugPrint('ThemeController: could not save theme mode: $error');
    }
  }
}
