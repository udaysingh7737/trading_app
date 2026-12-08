import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color gain = Color(0xFF22C55E);
  static const Color loss = Color(0xFFEF4444);
  static const Color neutral = Color(0xFF9CA3AF);
  static const Color background = Color(0xFF0B0F14);
  static const Color surface = Color(0xFF131A22);
  static const Color seed = Color(0xFF3B82F6);

  /// Green for positive, red for negative, grey for zero.
  static Color forSign(int sign) =>
      sign > 0 ? gain : (sign < 0 ? loss : neutral);
}

abstract final class AppText {
  /// Tabular (fixed-width) digits so columns of prices don't jitter as
  /// values change on every tick.
  static const TextStyle numeric = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.seed,
    brightness: Brightness.dark,
  ).copyWith(surface: AppColors.surface);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.4),
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
