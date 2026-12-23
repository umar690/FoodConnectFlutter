import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One color theme the user can pick in Settings. Each works in light and dark mode.
class AppPalette {
  const AppPalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.deep,
    required this.accent,
    required this.header,
    required this.splash,
    required this.button,
    required this.secondary,
    required this.rider,
    required this.soft,
    required this.container,
    required this.background,
    required this.surfaceVariant,
    required this.outline,
  });

  final String id;
  final String name;

  /// Buttons, icons, selected items (readable with white text).
  final Color primary;

  /// Strong accent text (prices, headings on light boxes).
  final Color deep;

  /// Third color, mixed into gradients and soft boxes.
  final Color accent;
  final List<Color> header;
  final List<Color> splash;
  final List<Color> button;

  /// Riders, WhatsApp and "open now".
  final Color secondary;
  final List<Color> rider;

  /// Light-mode tints.
  final List<Color> soft;
  final Color container;
  final Color background;
  final Color surfaceVariant;
  final Color outline;

  static const saffron = AppPalette(
    id: 'saffron',
    name: 'Sunset Saffron',
    primary: Color(0xFFF2541B),
    deep: Color(0xFFC2185B),
    accent: Color(0xFFEE0979),
    header: [Color(0xFFFF6A00), Color(0xFFEE0979)],
    splash: [Color(0xFFFF8C00), Color(0xFFFF4E50), Color(0xFFEE0979)],
    button: [Color(0xFFFF8C00), Color(0xFFFF3D6E)],
    secondary: Color(0xFF0E8C7F),
    rider: [Color(0xFF11998E), Color(0xFF2BC56F)],
    soft: [Color(0xFFFFE3D3), Color(0xFFFFD6E4)],
    container: Color(0xFFFFE6DA),
    background: Color(0xFFFFF8F4),
    surfaceVariant: Color(0xFFFFF0E8),
    outline: Color(0xFFF3DED4),
  );

  static const berry = AppPalette(
    id: 'berry',
    name: 'Berry Pink',
    primary: Color(0xFFE21B70),
    deep: Color(0xFFA0104F),
    accent: Color(0xFFFF4F9A),
    header: [Color(0xFFFF2E8A), Color(0xFFD6105F)],
    splash: [Color(0xFFFF5CA2), Color(0xFFE21B70), Color(0xFFB5105A)],
    button: [Color(0xFFFF3C8E), Color(0xFFE0186C)],
    secondary: Color(0xFF0E8C7F),
    rider: [Color(0xFF11998E), Color(0xFF2BC56F)],
    soft: [Color(0xFFFFE0EC), Color(0xFFFFD3E5)],
    container: Color(0xFFFFE3EF),
    background: Color(0xFFFFF7FA),
    surfaceVariant: Color(0xFFFFEEF4),
    outline: Color(0xFFF5D9E5),
  );

  static const mint = AppPalette(
    id: 'mint',
    name: 'Fresh Mint',
    primary: Color(0xFF00965A),
    deep: Color(0xFF006B40),
    accent: Color(0xFF00A99D),
    header: [Color(0xFF00B16A), Color(0xFF008F7A)],
    splash: [Color(0xFF56CC7A), Color(0xFF00A35C), Color(0xFF00796B)],
    button: [Color(0xFF1DB86A), Color(0xFF00A08A)],
    secondary: Color(0xFFE8730C),
    rider: [Color(0xFFF7971E), Color(0xFFF2541B)],
    soft: [Color(0xFFDDF6E8), Color(0xFFD4F1EE)],
    container: Color(0xFFDCF4E7),
    background: Color(0xFFF5FBF7),
    surfaceVariant: Color(0xFFEAF6EF),
    outline: Color(0xFFD3EADD),
  );

  static const ocean = AppPalette(
    id: 'ocean',
    name: 'Ocean Blue',
    primary: Color(0xFF1766D6),
    deep: Color(0xFF0D47A1),
    accent: Color(0xFF00A3D9),
    header: [Color(0xFF2F80ED), Color(0xFF1C4FC2)],
    splash: [Color(0xFF36D1DC), Color(0xFF2F80ED), Color(0xFF1C4FC2)],
    button: [Color(0xFF2F80ED), Color(0xFF00A3D9)],
    secondary: Color(0xFF0E8C7F),
    rider: [Color(0xFF11998E), Color(0xFF2BC56F)],
    soft: [Color(0xFFDCEBFF), Color(0xFFD6F3FA)],
    container: Color(0xFFDDEAFC),
    background: Color(0xFFF5F9FF),
    surfaceVariant: Color(0xFFEAF1FC),
    outline: Color(0xFFD5E2F3),
  );

  static const all = [saffron, berry, mint, ocean];

  static AppPalette byId(String? id) => all.firstWhere((p) => p.id == id, orElse: () => saffron);
}

