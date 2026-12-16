import 'package:material_ui/material_ui.dart';

/// Selectable accent colours. Index is persisted, so append only.
enum AccentColor {
  pitchGreen('FPL Green', Color(0xFF00B864), Color(0xFFFFE53B)),
  emerald('Emerald', Color(0xFF0E9F6E), Color(0xFFFFE53B)),
  blue('Blue', Color(0xFF1F3BF5), Color(0xFFD4FF3A)),
  purple('Purple', Color(0xFF6A2BFF), Color(0xFFD4FF3A)),
  orange('Orange', Color(0xFFFF5F14), Color(0xFFFFF04A)),
  red('Red', Color(0xFFEE2341), Color(0xFFFFE53B)),
  teal('Teal', Color(0xFF00A0A8), Color(0xFFD4FF3A));

  const AccentColor(this.label, this.color, this.highlight);
  final String label;

  /// Main brand colour: colour bands, navigation bar, primary actions.
  final Color color;

  /// Neon highlight used on stickers, tags and the selected tab.
  final Color highlight;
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
  static const double radius = 18;
  static const double radiusS = 12;
  static const double page = 16;

  /// Outline width of cards, buttons and stickers.
  static const double stroke = 2.4;

  /// Offset of the hard "sticker" shadow.
  static const Offset shadow = Offset(3, 4);
}

/// Font families bundled with the app (SIL Open Font License).
abstract final class AppFonts {
  /// Heavy display face for titles, big numbers and labels.
  static const display = 'ArchivoBlack';

  /// Text face for everything else.
  static const text = 'Archivo';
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
    this.ink = const Color(0xFF0B0B12),
    this.shadow = const Color(0xFF0B0B12),
    this.band = const Color(0xFF1F3BF5),
    this.onBand = Colors.white,
    this.highlight = const Color(0xFFD4FF3A),
    this.onHighlight = const Color(0xFF0B0B12),
    this.card = Colors.white,
    this.page = const Color(0xFFEEF0F5),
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

  /// Outline colour of cards, buttons and stickers.
  final Color ink;

  /// Colour of the hard offset shadow under cards.
  final Color shadow;

  /// Brand colour band (follows the chosen accent).
  final Color band;
  final Color onBand;

  /// Neon highlight for stickers, tags and the selected tab.
  final Color highlight;
  final Color onHighlight;

  final Color card;
  final Color page;

  Color fdrColor(int d) => fdr[d.clamp(1, 5)];
  Color fdrTextColor(int d) => fdrText[d.clamp(1, 5)];

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  static const _fdrLight = [
    Color(0x00000000),
    Color(0xFF00A95C),
    Color(0xFF4BE38F),
    Color(0xFFE4E6EE),
    Color(0xFFFF4D5E),
    Color(0xFFA0102E),
  ];
  static const _fdrDark = [
    Color(0x00000000),
    Color(0xFF00A95C),
    Color(0xFF3CD683),
    Color(0xFF3A3F52),
    Color(0xFFFF4D5E),
    Color(0xFFB0163A),
  ];
  static const _fdrTextLight = [
    Color(0x00000000),
    Colors.white,
    Color(0xFF0B0B12),
    Color(0xFF0B0B12),
    Colors.white,
    Colors.white,
  ];
  static const _fdrTextDark = [
    Color(0x00000000),
    Colors.white,
    Color(0xFF0B0B12),
    Color(0xFFEDEFF7),
    Colors.white,
    Colors.white,
  ];

  static const light = AppColors(
    success: Color(0xFF00965A),
    danger: Color(0xFFE0193A),
    warning: Color(0xFFB86E00),
    muted: Color(0xFF5E6477),
    cardBorder: Color(0xFFD3D7E3),
    pitchTop: Color(0xFF22A35A),
    pitchBottom: Color(0xFF168447),
    pitchLine: Color(0x66FFFFFF),
    skeletonBase: Color(0xFFDDE0EA),
    skeletonHighlight: Color(0xFFF3F4F8),
    fdr: _fdrLight,
    fdrText: _fdrTextLight,
  );

  static const dark = AppColors(
    success: Color(0xFF3DDC8F),
    danger: Color(0xFFFF5C72),
    warning: Color(0xFFFFC94D),
    muted: Color(0xFFA2A8BC),
    cardBorder: Color(0xFF30354A),
    pitchTop: Color(0xFF1A7A45),
    pitchBottom: Color(0xFF105A31),
    pitchLine: Color(0x55FFFFFF),
    skeletonBase: Color(0xFF23263A),
    skeletonHighlight: Color(0xFF30344A),
    fdr: _fdrDark,
    fdrText: _fdrTextDark,
    ink: Color(0xFF000000),
    card: Color(0xFF1C1F2E),
    page: Color(0xFF10121B),
  );

