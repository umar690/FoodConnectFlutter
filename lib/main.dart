import 'package:material_ui/material_ui.dart';

import 'repositories/backend.dart';
import 'repositories/map_places.dart';
import 'repositories/places_repository.dart';
import 'repositories/registration_repository.dart';
import 'repositories/selected_city.dart';
import 'ui/shell.dart';
import 'ui/splash.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FoodConnectApp());
}

class FoodConnectApp extends StatelessWidget {
  const FoodConnectApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FoodConnect',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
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
