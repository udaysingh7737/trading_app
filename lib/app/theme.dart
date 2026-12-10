import 'package:flutter/material.dart';

enum AppThemeMode {
  dark('Dark'),
  oled('OLED Black'),
  light('Light');

  const AppThemeMode(this.label);
  final String label;
}

abstract final class AppColors {
  static const Color gain = Color(0xFF22C55E);
  static const Color gainText = Color(0xFF4ADE80);
  static const Color loss = Color(0xFFEF4444);
  static const Color lossText = Color(0xFFF87171);
  static const Color accent = Color(0xFF34D399);
  static const Color accentGlow = Color(0xFF10B981);
  static const Color neutral = Color(0xFF8B95A5);
  static const Color background = Color(0xFF0B0F14);
  static const Color surface = Color(0xFF121821);
  static const Color surfaceElevated = Color(0xFF161E28);
  static const Color navBar = Color(0xFF0E141B);
  static const Color border = Color(0x14FFFFFF);
  static const Color seed = Color(0xFF10B981);

  /// Green for positive, red for negative, grey for zero.
  static Color forSign(int sign) =>
      sign > 0 ? gain : (sign < 0 ? loss : neutral);

  /// Brighter foreground tint for text/icons inside dark badges.
  static Color textForSign(int sign) =>
      sign > 0 ? gainText : (sign < 0 ? lossText : neutral);
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.navBar,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.gainText,
    required this.lossText,
    required this.accent,
    required this.isLight,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color navBar;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color gainText;
  final Color lossText;
  final Color accent;
  final bool isLight;

  static const AppPalette dark = AppPalette(
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceElevated: AppColors.surfaceElevated,
    navBar: AppColors.navBar,
    border: AppColors.border,
    textPrimary: Colors.white,
    textSecondary: AppColors.neutral,
    gainText: AppColors.gainText,
    lossText: AppColors.lossText,
    accent: AppColors.accent,
    isLight: false,
  );

  static const AppPalette oled = AppPalette(
    background: Color(0xFF000000),
    surface: Color(0xFF0A0E14),
    surfaceElevated: Color(0xFF121822),
    navBar: Color(0xFF05070A),
    border: Color(0x18FFFFFF),
    textPrimary: Colors.white,
    textSecondary: AppColors.neutral,
    gainText: AppColors.gainText,
    lossText: AppColors.lossText,
    accent: AppColors.accent,
    isLight: false,
  );

  static const AppPalette light = AppPalette(
    background: Color(0xFFF4F6F9),
    surface: Colors.white,
    surfaceElevated: Color(0xFFEDF1F5),
    navBar: Colors.white,
    border: Color(0x1A0F172A),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF64748B),
    gainText: Color(0xFF15803D),
    lossText: Color(0xFFB91C1C),
    accent: Color(0xFF059669),
    isLight: true,
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? dark;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? navBar,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? gainText,
    Color? lossText,
    Color? accent,
    bool? isLight,
  }) =>
      AppPalette(
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceElevated: surfaceElevated ?? this.surfaceElevated,
        navBar: navBar ?? this.navBar,
        border: border ?? this.border,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        gainText: gainText ?? this.gainText,
        lossText: lossText ?? this.lossText,
        accent: accent ?? this.accent,
        isLight: isLight ?? this.isLight,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      navBar: Color.lerp(navBar, other.navBar, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      gainText: Color.lerp(gainText, other.gainText, t)!,
      lossText: Color.lerp(lossText, other.lossText, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      isLight: t < 0.5 ? isLight : other.isLight,
    );
  }
}

abstract final class AppText {
  /// Tabular (fixed-width) digits so columns of prices don't jitter as
  /// values change on every tick.
  static const TextStyle numeric = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

ThemeData buildAppTheme([AppThemeMode mode = AppThemeMode.dark]) {
  final palette = switch (mode) {
    AppThemeMode.dark => AppPalette.dark,
    AppThemeMode.oled => AppPalette.oled,
    AppThemeMode.light => AppPalette.light,
  };
  final brightness = palette.isLight ? Brightness.light : Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.seed,
    brightness: brightness,
  ).copyWith(
    surface: palette.surface,
    surfaceContainerHighest: palette.surfaceElevated,
    onSurface: palette.textPrimary,
    onSurfaceVariant: palette.textSecondary,
    outlineVariant: palette.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [palette],
    scaffoldBackgroundColor: palette.background,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: palette.textPrimary,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: palette.border,
      thickness: 1,
      space: 1,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.border),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
