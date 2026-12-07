import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../utils/formatters.dart';
import 'map_screen.dart';
import 'menu_screen.dart';
import 'restaurant_details_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurants with City / Category / Area / Delivery filters.
class RestaurantListScreen extends StatefulWidget {
  const RestaurantListScreen({super.key, this.cityId, this.category, this.area});

  final String? cityId;
  final String? category;
  final String? area;

  static Future<void> open(BuildContext context, {String? cityId, String? category, String? area}) =>
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => RestaurantListScreen(cityId: cityId, category: category, area: area)));

  @override
  State<RestaurantListScreen> createState() => _RestaurantListScreenState();
}

class _RestaurantListScreenState extends State<RestaurantListScreen> {
  late final filter = RestaurantFilter(cityId: widget.cityId, category: widget.category, area: widget.area);
  final data = AppData.instance;

  @override
  void initState() {
    super.initState();
    data.addListener(_changed);
    MapPlacesCache.instance.refreshActiveCities(CityRepository.instance.findById(filter.cityId));
    if (!data.loaded) data.reload();
  }

  @override
  void dispose() {
    data.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _pickCity() async {
    final cities = CityRepository.instance.activeCities;
    final i = await pickOne(context, 'Select City', ['All Cities', for (final c in cities) c.cityName],
        cities.indexWhere((c) => c.cityId == filter.cityId) + 1);
    if (i == null) return;
    final id = i == 0 ? null : cities[i - 1].cityId;
    setState(() {
      if (id != filter.cityId) filter.area = null; // areas belong to a city
      filter.cityId = id;
    });
  }

  Future<void> _pickCategory() async {
    final names = [for (final c in CategoryRepository.instance.activeCategories) c.categoryName];
    final i = await pickOne(context, 'Select category', ['All categories', ...names],
        names.indexWhere((n) => n.toLowerCase() == filter.category?.toLowerCase()) + 1);
    if (i != null) setState(() => filter.category = i == 0 ? null : names[i - 1]);
  }

  Future<void> _pickArea() async {
    final areas = RestaurantFilter.distinctAreas(data.restaurants, filter.cityId);
    if (areas.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Select area'),
          content: const Text('No areas listed yet for this selection.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
      return;
    }
    final i = await pickOne(context, 'Select area', ['All areas', ...areas],
        areas.indexWhere((a) => a.toLowerCase() == filter.area?.toLowerCase()) + 1);
    if (i != null) setState(() => filter.area = i == 0 ? null : areas[i - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final city = CityRepository.instance.findById(filter.cityId);
    final cityName = city?.cityName ?? 'All Cities';
    final shown = filter.apply(data.restaurants);
    final count = restaurantCount(shown.length);
    return Scaffold(
      appBar: GradientAppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(filter.category ?? 'Restaurants in $cityName'),
          if (data.loaded)
            Text(filter.category != null ? '$cityName · $count' : count,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Map',
            icon: const Icon(Icons.map_outlined),
            onPressed: () => MapScreen.open(context, filter.cityId),
          ),
        ],
      ),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(children: [
            _chip(city == null ? 'City' : 'City: $cityName', city != null, _pickCity),
            _chip(filter.category == null ? 'Category' : 'Category: ${filter.category}', filter.category != null,
                _pickCategory),
            _chip(filter.area == null ? 'Area' : 'Area: ${filter.area}', filter.area != null, _pickArea),
            _chip('Delivery available', filter.deliveryOnly,
                () => setState(() => filter.deliveryOnly = !filter.deliveryOnly)),
            if (!filter.isEmpty)
              ActionChip(
                avatar: const Icon(Icons.close, size: 16),
                label: const Text('Clear filters'),
                onPressed: () => setState(filter.clear),
              ),
          ]),
        ),
        Expanded(child: _body(shown)),
      ]),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: AppColors.primaryContainer,
          onSelected: (_) => onTap(),
        ),
      );

  Widget _body(List<Restaurant> shown) {
    if (!data.loaded && data.error != null) return StateMessage.error(data.error!, data.reload);
    if (!data.loaded) return const Center(child: CircularProgressIndicator());
    if (shown.isEmpty) {
      return StateMessage(
        icon: Icons.restaurant,
        title: 'No restaurants found',
        body: 'No approved restaurants match these filters yet. Try another city or clear the filters.',
        action: filter.isEmpty ? null : 'Clear filters',
        onAction: filter.isEmpty ? null : () => setState(filter.clear),
      );
    }
    return RefreshIndicator(
      onRefresh: data.reload,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: shown.length,
        itemBuilder: (context, i) => RestaurantCard(
          shown[i],
          onTap: () => RestaurantDetailsScreen.open(context, shown[i].restaurantId),
          onMenu: () => MenuScreen.open(context, shown[i].restaurantId),
        ),
      ),
    );
  }
}
