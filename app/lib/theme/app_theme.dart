import 'package:flutter/material.dart';

/// Corner radius of cards and of buttons and other controls.
const double kCardRadius = 18;
const double kControlRadius = 14;

/// The bundled typeface of the PrediVit design.
const String kFontFamily = 'Figtree';

/// The two brand colours of Day mode.
const Color kBurgundy = Color(0xFF790B13);
const Color kIvory = Color(0xFFFFF0DC);

/// Every app-specific colour. Screens read these through `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.card,
    required this.cardAlt,
    required this.floating,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentAlt,
    required this.onAccent,
    required this.selected,
    required this.heartRate,
    required this.spo2,
    required this.activity,
    required this.battery,
    required this.gyro,
    required this.axisX,
    required this.axisY,
    required this.axisZ,
    required this.danger,
    required this.warning,
    required this.success,
    required this.info,
    required this.unknown,
    required this.onSeverity,
    required this.emergencyFill,
    required this.emergencyPressed,
    required this.onEmergency,
    required this.shadow,
    required this.hero,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.heroAccent,
    required this.brand,
    required this.brandAlt,
    required this.nav,
    required this.onNav,
    required this.navSelected,
    required this.onNavSelected,
    required this.chip,
    required this.onChip,
    required this.surfaceLine,
  });

  static const night = AppPalette(
    background: Color(0xFF000000),
    card: Color(0xFF141416),
    cardAlt: Color(0xFF1C1C20),
    floating: Color(0xFF1C1C20),
    border: Color(0xFF2B2B30),
    text: Color(0xFFF5F5F7),
    muted: Color(0xFFA1A1AA),
    accent: Color(0xFF6EE7B7),
    accentAlt: Color(0xFF67D5E8),
    onAccent: Color(0xFF04231A),
    selected: Color(0xFF12352A),
    heartRate: Color(0xFF6EE7B7),
    spo2: Color(0xFF67D5E8),
    activity: Color(0xFF6EE7B7),
    battery: Color(0xFFFDE68A),
    gyro: Color(0xFF6EE7B7),
    axisX: Color(0xFF6EE7B7),
    axisY: Color(0xFF67D5E8),
    axisZ: Color(0xFFFBBF24),
    danger: Color(0xFFFF5252),
    warning: Color(0xFFFBBF24),
    success: Color(0xFF34D399),
    info: Color(0xFF60A5FA),
    unknown: Color(0xFFA1A1AA),
    onSeverity: Color(0xFF141416),
    emergencyFill: Color(0xFFDC2626),
    emergencyPressed: Color(0xFFB91C1C),
    onEmergency: Color(0xFFFFFFFF),
    shadow: Color(0x99000000),
    hero: Color(0xFF141416),
    heroEnd: Color(0xFF17191A),
    onHero: Color(0xFFF5F5F7),
    onHeroMuted: Color(0xFFA1A1AA),
    heroAccent: Color(0xFF6EE7B7),
    brand: Color(0xFF6EE7B7),
    brandAlt: Color(0xFFFFFFFF),
    nav: Color(0xFF141416),
    onNav: Color(0xFFA1A1AA),
    navSelected: Color(0xFF12352A),
    onNavSelected: Color(0xFF6EE7B7),
    chip: Color(0xFF12352A),
    onChip: Color(0xFF6EE7B7),
    surfaceLine: Color(0xFF232327),
  );

  /// Deep crimson burgundy on warm ivory cream.
  static const day = AppPalette(
    background: kIvory,
    card: Color(0xFFFFEEDA),
    cardAlt: Color(0xFFFBE3C9),
    floating: Color(0xFFFFFBF5),
    border: Color(0xFFF1D9BF),
    text: Color(0xFF4A0A0F),
    muted: Color(0xFF75483F),
    accent: kBurgundy,
    accentAlt: Color(0xFFB0744F),
    onAccent: kIvory,
    selected: Color(0xFFF8D9BC),
    heartRate: kBurgundy,
    spo2: Color(0xFF9B2C3A),
    activity: Color(0xFF7A3B22),
    battery: Color(0xFF8A5300),
    gyro: kBurgundy,
    axisX: kBurgundy,
    axisY: Color(0xFFA86B45),
    axisZ: Color(0xFFC4505F),
    danger: Color(0xFFDC2626),
    warning: Color(0xFFB45309),
    success: Color(0xFF047857),
    info: Color(0xFF2563EB),
    unknown: Color(0xFF64748B),
    onSeverity: Color(0xFFFFFFFF),
    emergencyFill: Color(0xFFB91C2C),
    emergencyPressed: Color(0xFF991B1B),
    onEmergency: kIvory,
    shadow: Color(0x24883B22),
    hero: kBurgundy,
    heroEnd: Color(0xFF7E0C18),
    onHero: kIvory,
    onHeroMuted: Color(0xFFF2D5BD),
    heroAccent: kIvory,
    brand: Color(0xFF6D0004),
    brandAlt: Color(0xFFDEA880),
    nav: Color(0xFF750610),
    onNav: kIvory,
    navSelected: kIvory,
    onNavSelected: kBurgundy,
    chip: Color(0xFFFBDDBD),
    onChip: Color(0xFF6E1F18),
    surfaceLine: Color(0xFFFFF8EE),
  );

  final Color background;
  /// Primary panels.
  final Color card;
  /// Secondary panels.
  final Color cardAlt;
  /// Notifications, dialogs, tooltips and snack bars.
  final Color floating;
  final Color border;
  final Color text;
  /// Secondary text.
  final Color muted;
  final Color accent;
  /// Secondary accent. Too light in Day mode for small text.
  final Color accentAlt;
  final Color onAccent;
  /// Fill of the selected tab, chip or segment.
  final Color selected;
  final Color heartRate;
  final Color spo2;
  final Color activity;
  final Color battery;
  final Color gyro;
  final Color axisX;
  final Color axisY;
  final Color axisZ;
  /// Severity: critical or emergency.
  final Color danger;
  /// Severity: warning or medium.
  final Color warning;
  /// Severity: normal or safe.
  final Color success;
  /// Severity: information.
  final Color info;
  /// Severity: unknown or unavailable.
  final Color unknown;
  /// Text on a solid severity colour.
  final Color onSeverity;
  /// Filled SOS button and the active emergency card.
  final Color emergencyFill;
  final Color emergencyPressed;
  final Color onEmergency;
  final Color shadow;

  /// The dashboard's status and trend cards.
  final Color hero;
  final Color heroEnd;
  final Color onHero;
  final Color onHeroMuted;
  final Color heroAccent;

  /// The two colours of the logo and wordmark.
  final Color brand;
  final Color brandAlt;

  /// Bottom navigation bar.
  final Color nav;
  final Color onNav;
  final Color navSelected;
  final Color onNavSelected;

  /// Small status labels on dashboard cards.
  final Color chip;
  final Color onChip;

  /// The fine highlight around a light card.
  final Color surfaceLine;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: mix(background, other.background),
      card: mix(card, other.card),
      cardAlt: mix(cardAlt, other.cardAlt),
      floating: mix(floating, other.floating),
      border: mix(border, other.border),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      accentAlt: mix(accentAlt, other.accentAlt),
      onAccent: mix(onAccent, other.onAccent),
      selected: mix(selected, other.selected),
      heartRate: mix(heartRate, other.heartRate),
      spo2: mix(spo2, other.spo2),
      activity: mix(activity, other.activity),
      battery: mix(battery, other.battery),
      gyro: mix(gyro, other.gyro),
      axisX: mix(axisX, other.axisX),
      axisY: mix(axisY, other.axisY),
      axisZ: mix(axisZ, other.axisZ),
      danger: mix(danger, other.danger),
      warning: mix(warning, other.warning),
      success: mix(success, other.success),
      info: mix(info, other.info),
      unknown: mix(unknown, other.unknown),
      onSeverity: mix(onSeverity, other.onSeverity),
      emergencyFill: mix(emergencyFill, other.emergencyFill),
      emergencyPressed: mix(emergencyPressed, other.emergencyPressed),
      onEmergency: mix(onEmergency, other.onEmergency),
      shadow: mix(shadow, other.shadow),
      hero: mix(hero, other.hero),
      heroEnd: mix(heroEnd, other.heroEnd),
      onHero: mix(onHero, other.onHero),
      onHeroMuted: mix(onHeroMuted, other.onHeroMuted),
      heroAccent: mix(heroAccent, other.heroAccent),
      brand: mix(brand, other.brand),
      brandAlt: mix(brandAlt, other.brandAlt),
      nav: mix(nav, other.nav),
      onNav: mix(onNav, other.onNav),
      navSelected: mix(navSelected, other.navSelected),
      onNavSelected: mix(onNavSelected, other.onNavSelected),
      chip: mix(chip, other.chip),
      onChip: mix(onChip, other.onChip),
      surfaceLine: mix(surfaceLine, other.surfaceLine),
    );
  }
}

