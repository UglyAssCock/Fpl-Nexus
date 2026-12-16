import 'package:material_ui/material_ui.dart';

/// Selectable accent colours. Index is persisted, so append only.
enum AccentColor {
  pitchGreen('FPL Green', Color(0xFF00C96B)),
  emerald('Emerald', Color(0xFF10B981)),
  blue('Blue', Color(0xFF3B82F6)),
  purple('Purple', Color(0xFF8B5CF6)),
  orange('Orange', Color(0xFFF97316)),
  red('Red', Color(0xFFEF4444)),
  teal('Teal', Color(0xFF14B8A6));

  const AccentColor(this.label, this.color);
  final String label;
  final Color color;
}

/// Spacing / radius tokens.
class Gap {
  Gap._();
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double radius = 16;
  static const double radiusS = 10;
  static const double page = 16;
}

/// Semantic colours that Material's ColorScheme does not cover.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.success,
    required this.danger,
    required this.warning,
    required this.muted,
    required this.cardBorder,
    required this.pitchTop,
    required this.pitchBottom,
    required this.pitchLine,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.fdr,
    required this.fdrText,
  });

  final Color success;
  final Color danger;
  final Color warning;
  final Color muted;
  final Color cardBorder;
  final Color pitchTop;
  final Color pitchBottom;
  final Color pitchLine;
  final Color skeletonBase;
  final Color skeletonHighlight;

  /// Fixture difficulty colours, index 1..5 (index 0 unused).
  final List<Color> fdr;
  final List<Color> fdrText;

  Color fdrColor(int d) => fdr[d.clamp(1, 5)];
  Color fdrTextColor(int d) => fdrText[d.clamp(1, 5)];

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  static const _fdrLight = [
    Color(0x00000000),
    Color(0xFF1B7F4B),
    Color(0xFF3DDC84),
    Color(0xFFE3E7EC),
    Color(0xFFF2545B),
    Color(0xFF8E1B2E),
  ];
  static const _fdrDark = [
    Color(0x00000000),
    Color(0xFF1F9D5C),
    Color(0xFF34C77B),
    Color(0xFF3A4452),
    Color(0xFFE2495A),
    Color(0xFF9B2335),
  ];
  static const _fdrTextLight = [
    Color(0x00000000),
    Colors.white,
    Color(0xFF0B3D20),
    Color(0xFF26303B),
    Colors.white,
    Colors.white,
  ];
  static const _fdrTextDark = [
    Color(0x00000000),
    Colors.white,
    Color(0xFF062512),
    Color(0xFFE6EAF0),
    Colors.white,
    Colors.white,
  ];

  static const light = AppColors(
    success: Color(0xFF14A05B),
    danger: Color(0xFFD93F4C),
    warning: Color(0xFFB86E00),
    muted: Color(0xFF6B7785),
    cardBorder: Color(0xFFE3E8EE),
    pitchTop: Color(0xFF2E9A5B),
    pitchBottom: Color(0xFF1F7A45),
    pitchLine: Color(0x55FFFFFF),
    skeletonBase: Color(0xFFE6EAEF),
    skeletonHighlight: Color(0xFFF5F7F9),
    fdr: _fdrLight,
    fdrText: _fdrTextLight,
  );

  static const dark = AppColors(
    success: Color(0xFF3DD68C),
    danger: Color(0xFFFF6B78),
    warning: Color(0xFFFFC14D),
    muted: Color(0xFF8D99A8),
    cardBorder: Color(0xFF222C38),
    pitchTop: Color(0xFF1B5E3A),
    pitchBottom: Color(0xFF12432A),
    pitchLine: Color(0x40FFFFFF),
    skeletonBase: Color(0xFF1A222C),
    skeletonHighlight: Color(0xFF252F3B),
    fdr: _fdrDark,
    fdrText: _fdrTextDark,
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      success: l(success, other.success),
      danger: l(danger, other.danger),
      warning: l(warning, other.warning),
      muted: l(muted, other.muted),
      cardBorder: l(cardBorder, other.cardBorder),
      pitchTop: l(pitchTop, other.pitchTop),
      pitchBottom: l(pitchBottom, other.pitchBottom),
      pitchLine: l(pitchLine, other.pitchLine),
      skeletonBase: l(skeletonBase, other.skeletonBase),
      skeletonHighlight: l(skeletonHighlight, other.skeletonHighlight),
      fdr: [for (var i = 0; i < fdr.length; i++) l(fdr[i], other.fdr[i])],
      fdrText: [
        for (var i = 0; i < fdrText.length; i++) l(fdrText[i], other.fdrText[i])
      ],
    );
  }
}

