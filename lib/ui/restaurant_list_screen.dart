import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import 'map_screen.dart';
import 'menu_screen.dart';
import 'restaurant_details_screen.dart';
import 'skeleton.dart';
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
  late final filter = RestaurantFilter(
      cityId: widget.cityId ?? SelectedCity.instance.city?.cityId, category: widget.category, area: widget.area);

  /// Only restaurants open right now (unknown timings count as not open).
  bool _openNowOnly = false;

  /// Category, area, delivery or open-now filters are set (the city comes from the phone's location).
  bool get _hasExtraFilters =>
      filter.category != null || filter.area != null || filter.deliveryOnly || _openNowOnly;

  /// Clears every filter except the user's city.
  void _clearFilters() => setState(() {
        final city = filter.cityId;
        filter.clear();
        filter.cityId = city;
        _openNowOnly = false;
      });

  List<Restaurant> _apply(List<Restaurant> restaurants) {
    final shown = filter.apply(restaurants);
    if (!_openNowOnly) return shown;
    final now = DateTime.now();
    return shown.where((r) => OpeningHours.isOpenAt(r.openingTime, r.closingTime, now) == true).toList();
  }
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


  Future<void> _pickCategory() async {
    final names = [for (final c in CategoryRepository.instance.activeCategories) c.categoryName];
    final i = await pickOne(context, tr('Select category'), [tr('All categories'), ...names],
        names.indexWhere((n) => n.toLowerCase() == filter.category?.toLowerCase()) + 1);
    if (i != null) setState(() => filter.category = i == 0 ? null : names[i - 1]);
  }

  Future<void> _pickArea() async {
    final areas = RestaurantFilter.distinctAreas(data.restaurants, filter.cityId);
    if (areas.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Select area')),
          content: Text(tr('No areas listed yet for this selection.')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
        ),
      );
      return;
    }
    final i = await pickOne(context, tr('Select area'), [tr('All areas'), ...areas],
        areas.indexWhere((a) => a.toLowerCase() == filter.area?.toLowerCase()) + 1);
    if (i != null) setState(() => filter.area = i == 0 ? null : areas[i - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final city = CityRepository.instance.findById(filter.cityId);
    final cityName = city?.cityName ?? tr('All Cities');
    final shown = _apply(data.restaurants);
    final count = restaurantCount(shown.length);
    return Scaffold(
      appBar: GradientAppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(filter.category ?? trf('Restaurants in {city}', {'city': cityName})),
          if (data.loaded)
            Text(filter.category != null ? '$cityName · $count' : count,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
        ]),
        actions: [
          IconButton(
            tooltip: tr('Map'),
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
            _chip(filter.category == null ? tr('Category') : trf('Category: {category}', {'category': filter.category}), filter.category != null,
                _pickCategory),
            _chip(filter.area == null ? tr('Area') : trf('Area: {area}', {'area': filter.area}), filter.area != null, _pickArea),
            _chip(tr('Delivery available'), filter.deliveryOnly,
                () => setState(() => filter.deliveryOnly = !filter.deliveryOnly)),
            _chip(tr('Open now'), _openNowOnly, () => setState(() => _openNowOnly = !_openNowOnly)),
            if (_hasExtraFilters)
              ActionChip(
                avatar: const Icon(Icons.close, size: 16),
                label: Text(tr('Clear filters')),
                onPressed: _clearFilters,
              ),
          ]),
        ),
        Expanded(child: _body(shown)),
      ]),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: AppColors.primaryContainer,
          onSelected: (_) => onTap(),
        ),
      );

  /// A message that can still be pulled down to reload.
  Widget _pullable(Widget message) => RefreshIndicator(
        onRefresh: data.reload,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: message),
          ),
        ),
      );

  Widget _body(List<Restaurant> shown) {
    if (!data.loaded && data.error != null) return _pullable(StateMessage.error(data.error!, data.reload));
    if (!data.loaded) return const Skeleton(SkeletonKind.restaurants);
    if (shown.isEmpty) {
      return _pullable(StateMessage(
        icon: Icons.restaurant,
        title: tr('No restaurants found'),
        body: tr('No approved restaurants match these filters yet. Try clearing the filters.'),
        action: _hasExtraFilters ? tr('Clear filters') : null,
        onAction: _hasExtraFilters ? _clearFilters : null,
      ));
    }
    return RefreshIndicator(
      onRefresh: data.reload,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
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