extension AppThemeContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

/// Component styles for both modes.
class AppTheme {
  static final ThemeData light = _build(Brightness.light, AppPalette.day);
  static final ThemeData dark = _build(Brightness.dark, AppPalette.night);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: palette.accent,
          brightness: brightness,
        ).copyWith(
          primary: palette.accent,
          onPrimary: palette.onAccent,
          secondary: palette.accentAlt,
          secondaryContainer: palette.selected,
          onSecondaryContainer: palette.text,
          surface: palette.card,
          onSurface: palette.text,
          onSurfaceVariant: palette.muted,
          surfaceContainerHigh: palette.floating,
          surfaceContainerHighest: palette.cardAlt,
          outline: palette.muted,
          outlineVariant: palette.border,
          error: palette.danger,
        );
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kControlRadius),
    );
    final panel = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kCardRadius),
      side: BorderSide(color: palette.border),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: kFontFamily,
      // Glyphs missing from the brand font, such as arrows.
      fontFamilyFallback: const ['Roboto'],
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      dividerColor: palette.border,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        titleTextStyle: TextStyle(
          fontFamily: kFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: palette.text,
        ),
        backgroundColor: palette.background,
        foregroundColor: palette.text,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerTheme: DividerThemeData(color: palette.border),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: control,
          side: BorderSide(color: palette.border),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: control),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.selected,
        side: BorderSide(color: palette.border),
        shape: control,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.card,
          selectedBackgroundColor: palette.selected,
          selectedForegroundColor: palette.text,
          side: BorderSide(color: palette.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.floating,
        shape: panel,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.floating,
        contentTextStyle: TextStyle(color: palette.text),
        shape: panel,
      ),
    );
  }
}