/// The colors in use right now: the chosen palette, in light or dark mode.
class _Scheme {
  _Scheme(this.palette, this.dark)
      : primary = dark ? Color.lerp(palette.primary, Colors.white, .12)! : palette.primary,
        primaryDark = dark ? Color.lerp(palette.primary, Colors.white, .45)! : palette.deep,
        primaryContainer =
            dark ? Color.alphaBlend(palette.primary.withAlpha(70), _darkSurface) : palette.container,
        secondary = dark ? Color.lerp(palette.secondary, Colors.white, .3)! : palette.secondary,
        secondaryContainer = dark
            ? Color.alphaBlend(palette.secondary.withAlpha(60), _darkSurface)
            : Color.alphaBlend(palette.secondary.withAlpha(30), Colors.white),
        background =
            dark ? Color.alphaBlend(palette.primary.withAlpha(8), const Color(0xFF121212)) : palette.background,
        surface = dark ? Color.alphaBlend(palette.primary.withAlpha(14), _darkSurface) : Colors.white,
        surfaceVariant =
            dark ? Color.alphaBlend(palette.primary.withAlpha(28), const Color(0xFF272727)) : palette.surfaceVariant,
        outline = dark ? Color.alphaBlend(palette.primary.withAlpha(50), const Color(0xFF3A3A3A)) : palette.outline,
        textPrimary = dark ? const Color(0xFFF2ECEE) : const Color(0xFF2A1A1F),
        textSecondary = dark ? const Color(0xFFB8ADB2) : const Color(0xFF75606A),
        navInactive = dark ? const Color(0xFF8F858A) : const Color(0xFF9A8790),
        header = LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _shade(palette.header, dark)),
        splash = LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: palette.splash),
        button = LinearGradient(colors: palette.button),
        rider = LinearGradient(colors: palette.rider),
        soft = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? [
                    Color.alphaBlend(palette.primary.withAlpha(60), const Color(0xFF2A2A2A)),
                    Color.alphaBlend(palette.accent.withAlpha(60), const Color(0xFF2A2A2A)),
                  ]
                : palette.soft),
        softGreen = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? [
                    Color.alphaBlend(palette.secondary.withAlpha(60), const Color(0xFF2A2A2A)),
                    Color.alphaBlend(palette.secondary.withAlpha(35), const Color(0xFF2A2A2A)),
                  ]
                : [
                    Color.alphaBlend(palette.secondary.withAlpha(34), Colors.white),
                    Color.alphaBlend(palette.secondary.withAlpha(18), const Color(0xFFF4FBEF)),
                  ]);

  static const _darkSurface = Color(0xFF1E1E1E);

  /// Header gradients are a little deeper at night.
  static List<Color> _shade(List<Color> colors, bool dark) =>
      dark ? [for (final c in colors) Color.lerp(c, Colors.black, .18)!] : colors;

  final AppPalette palette;
  final bool dark;
  final Color primary, primaryDark, primaryContainer, secondary, secondaryContainer;
  final Color background, surface, surfaceVariant, outline, textPrimary, textSecondary, navInactive;
  final LinearGradient header, splash, button, rider, soft, softGreen;
}

/// Colors of the current theme. They change when the user picks another theme or dark mode
/// (the whole app is rebuilt then), so they are not constants.
class AppColors {
  AppColors._();

  static _Scheme _s = _Scheme(AppPalette.saffron, false);

  /// Switches every color at once. Used by the app root and tests.
  static void use(AppPalette palette, {bool dark = false}) => _s = _Scheme(palette, dark);

  static AppPalette get palette => _s.palette;
  static bool get isDark => _s.dark;

  static Color get primary => _s.primary;
  static Color get primaryDark => _s.primaryDark;
  static Color get primaryLight => _s.palette.button.first;
  static Color get primaryContainer => _s.primaryContainer;
  static Color get magenta => _s.palette.accent;
  static Color get secondary => _s.secondary;
  static Color get secondaryContainer => _s.secondaryContainer;
  static Color get background => _s.background;
  static Color get surface => _s.surface;
  static Color get surfaceVariant => _s.surfaceVariant;
  static Color get outline => _s.outline;
  static Color get textPrimary => _s.textPrimary;
  static Color get textSecondary => _s.textSecondary;
  static const danger = Color(0xFFD32F2F);
  static Color get navInactive => _s.navInactive;
}

class AppGradients {
  AppGradients._();

  /// Top bars and the home header.
  static LinearGradient get header => AppColors._s.header;

  /// The splash screen.
  static LinearGradient get splash => AppColors._s.splash;

  /// Main buttons.
  static LinearGradient get button => AppColors._s.button;