  AppColors withBrand(Color band, Color highlight, {Color? shadow}) => AppColors(
        success: success,
        danger: danger,
        warning: warning,
        muted: muted,
        cardBorder: cardBorder,
        pitchTop: pitchTop,
        pitchBottom: pitchBottom,
        pitchLine: pitchLine,
        skeletonBase: skeletonBase,
        skeletonHighlight: skeletonHighlight,
        fdr: fdr,
        fdrText: fdrText,
        ink: ink,
        shadow: shadow ?? this.shadow,
        band: band,
        onBand: AppTheme.onColor(band),
        highlight: highlight,
        onHighlight: AppTheme.onColor(highlight),
        card: card,
        page: page,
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
      ink: l(ink, other.ink),
      shadow: l(shadow, other.shadow),
      band: l(band, other.band),
      onBand: l(onBand, other.onBand),
      highlight: l(highlight, other.highlight),
      onHighlight: l(onHighlight, other.onHighlight),
      card: l(card, other.card),
      page: l(page, other.page),
    );
  }
}

/// Centralised theme factory. Every screen reads colours from the theme —
/// nothing is hard-coded per screen — so accent and brightness changes apply
/// instantly app-wide.
///
/// Visual language: bold colour bands, heavy display type, white cards with
/// thick dark outlines and hard offset shadows, and neon "sticker" tags.
class AppTheme {
  static const _font = AppFonts.text;
  static const _display = AppFonts.display;
  AppTheme._();

  /// Picks dark or white foreground, whichever has the higher WCAG contrast
  /// against [c].
  static Color onColor(Color c) {
    const dark = Color(0xFF0B0B12);
    final l = c.computeLuminance();
    final withWhite = 1.05 / (l + 0.05);
    final withDark = (l + 0.05) / (dark.computeLuminance() + 0.05);
    return withDark >= withWhite ? dark : Colors.white;
  }

  /// Darkens bright accents in light mode so text/icons keep WCAG contrast
  /// on light surfaces.
  static Color accentFor(Color accent, Brightness b) {
    final hsl = HSLColor.fromColor(accent);
    if (b == Brightness.dark) {
      // Lift dark accents so text in the accent colour stays readable.
      return accent.computeLuminance() < 0.12
          ? hsl.withLightness((hsl.lightness + 0.16).clamp(0.0, 1.0)).toColor()
          : accent;
    }
    if (accent.computeLuminance() > 0.35) {
      return hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
    }
    return accent;
  }

