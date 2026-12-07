import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';

/// The five main tabs. Phase 1: placeholders; Home shows what data loaded.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  static const _titles = ['Home', 'Cities', 'Search', 'Riders', 'More'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tab == 0 ? 'FoodConnect Pakistan' : _titles[_tab])),
      body: IndexedStack(
        index: _tab,
        children: [
          const _DataStatusTab(),
          for (final t in _titles.skip(1)) _ComingSoon(t),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.location_city_outlined), selectedIcon: Icon(Icons.location_city), label: 'Cities'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
              icon: Icon(Icons.delivery_dining_outlined), selectedIcon: Icon(Icons.delivery_dining), label: 'Riders'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon(this.name);
  final String name;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text('$name screen arrives in Phase 2', style: Theme.of(context).textTheme.bodyLarge));
}

/// How many restaurants each city has, so the data layer can be checked on a device.
class _DataStatusTab extends StatefulWidget {
  const _DataStatusTab();

  @override
  State<_DataStatusTab> createState() => _DataStatusTabState();
}

class _DataStatusTabState extends State<_DataStatusTab> {
  late Future<List<Restaurant>> _future;
  final _changes = Listenable.merge([MapPlacesCache.instance, CityRepository.instance, SelectedCity.instance]);

  @override
  void initState() {
    super.initState();
    _future = RestaurantRepository.instance.approvedRestaurants();
    _changes.addListener(_reload);
  }

  @override
  void dispose() {
    _changes.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _future = RestaurantRepository.instance.approvedRestaurants());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Restaurant>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Could not load restaurants: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final all = snap.data!;
        final counts = RestaurantRepository.countByCity(all);
        final selected = SelectedCity.instance.city;
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${all.length} restaurants loaded', style: Theme.of(context).textTheme.titleLarge),
              Text('Selected city: ${selected?.cityName ?? "All Cities"}'),
              const SizedBox(height: 12),
              for (final c in CityRepository.instance.popularCities)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.location_city),
                    title: Text(c.cityName),
                    subtitle: Text('${counts[c.cityId] ?? 0} restaurants, '
                        '${MapPlacesCache.instance.forCity(c.cityId).length} from the map'),
                    selected: selected?.cityId == c.cityId,
                    onTap: () {
                      SelectedCity.instance.select(c);
                      MapPlacesCache.instance.refreshActiveCities(c);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