  /// Rider buttons.
  static LinearGradient get rider => AppColors._s.rider;

  /// Icon circles and highlighted boxes.
  static LinearGradient get soft => AppColors._s.soft;

  /// Rider banners and boxes.
  static LinearGradient get softGreen => AppColors._s.softGreen;
}

/// The user's appearance choices, saved on the phone.
class ThemeSettings extends ChangeNotifier {
  ThemeSettings._();
  static final instance = ThemeSettings._();

  static const _paletteKey = 'theme_palette';
  static const _modeKey = 'theme_mode';

  AppPalette palette = AppPalette.saffron;
  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      palette = AppPalette.byId(prefs.getString(_paletteKey));
      mode = ThemeMode.values.where((m) => m.name == prefs.getString(_modeKey)).firstOrNull ?? ThemeMode.system;
    } catch (e) {
      debugPrint('Theme settings: $e');
    }
  }

  Future<void> setPalette(AppPalette p) async {
    if (p == palette) return;
    palette = p;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(_paletteKey, p.id);
  }

  Future<void> setMode(ThemeMode m) async {
    if (m == mode) return;
    mode = m;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(_modeKey, m.name);
  }

  /// Whether dark colors apply, given the phone's own light/dark setting.
  bool isDark(Brightness platform) =>
      mode == ThemeMode.dark || (mode == ThemeMode.system && platform == Brightness.dark);
}

/// Paints a gradient behind a button's label (grey when the button is disabled).
ButtonLayerBuilder _gradientLayer(Gradient gradient) => (context, states, child) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: states.contains(WidgetState.disabled) ? null : gradient,
        color: states.contains(WidgetState.disabled) ? AppColors.textPrimary.withAlpha(0x1F) : null,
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

/// The app bar with the theme's gradient behind it.
class GradientAppBar extends AppBar {
  GradientAppBar(
      {super.key, super.title, super.actions, super.bottom, super.leading, super.scrolledUnderElevation, super.centerTitle, super.automaticallyImplyLeading, super.titleSpacing})
      : super(
            flexibleSpace:
                SizedBox.expand(child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.header))));
}

/// The Material theme for the current [AppColors].
ThemeData buildTheme() {
  final dark = AppColors.isDark;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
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
    surfaceContainerHigh: AppColors.surfaceVariant,
    surfaceContainer: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    outline: AppColors.outline,
    outlineVariant: AppColors.outline,
  );
  final shadow = dark ? const Color(0x66000000) : AppColors.primary.withAlpha(0x40);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    // The same back arrow at the top left on every screen, on Android and iPhone.
    actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (_) => const Icon(Icons.arrow_back)),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SlideFadePageTransitionsBuilder(),
      },
    ),
    appBarTheme: const AppBarTheme(
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600),
    ).copyWith(backgroundColor: AppColors.primary),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 3,
      shadowColor: shadow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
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
        side: BorderSide(color: AppColors.primary.withAlpha(0x80), width: 1.4),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.primaryContainer : null),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.primaryDark : AppColors.textPrimary),
      ),
    ),
    chipTheme: ChipThemeData(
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
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.outline)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.primary, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: shadow,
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

/// A button label that always stays on one line: when the button is narrow (two buttons side by
/// side, a small phone, Urdu, large text) it shrinks a little instead of breaking onto a second line.
class OneLineText extends StatelessWidget {
  const OneLineText(this.data, {super.key, this.style, this.textAlign});

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(data, style: style, textAlign: textAlign, maxLines: 1, softWrap: false),
  );
}

/// Fades and lifts its child in again whenever [tab] changes (bottom-tab switches), keeping the
/// child's state (the tabs stay alive in their IndexedStack).
class TabFade extends StatefulWidget {
  const TabFade({super.key, required this.tab, required this.child});

  final Object tab;
  final Widget child;

  @override
  State<TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final Animation<double> _v = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(TabFade old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab && !MediaQuery.of(context).disableAnimations) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _v,
        child: widget.child,
        builder: (context, child) => Opacity(
          opacity: 0.2 + 0.8 * _v.value,
          child: Transform.translate(offset: Offset(0, 14 * (1 - _v.value)), child: child),
        ),
      );
}

/// Android screen changes: the new screen slides in a little from the side and fades in; going back
/// slides it out again. (iPhone keeps its own swipe-back slide.)
class SlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final inCurve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final outCurve = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return SlideTransition(
      position: Tween(begin: Offset.zero, end: Offset(rtl ? 0.08 : -0.08, 0)).animate(outCurve),
      child: SlideTransition(
        position: Tween(begin: Offset(rtl ? -0.18 : 0.18, 0), end: Offset.zero).animate(inCurve),
        child: FadeTransition(opacity: inCurve, child: child),
      ),
    );
  }
}