  /// Square-ish outlined shape used by buttons, inputs and sheets.
  static OutlinedBorder popShape(Color ink, {double radius = Gap.radiusS}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: ink, width: Gap.stroke),
      );

  static ThemeData build(Brightness brightness, AccentColor accentChoice) {
    final isDark = brightness == Brightness.dark;
    final accent = accentFor(accentChoice.color, brightness);
    final base = ColorScheme.fromSeed(seedColor: accentChoice.color, brightness: brightness);
    final ext = (isDark ? AppColors.dark : AppColors.light).withBrand(
      accentChoice.color,
      accentChoice.highlight,
      // On dark pages a black shadow disappears; use the brand colour.
      shadow: isDark ? accentChoice.color : null,
    );
    final bg = ext.page;
    final surface = ext.card;
    final surfaceHigh = isDark ? const Color(0xFF252939) : const Color(0xFFF6F7FA);
    final text = isDark ? const Color(0xFFF3F4FA) : const Color(0xFF0B0B12);
    final ink = ext.ink;

    final scheme = base.copyWith(
      primary: accent,
      onPrimary: onColor(accent),
      secondary: ext.highlight,
      onSecondary: ext.onHighlight,
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceHigh,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: isDark ? const Color(0xFF2B2F42) : const Color(0xFFE6E8F0),
      onSurfaceVariant: ext.muted,
      outline: ink,
      outlineVariant: isDark ? const Color(0xFF2E3245) : const Color(0xFFD5D8E2),
      error: ext.danger,
      inverseSurface: isDark ? const Color(0xFFF3F4FA) : const Color(0xFF0B0B12),
      onInverseSurface: isDark ? const Color(0xFF0B0B12) : Colors.white,
    );

    final baseText = (isDark ? Typography.material2021().white : Typography.material2021().black)
        .apply(fontFamily: _font);
    TextStyle disp(TextStyle? b, double size, {double spacing = -0.2}) => b!.merge(TextStyle(
          fontFamily: _display,
          fontSize: size,
          fontWeight: FontWeight.w400,
          letterSpacing: spacing,
          height: 1.08,
        ));
    final textTheme = baseText
        .copyWith(
          displayLarge: disp(baseText.displayLarge, 52, spacing: -1),
          displayMedium: disp(baseText.displayMedium, 42, spacing: -0.8),
          displaySmall: disp(baseText.displaySmall, 34, spacing: -0.6),
          headlineLarge: disp(baseText.headlineLarge, 30, spacing: -0.4),
          headlineMedium: disp(baseText.headlineMedium, 26, spacing: -0.3),
          headlineSmall: disp(baseText.headlineSmall, 22),
          titleLarge: disp(baseText.titleLarge, 19, spacing: 0),
          titleMedium: baseText.titleMedium!.merge(const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          titleSmall: baseText.titleSmall!.merge(const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          bodyLarge: baseText.bodyLarge!.merge(const TextStyle(fontWeight: FontWeight.w500)),
          bodyMedium: baseText.bodyMedium!.merge(const TextStyle(fontWeight: FontWeight.w500)),
          labelLarge: baseText.labelLarge!.merge(const TextStyle(fontWeight: FontWeight.w800)),
          labelSmall: baseText.labelSmall!
              .merge(const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 0.4)),
        )
        .apply(bodyColor: text, displayColor: text);

    final buttonText = const TextStyle(
        fontFamily: _display, fontWeight: FontWeight.w400, fontSize: 15, letterSpacing: 0.2);
    final shape = popShape(ink);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: _font,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      textTheme: textTheme,
      extensions: [ext],
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      iconTheme: IconThemeData(color: text),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall?.copyWith(color: text),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: ink, width: Gap.stroke),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ext.band,
        surfaceTintColor: Colors.transparent,
        indicatorColor: ext.highlight,
        indicatorShape: popShape(ink),
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontFamily: _display,
              fontSize: 10.5,
              letterSpacing: 0.2,
              color: ext.onBand,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              color: s.contains(WidgetState.selected) ? ext.onHighlight : ext.onBand,
            )),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: ext.highlight,
        side: BorderSide(color: ink, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(fontFamily: _font, color: text, fontWeight: FontWeight.w800, fontSize: 13),
        secondaryLabelStyle:
            TextStyle(fontFamily: _font, color: ext.onHighlight, fontWeight: FontWeight.w800, fontSize: 13),
        checkmarkColor: ext.onHighlight,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: ink, width: Gap.stroke),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: ink, width: Gap.stroke),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radiusS),
          borderSide: BorderSide(color: ext.band, width: Gap.stroke + 0.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 50)),
          shape: WidgetStatePropertyAll(shape),
          textStyle: WidgetStatePropertyAll(buttonText),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled)
              ? (isDark ? const Color(0xFF2B2F42) : const Color(0xFFD9DCE5))
              : ext.highlight),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled) ? ext.muted : ext.onHighlight),
          side: WidgetStateProperty.resolveWith((s) => BorderSide(
              color: s.contains(WidgetState.disabled) ? ext.muted.withValues(alpha: 0.4) : ink,
              width: Gap.stroke)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          backgroundColor: surface,
          foregroundColor: text,
          side: BorderSide(color: ink, width: Gap.stroke),
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? ext.highlight : accent,
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w800, fontSize: 14.5),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ext.highlight,
        foregroundColor: ext.onHighlight,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: popShape(ink, radius: 16),
        extendedTextStyle: buttonText,
      ),
      dividerTheme: DividerThemeData(
          color: isDark ? const Color(0xFF2E3245) : const Color(0xFFDADDE6), space: 1, thickness: 1.2),
      listTileTheme: ListTileThemeData(
        iconColor: text,
        titleTextStyle: TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, fontSize: 15.5, color: text),
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.l),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: ink,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          side: BorderSide(color: ink, width: Gap.stroke),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall?.copyWith(color: text),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: ink, width: Gap.stroke),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: popShape(ink),
        textStyle: TextStyle(fontFamily: _font, fontWeight: FontWeight.w700, color: text),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink == Colors.black ? const Color(0xFFF3F4FA) : ink,
        contentTextStyle: TextStyle(
            fontFamily: _font,
            fontWeight: FontWeight.w700,
            color: isDark ? const Color(0xFF0B0B12) : Colors.white),
        actionTextColor: isDark ? accent : ext.highlight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: ext.highlight, width: 2),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: ext.onHighlight,
        unselectedLabelColor: text,
        indicator: ShapeDecoration(
          color: ext.highlight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: ink, width: 2),
          ),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
        labelStyle: const TextStyle(fontFamily: _display, fontSize: 12.5, letterSpacing: 0.1),
        unselectedLabelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w800, fontSize: 13),
        splashBorderRadius: BorderRadius.circular(10),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? ink : (isDark ? ext.muted : Colors.white)),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
            ? ext.highlight
            : (isDark ? const Color(0xFF2B2F42) : const Color(0xFFD9DCE5))),
        trackOutlineColor: WidgetStatePropertyAll(ink),
        trackOutlineWidth: const WidgetStatePropertyAll(2),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? ext.highlight : Colors.transparent),
        checkColor: WidgetStatePropertyAll(ext.onHighlight),
        side: BorderSide(color: ink, width: 2),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: ink, width: Gap.stroke)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? ext.highlight : surface),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? ext.onHighlight : text),
          textStyle: const WidgetStatePropertyAll(
              TextStyle(fontFamily: _font, fontWeight: FontWeight.w900, fontSize: 13.5)),
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusS))),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: isDark ? ext.highlight : ext.band,
        linearTrackColor: isDark ? const Color(0xFF2B2F42) : const Color(0xFFDADDE6),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ext.band,
        thumbColor: ext.highlight,
        inactiveTrackColor: isDark ? const Color(0xFF2B2F42) : const Color(0xFFDADDE6),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: ink == Colors.black ? const Color(0xFF2B2F42) : ink,
            borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontFamily: _font, color: Colors.white, fontWeight: FontWeight.w700),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      }),
    );
  }
}