/// Centralised theme factory. Every screen reads colours from the theme —
/// nothing is hard-coded per screen — so accent and brightness changes apply
/// instantly app-wide.
class AppTheme {
  // Same family Material uses on Android; set explicitly so component
  // styles defined here match the text theme everywhere.
  static const _font = 'Roboto';
  AppTheme._();

  /// Picks dark or white foreground, whichever has the higher WCAG contrast
  /// against [c].
  static Color onColor(Color c) {
    const dark = Color(0xFF071018);
    final l = c.computeLuminance();
    final withWhite = 1.05 / (l + 0.05);
    final withDark = (l + 0.05) / (dark.computeLuminance() + 0.05);
    return withDark >= withWhite ? dark : Colors.white;
  }

  /// Darkens bright accents in light mode so text/icons keep WCAG contrast
  /// on light surfaces.
  static Color accentFor(Color accent, Brightness b) {
    if (b == Brightness.dark) return accent;
    final hsl = HSLColor.fromColor(accent);
    if (accent.computeLuminance() > 0.35) {
      return hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
    }
    return accent;
  }

  static ThemeData build(Brightness brightness, AccentColor accentChoice) {
    final isDark = brightness == Brightness.dark;
    final accent = accentFor(accentChoice.color, brightness);
    final base = ColorScheme.fromSeed(seedColor: accent, brightness: brightness);
    final bg = isDark ? const Color(0xFF0A0E13) : const Color(0xFFF3F5F8);
    final surface = isDark ? const Color(0xFF121821) : Colors.white;
    final surfaceHigh = isDark ? const Color(0xFF19212C) : const Color(0xFFF7F9FB);
    final text = isDark ? const Color(0xFFE9EEF4) : const Color(0xFF0E1620);
    final ext = isDark ? AppColors.dark : AppColors.light;

    final scheme = base.copyWith(
      primary: accent,
      onPrimary: onColor(accent),
      secondary: accent,
      onSecondary: onColor(accent),
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceHigh,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: isDark ? const Color(0xFF212B37) : const Color(0xFFEEF1F5),
      onSurfaceVariant: ext.muted,
      outline: ext.cardBorder,
      outlineVariant: ext.cardBorder,
      error: ext.danger,
    );

    final baseText = isDark ? Typography.material2021().white : Typography.material2021().black;
    final textTheme = baseText
        .copyWith(
          headlineSmall: baseText.headlineSmall!
              .merge(const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.4, fontSize: 24)),
          titleLarge: baseText.titleLarge!
              .merge(const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2, fontSize: 20)),
          titleMedium: baseText.titleMedium!.merge(const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          titleSmall: baseText.titleSmall!.merge(const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          labelSmall: baseText.labelSmall!
              .merge(const TextStyle(fontWeight: FontWeight.w600, fontSize: 11, letterSpacing: 0.3)),
        )
        .apply(bodyColor: text, displayColor: text);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      textTheme: textTheme,
      extensions: [ext],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: text),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: ext.cardBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: accent.withValues(alpha: 0.18),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: _font, 
              fontSize: 11.5,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: s.contains(WidgetState.selected) ? text : ext.muted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              color: s.contains(WidgetState.selected) ? accent : ext.muted,
            )),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: accent.withValues(alpha: 0.18),
        side: BorderSide(color: ext.cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(fontFamily: _font, color: text, fontWeight: FontWeight.w600, fontSize: 13),
        checkmarkColor: accent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: ext.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: ext.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusS + 2)),
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          side: BorderSide(color: ext.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusS + 2)),
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      dividerTheme: DividerThemeData(color: ext.cardBorder, space: 1, thickness: 1),
      listTileTheme: ListTileThemeData(
        iconColor: ext.muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.l),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: text,
        unselectedLabelColor: ext.muted,
        indicatorColor: accent,
        dividerColor: ext.cardBorder,
        labelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w500, fontSize: 14),
        indicatorSize: TabBarIndicatorSize.label,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onColor(accent) : ext.muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
            ? accent
            : (isDark ? const Color(0xFF212B37) : const Color(0xFFE3E8EE))),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? accent : ext.muted.withValues(alpha: 0.6)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: ext.cardBorder)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      }),
    );
  }
}
