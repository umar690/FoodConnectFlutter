import 'package:material_ui/material_ui.dart';

/// "Sunset Saffron": warm saffron orange flowing into magenta, on a soft cream background,
/// with a fresh teal-green for delivery riders.
class AppColors {
  AppColors._();

  static const primary = Color(0xFFF2541B); // saffron red-orange (readable on white)
  static const primaryDark = Color(0xFFC2185B); // raspberry
  static const primaryLight = Color(0xFFFF8C00); // mango
  static const primaryContainer = Color(0xFFFFE6DA); // peach
  static const magenta = Color(0xFFEE0979);
  static const secondary = Color(0xFF0E8C7F); // teal green
  static const secondaryContainer = Color(0xFFDDF6EE);
  static const background = Color(0xFFFFF8F4); // warm cream
  static const surface = Colors.white;
  static const surfaceVariant = Color(0xFFFFF0E8);
  static const outline = Color(0xFFF3DED4);
  static const textPrimary = Color(0xFF2A1A1F);
  static const textSecondary = Color(0xFF75606A);
  static const danger = Color(0xFFD32F2F);
  static const navInactive = Color(0xFF9A8790);
}

class AppGradients {
  AppGradients._();

  /// Top bars and the home header.
  static const header = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6A00), Color(0xFFEE0979)],
  );

  /// The splash screen.
  static const splash = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFFFF8C00), Color(0xFFFF4E50), Color(0xFFEE0979)],
  );

  /// Main buttons.
  static const button = LinearGradient(colors: [Color(0xFFFF8C00), Color(0xFFFF3D6E)]);

  /// Rider buttons.
  static const rider = LinearGradient(colors: [Color(0xFF11998E), Color(0xFF2BC56F)]);

  /// Icon circles and highlighted boxes.
  static const soft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE3D3), Color(0xFFFFD6E4)],
  );

  /// Rider banners and boxes.
  static const softGreen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFDDF6EE), Color(0xFFE6F7D9)],
  );
}

/// Paints a gradient behind a button's label (grey when the button is disabled).
ButtonLayerBuilder _gradientLayer(Gradient gradient) => (context, states, child) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: states.contains(WidgetState.disabled) ? null : gradient,
        color: states.contains(WidgetState.disabled) ? const Color(0x1F2A1A1F) : null,
        borderRadius: BorderRadius.circular(999),
      ),
      child: child,
    );

/// A filled button with the given gradient instead of the theme's.
ButtonStyle gradientButtonStyle(Gradient gradient, {Size? minimumSize}) =>
    FilledButton.styleFrom(minimumSize: minimumSize, backgroundBuilder: _gradientLayer(gradient));

/// A filled button with its own plain [color] (no theme gradient), e.g. a red Delete.
ButtonStyle plainButtonStyle(Color color, {Color? foreground}) => FilledButton.styleFrom(
    backgroundColor: color, foregroundColor: foreground, backgroundBuilder: (context, states, child) => child!);

/// A soft gradient circle holding an icon.
class GradientIconCircle extends StatelessWidget {
  const GradientIconCircle(this.icon, {super.key, this.size = 40, this.green = false});

  final IconData icon;
  final double size;
  final bool green;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle, gradient: green ? AppGradients.softGreen : AppGradients.soft),
        child: Icon(icon, size: size * 0.55, color: green ? AppColors.secondary : AppColors.primary),
      );
}

/// The app bar with the sunset gradient behind it.
class GradientAppBar extends AppBar {
  GradientAppBar(
      {super.key, super.title, super.actions, super.bottom, super.leading, super.scrolledUnderElevation, super.centerTitle, super.automaticallyImplyLeading, super.titleSpacing})
      : super(
            flexibleSpace:
                const SizedBox.expand(child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.header))));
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
    tertiary: AppColors.magenta,
    onTertiary: Colors.white,
    error: AppColors.danger,
    onError: Colors.white,
    surface: AppColors.surface,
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
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 3,
      shadowColor: const Color(0x40FF6A3D),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        backgroundBuilder: _gradientLayer(AppGradients.button),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: Color(0xFFFFB59A), width: 1.4),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
    chipTheme: const ChipThemeData(
      selectedColor: AppColors.primaryContainer,
      side: BorderSide(color: AppColors.outline),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.surfaceVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.outline)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x33FF6A3D),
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
