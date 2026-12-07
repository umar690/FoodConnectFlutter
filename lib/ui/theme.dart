import 'package:material_ui/material_ui.dart';

/// Colours shared with the Android Java app.
class AppColors {
  AppColors._();

  static const primary = Color(0xFFE65100); // deep orange
  static const primaryDark = Color(0xFFBF360C);
  static const primaryLight = Color(0xFFFF8A3D);
  static const primaryContainer = Color(0xFFFFE7D6);
  static const secondary = Color(0xFF1B5E20); // dark green
  static const secondaryContainer = Color(0xFFE3F1E4);
  static const background = Colors.white;
  static const surfaceVariant = Color(0xFFF6F4F2);
  static const outline = Color(0xFFE6E1DC);
  static const textPrimary = Color(0xFF1F1B18);
  static const textSecondary = Color(0xFF6B625B);
  static const danger = Color(0xFFC62828);
  static const navInactive = Color(0xFF8A817A);
}

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.primaryDark,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondaryContainer,
    onSecondaryContainer: AppColors.secondary,
    error: AppColors.danger,
    onError: Colors.white,
    surface: AppColors.background,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainerHighest: AppColors.surfaceVariant,
    outline: AppColors.outline,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: AppColors.background,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.navInactive)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.bold : FontWeight.normal,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.navInactive)),
    ),
  );
}
