import 'package:material_ui/material_ui.dart';

import 'repositories/backend.dart';
import 'repositories/map_places.dart';
import 'repositories/places_repository.dart';
import 'repositories/registration_repository.dart';
import 'repositories/selected_city.dart';
import 'ui/shell.dart';
import 'ui/splash.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeSettings.instance.load();
  runApp(const FoodConnectApp());
}

/// The app root. Applies the chosen color theme and light/dark mode, and repaints every screen
/// when either changes (in Settings, or the phone's own dark mode when "System" is chosen).
class FoodConnectApp extends StatefulWidget {
  const FoodConnectApp({super.key});

  @override
  State<FoodConnectApp> createState() => _FoodConnectAppState();
}

class _FoodConnectAppState extends State<FoodConnectApp> with WidgetsBindingObserver {
  final _settings = ThemeSettings.instance;

  @override
  void initState() {
    super.initState();
    _apply();
    _settings.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _settings.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _changed();

  /// Returns true when the colors changed.
  bool _apply() {
    final dark = _settings.isDark(WidgetsBinding.instance.platformDispatcher.platformBrightness);
    if (AppColors.palette == _settings.palette && AppColors.isDark == dark) return false;
    AppColors.use(_settings.palette, dark: dark);
    return true;
  }

  void _changed() {
    if (!_apply() || !mounted) return;
    setState(() {});
    // Screens read AppColors directly, so rebuild all of them, not only those using Theme.of.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'City Food Cart',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        themeAnimationDuration: Duration.zero,
        home: const StartUp(),
      );
}

/// Shows the splash for at least two seconds while Firebase and the cities load, then fades
/// to the tabs.
class StartUp extends StatefulWidget {
  const StartUp({super.key});

  @override
  State<StartUp> createState() => _StartUpState();
}

class _StartUpState extends State<StartUp> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final minimum = Future<void>.delayed(const Duration(seconds: 2));
    try {
      await Backend.init();
      await Future.wait([
        CityRepository.instance.refresh(),
        CategoryRepository.instance.refresh(),
        SelectedCity.instance.load(),
        MyRegistrations.instance.load(),
      ]);
    } catch (e) {
      debugPrint('Start-up: $e');
    }
    // Every active city's restaurants and cafés from the map, the selected city first.
    MapPlacesCache.instance.refreshActiveCities(SelectedCity.instance.city);
    // Fetch again when an administrator adds or switches on a city.
    CityRepository.instance.addListener(() => MapPlacesCache.instance.refreshActiveCities());
    await minimum;
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: _ready ? const MainShell() : const SplashView(),
      );
}
