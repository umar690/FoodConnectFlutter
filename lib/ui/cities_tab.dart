import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/data_repository.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import 'restaurant_list_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// Pick a city: search, the popular cities, "All Cities", and every city A–Z.
class CitiesTab extends StatefulWidget {
  const CitiesTab({super.key});

  @override
  State<CitiesTab> createState() => _CitiesTabState();
}

class _CitiesTabState extends State<CitiesTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(City? city) {
    SelectedCity.instance.select(city);
    MapPlacesCache.instance.refreshActiveCities(city);
    _search.clear();
    FocusScope.of(context).unfocus();
    toast(context, 'Showing restaurants in ${city?.cityName ?? 'All Cities'}');
    Shell.goTo(context, ShellTab.home);
    // Picking a specific city shows the restaurants listed there.
    if (city != null) RestaurantListScreen.open(context, cityId: city.cityId);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppData.instance, SelectedCity.instance, CityRepository.instance, _search]),
      builder: (context, _) {
        final repo = CityRepository.instance;
        final query = _search.text.trim();
        final matches = repo.search(query);
        final counts = RestaurantRepository.countByCity(AppData.instance.restaurants);
        final selectedId = SelectedCity.instance.city?.cityId;
        final allSelected = SelectedCity.instance.city == null;
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search city…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(icon: const Icon(Icons.clear), onPressed: _search.clear, tooltip: 'Clear'),
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          if (query.isEmpty) ...[
            const SectionHeader('Our Cities'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in repo.popularCities)
                  ChoiceChip(
                    label: Text('${c.cityName} · ${counts[c.cityId] ?? 0}'),
                    selected: c.cityId == selectedId,
                    selectedColor: AppColors.primaryContainer,
                    onSelected: (_) => _select(c),
                  ),
              ]),
            ),
          ],
          const SectionHeader('All Cities (A–Z)'),
          ListTile(
            leading: const Icon(Icons.public, color: AppColors.primary),
            title: const Text('All Cities', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(restaurantCount(AppData.instance.restaurants.length)),
            trailing: allSelected ? const Icon(Icons.check_circle, color: AppColors.primary) : null,
            onTap: () => _select(null),
          ),
          const Divider(height: 1),
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('No city matches “$query”.', style: const TextStyle(color: AppColors.textSecondary)),
            ),
          for (final c in matches)
            ListTile(
              leading: const Icon(Icons.location_city, color: AppColors.primary),
              title: Text(c.cityName, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${c.province} · ${restaurantCount(counts[c.cityId] ?? 0)}'),
              trailing: c.cityId == selectedId
                  ? const Icon(Icons.check_circle, color: AppColors.primary)
                  : const Icon(Icons.chevron_right),
              onTap: () => _select(c),
            ),
        ]);
      },
    );
  }
}
