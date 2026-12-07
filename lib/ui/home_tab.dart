import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/backend.dart';
import '../repositories/data_repository.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import 'map_screen.dart';
import 'restaurant_details_screen.dart';
import 'restaurant_list_screen.dart';
import 'restaurant_registration_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// Home: city, search, cities, categories, featured, popular dishes, riders, newest restaurants.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  static const _newLimit = 10;
  static const _dishLimit = 10;
  static const _dishMinRestaurants = 2;

  @override
  Widget build(BuildContext context) {
    final data = AppData.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([data, SelectedCity.instance, CityRepository.instance, CategoryRepository.instance]),
      builder: (context, _) {
        final city = SelectedCity.instance.city;
        final cityId = city?.cityId;
        final label = city?.cityName ?? 'All Cities';
        final inCity = data.inCity(cityId);
        final featured = RestaurantRepository.featured(data.restaurants, cityId);
        final newest = RestaurantRepository.newest(data.restaurants, cityId, _newLimit);
        final dishes = DishStats.popularDishes(inCity, data.menuItems, _dishMinRestaurants, _dishLimit);
        final counts = RestaurantRepository.countByCity(data.restaurants);
        String? problem;
        if (!data.loaded && data.error != null) {
          problem = data.error is NotConfiguredException
              ? 'Restaurant data isn’t connected yet'
              : 'Couldn’t load restaurants';
        }
        String emptyOr(String message) => data.loading ? 'Loading restaurants…' : problem ?? message;

        return RefreshIndicator(
          onRefresh: data.reload,
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            _header(context, label, cityId),
            SectionHeader('Our Cities', onSeeAll: () => Shell.goTo(context, ShellTab.cities)),
            SizedBox(
              height: 74,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final c in CityRepository.instance.popularCities)
                    _CityChip(
                      city: c,
                      count: counts[c.cityId] ?? 0,
                      selected: c.cityId == cityId,
                      onTap: () => _chooseCity(context, c, cityId),
                    ),
                ],
              ),
            ),
            SectionHeader('Restaurant Categories'),
            SizedBox(
              height: 104,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final c in CategoryRepository.instance.activeCategories)
                    _CategoryBubble(
                      name: c.categoryName,
                      onTap: () => RestaurantListScreen.open(context, cityId: cityId, category: c.categoryName),
                    ),
                ],
              ),
            ),
            SectionHeader('Featured Restaurants',
                onSeeAll: () => RestaurantListScreen.open(context, cityId: cityId)),
            if (featured.isEmpty)
              EmptyCard(emptyOr('No featured restaurants in $label yet.'))
            else
              _restaurantStrip(context, featured),
            const SectionHeader('Popular Food Items'),
            if (dishes.isEmpty)
              EmptyCard(emptyOr('Food menus from restaurants in $label will appear here.'))
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Dishes offered by the most restaurants in $label',
                    style: const TextStyle(color: AppColors.textSecondary)),
              ),
              SizedBox(
                height: 146,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final d in dishes) _DishCard(d, onTap: () => Shell.openSearch(context, d.name)),
                  ],
                ),
              ),
            ],
            _banner(
              icon: Icons.delivery_dining,
              title: 'Find Food Delivery Riders',
              body: 'Contact verified local riders directly and arrange delivery yourself.',
              action: 'Find Riders',
              background: AppColors.secondaryContainer,
              color: AppColors.secondary,
              onTap: () => Shell.goTo(context, ShellTab.riders),
            ),
            SectionHeader('Newly Registered Restaurants',
                onSeeAll: () => RestaurantListScreen.open(context, cityId: cityId)),
            if (newest.isEmpty)
              EmptyCard(emptyOr('No restaurants registered in $label yet.'))
            else
              _restaurantStrip(context, newest),
            _banner(
              icon: Icons.storefront,
              title: 'Own a restaurant?',
              body: 'List your restaurant and menu on FoodConnect Pakistan for free.',
              action: 'Register Restaurant',
              background: AppColors.primaryContainer,
              color: AppColors.primaryDark,
              onTap: () => RestaurantRegistrationScreen.open(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: FilledButton.icon(
                onPressed: () => RestaurantListScreen.open(context, cityId: cityId),
                icon: const Icon(Icons.restaurant),
                label: Text('Browse ${restaurantCount(inCity.length).replaceFirst('No restaurants yet', 'restaurants')}'),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _header(BuildContext context, String label, String? cityId) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Showing restaurants in', style: TextStyle(color: Colors.white70)),
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () => Shell.goTo(context, ShellTab.cities),
                child: Row(children: [
                  const Icon(Icons.place, color: Colors.white),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                ]),
              ),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primaryDark),
              onPressed: () => MapScreen.open(context, cityId),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Map'),
            ),
          ]),
          const SizedBox(height: 12),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Shell.openSearch(context, null),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(children: [
                  Icon(Icons.search, color: AppColors.textSecondary),
                  SizedBox(width: 10),
                  Expanded(
                      child: Text('Search restaurants, food or cities…',
                          style: TextStyle(color: AppColors.textSecondary))),
                ]),
              ),
            ),
          ),
        ]),
      );

  void _chooseCity(BuildContext context, City c, String? currentId) {
    // Tapping the selected city again switches back to all cities.
    final next = c.cityId == currentId ? null : c;
    SelectedCity.instance.select(next);
    MapPlacesCache.instance.refreshActiveCities(next);
    toast(context, 'Showing restaurants in ${next?.cityName ?? 'All Cities'}');
  }

  Widget _restaurantStrip(BuildContext context, List<Restaurant> list) => SizedBox(
        height: 240,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: list.length,
          itemBuilder: (context, i) => RestaurantCompactCard(list[i],
              onTap: () => RestaurantDetailsScreen.open(context, list[i].restaurantId)),
        ),
      );

  Widget _banner({
    required IconData icon,
    required String title,
    required String body,
    required String action,
    required Color background,
    required Color color,
    required VoidCallback onTap,
  }) =>
      Container(
        margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Icon(icon, size: 44, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 4),
              Text(body),
              const SizedBox(height: 8),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: color), onPressed: onTap, child: Text(action)),
            ]),
          ),
        ]),
      );
}

class _CityChip extends StatelessWidget {
  const _CityChip({required this.city, required this.count, required this.selected, required this.onTap});

  final City city;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: selected ? AppColors.primary : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(city.cityName,
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: selected ? Colors.white : AppColors.textPrimary)),
                Text(restaurantCount(count),
                    style: TextStyle(fontSize: 12, color: selected ? Colors.white70 : AppColors.textSecondary)),
              ]),
            ),
          ),
        ),
      );
}

class _CategoryBubble extends StatelessWidget {
  const _CategoryBubble({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 82,
          child: Column(children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
              child: Text(CategoryIcons.forCategory(name), style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(height: 6),
            Text(name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );
}

class _DishCard extends StatelessWidget {
  const _DishCard(this.dish, {required this.onTap});

  final DishSummary dish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 170,
        child: Card(
          margin: const EdgeInsets.fromLTRB(4, 4, 8, 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(CategoryIcons.forMenuItem(dish.name, dish.section), style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 4),
                Text(dish.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(restaurantCount(dish.restaurantCount),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text('${DishStats.priceRange(dish)}${dish.estimated ? ' (est.)' : ''}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
}
