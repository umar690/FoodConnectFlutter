import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_language.dart';

import 'notifications/app_notifications.dart';
import 'notifications/owner_push.dart';
import 'repositories/app_errors.dart';
import 'repositories/backend.dart';
import 'repositories/map_places.dart';
import 'repositories/order_requests.dart';
import 'repositories/owner_mode.dart';
import 'repositories/owner_repository.dart';
import 'repositories/places_repository.dart';
import 'repositories/registration_repository.dart';
import 'repositories/selected_city.dart';
import 'ui/admin_dashboard_screen.dart';
import 'ui/owner_home.dart';
import 'ui/shell.dart';
import 'ui/splash.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrors.listen();
  await ThemeSettings.instance.load();
  await AppLanguage.instance.load();
  // Phone notifications (news, rider approval, order reminder); doesn't hold up the splash.
  AppNotifications.instance.init();
  // An order that couldn't reach the restaurant's app (it still went out on WhatsApp): say so.
  OrderRequests.onNotDelivered = (name) => AppNotifications.instance.ping(
    trf('⚠️ {restaurant} didn’t get your order in the app', {'restaurant': name}),
    tr('Check your internet, then call or WhatsApp them to confirm.'),
    clearAfter: const Duration(minutes: 10),
  );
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
    AppLanguage.instance.addListener(_languageChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _settings.removeListener(_changed);
    AppLanguage.instance.removeListener(_languageChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _changed();

  /// The phone's language changed (matters when "Phone's language" is chosen).
  @override
  void didChangeLocales(List<Locale>? locales) => _languageChanged();

  /// Texts come from tr() while building, so rebuild every screen in the new language.
  void _languageChanged() {
    if (!mounted) return;
    setState(() {});
    _rebuildAll();
  }

  void _rebuildAll() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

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
    // Lets a tapped phone notification open its screen.
    navigatorKey: AppNotifications.navigatorKey,
    theme: buildTheme(),
    themeAnimationDuration: Duration.zero,
    // English or Urdu (right to left), chosen in Settings → Language.
    locale: AppLanguage.instance.locale,
    supportedLocales: AppLanguage.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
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

  /// A restaurant owner is signed in: the app is their restaurant's app (orders, riders, menu).
  bool _owner = false;

  /// An administrator is signed in: the app is the administrator's dashboard.
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final minimum = Future<void>.delayed(const Duration(seconds: 2));
    try {
      await Backend.init();
      unawaited(OwnerPush.start());
      unawaited(AppErrors.flush());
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
    // Owner mode, while the owner's login is still there.
    if (await OwnerMode.isOn()) {
      _owner = await OwnerRepository.instance.restoredEmailUser() != null;
      if (!_owner) await OwnerMode.set(false);
    }
    // Administrator mode, while the administrator's login is still there.
    if (!_owner && await AdminMode.isOn()) {
      _admin = await OwnerRepository.instance.restoredEmailUser() != null;
      if (!_admin) await AdminMode.set(false);
    }
    await minimum;
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 400),
    child: !_ready
        ? const SplashView()
        : _owner
        ? const OwnerHome()
        : _admin
        ? const AdminDashboardScreen()
        : const MainShell(),
  );
}
