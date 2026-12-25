import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const fontFamily = 'Cairo';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.light,
      primary: AppColors.gold,
      onPrimary: AppColors.navy,
      secondary: AppColors.navy,
      onSecondary: AppColors.gold,
      surface: AppColors.paper,
      onSurface: AppColors.navy,
      error: AppColors.danger,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.paper,
      dividerColor: AppColors.gold,
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: AppColors.navy,
        displayColor: AppColors.navy,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: AppColors.gold,
          fontWeight: FontWeight.w700,
        ),
      ),
      switchTheme: _switch,
    );
  }

  static ThemeData get dark {
    const ink = Color(0xFFF3F5FA);
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.dark,
      primary: AppColors.gold,
      onPrimary: AppColors.navy,
      secondary: AppColors.gold,
      onSecondary: AppColors.navy,
      surface: const Color(0xFF0C234F),
      onSurface: ink,
      error: AppColors.danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF071428),
      dividerColor: AppColors.gold,
      textTheme: ThemeData.dark().textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: ink,
        displayColor: ink,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.gold,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: AppColors.navy,
          fontWeight: FontWeight.w700,
        ),
      ),
      switchTheme: _switch,
    );
  }

  static SwitchThemeData get _switch => SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(AppColors.navy),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.gold
              : AppColors.paper,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(AppColors.gold),
        trackOutlineWidth: const WidgetStatePropertyAll(2.5),
      );
}
