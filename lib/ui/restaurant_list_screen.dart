import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/home_news.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/restaurant_ratings_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import '../utils/restaurant_search.dart';
import '../utils/rider_ratings.dart';
import 'cart_refresh.dart';
import 'map_screen.dart';
import 'menu_screen.dart';
import 'restaurant_card.dart';
import 'skeleton.dart';
import 'stretch_search_bar.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurants with a search bar and Category / Area / Delivery / Open now filters.
class RestaurantListScreen extends StatefulWidget {
  const RestaurantListScreen({super.key, this.cityId, this.category, this.area, this.asTab = false});

  final String? cityId;
  final String? category;
  final String? area;

  /// One of the bottom tabs: follows the city the user is in.
  final bool asTab;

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
    final shown = RestaurantSearch.find(filter.apply(restaurants), data.menuItems, _query.text);
    if (!_openNowOnly) return shown;
    final now = DateTime.now();
    return shown.where((r) => OpeningHours.isOpenAt(r.openingTime, r.closingTime, now) == true).toList();
  }
  final data = AppData.instance;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    data.addListener(_changed);
    HomeNews.instance.addListener(_changed);
    if (widget.asTab) SelectedCity.instance.addListener(_cityChanged);
    HomeNews.instance.want(filter.cityId);
    _loadRatings();
    MapPlacesCache.instance.refreshActiveCities(CityRepository.instance.findById(filter.cityId));
    if (!data.loaded) data.reload();
  }

  @override
  void dispose() {
    data.removeListener(_changed);
    SelectedCity.instance.removeListener(_cityChanged);
    HomeNews.instance.removeListener(_changed);
    _query.dispose();
    super.dispose();
  }

  void _cityChanged() {
    final city = SelectedCity.instance.city?.cityId;
    if (city == filter.cityId) return;
    filter
      ..cityId = city
      ..area = null; // areas belong to a city
    HomeNews.instance.want(city);
    _changed();
  }

  void _changed() {
    setState(() {});
    _loadRatings();
  }

  Map<String, RatingSummary> _ratings = const {};

  /// The restaurants whose ratings were asked for, so each is asked for once.
  Set<String> _rated = const {};

  /// Stars for this city's restaurants. Ratings are extra: without them the list still shows.
  Future<void> _loadRatings({bool again = false}) async {
    final ids = {
      for (final r in data.restaurants)
        if (filter.cityId == null || r.cityId == filter.cityId) r.restaurantId,
    };
    if (ids.isEmpty || (!again && _rated.containsAll(ids))) return;
    _rated = ids;
    try {
      final found = await RestaurantRatingsRepository.instance.summaries(ids.toList());
      if (mounted) setState(() => _ratings = found);
    } catch (e) {
      debugPrint('List ratings: $e');
    }
  }

  Future<void> _refresh() async {
    await Future.wait([data.reload(), HomeNews.instance.want(filter.cityId, refresh: true)]);
    await _loadRatings(again: true);
  }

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
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        shape: Border(bottom: BorderSide(color: AppColors.outline)),
        titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(filter.category ?? trf('Restaurants in {city}', {'city': cityName})),
          if (data.loaded)
            Text(filter.category != null ? '$cityName · $count' : count,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.normal, color: AppColors.textSecondary)),
        ]),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: StretchSearchBar(query: _query, hint: tr('Search restaurants or food…'), beside: _mapButton()),
        ),
        GuideTarget('list_filters', child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Row(children: [
            _chip(filter.category == null ? tr('Category') : trf('Category: {category}', {'category': filter.category}), filter.category != null,
                _pickCategory),
            _chip(filter.area == null ? tr('Area') : trf('Area: {area}', {'area': filter.area}), filter.area != null, _pickArea),
            _chip(tr('Delivery available'), filter.deliveryOnly,
                () => setState(() => filter.deliveryOnly = !filter.deliveryOnly)),
            _chip(tr('Open now'), _openNowOnly, () => setState(() => _openNowOnly = !_openNowOnly)),
            _stretchy(
              !_hasExtraFilters
                  ? const SizedBox.shrink()
                  : ActionChip(
                      avatar: const Icon(Icons.close, size: 16),
                      label: Text(tr('Clear filters')),
                      onPressed: _clearFilters,
                    ),
            ),
          ]),
        )),
        Expanded(child: _body(shown)),
      ]),
    );
  }

  Widget _mapButton() => OutlinedButton.icon(
        onPressed: () => MapScreen.open(context, filter.cityId),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.outline),
          shape: const StadiumBorder(),
        ),
        icon: Icon(Icons.map_outlined, size: 20, color: AppColors.primary),
        label: OneLineText(tr('Map')),
      );

  /// Grows and shrinks smoothly when what is inside changes width.
  Widget _stretchy(Widget child) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: AlignmentDirectional.centerStart,
        child: child,
      );

  /// Stretches for its tick and bounces when it is switched on or off.
  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: PopOnChange(
          value: (label, selected),
          child: _stretchy(
            FilterChip(
              label: Text(label),
              selected: selected,
              selectedColor: AppColors.primaryContainer,
              checkmarkColor: AppColors.primaryDark,
              onSelected: (_) => onTap(),
            ),
          ),
        ),
      );

  /// A message that can still be pulled down to reload.
  Widget _pullable(Widget message) => CartRefresh(
        onRefresh: _refresh,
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
    final query = _query.text.trim();
    if (shown.isEmpty && query.isNotEmpty) {
      return _pullable(StateMessage(
        icon: Icons.search_off,
        title: trf('No results for “{query}”.', {'query': query}),
        body: _hasExtraFilters
            ? tr('Try another word, or clear the filters.')
            : tr('Try another word: a restaurant, dish, area or category.'),
        action: _hasExtraFilters ? tr('Clear filters') : tr('Clear search'),
        onAction: _hasExtraFilters ? _clearFilters : _query.clear,
      ));
    }
    if (shown.isEmpty) {
      return _pullable(StateMessage(
        icon: Icons.restaurant,
        title: tr('No restaurants found'),
        body: tr('No approved restaurants match these filters yet. Try clearing the filters.'),
        action: _hasExtraFilters ? tr('Clear filters') : null,
        onAction: _hasExtraFilters ? _clearFilters : null,
      ));
    }
    return CartRefresh(
      onRefresh: _refresh,
      child: ListView.builder(
        key: ValueKey(query), // a new search starts at the top
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: widget.asTab ? 88 : 16), // clear of the robot
        itemCount: shown.length,
        itemBuilder: (context, i) => RestaurantCard(
          shown[i],
          rating: _ratings[shown[i].restaurantId],
          deals: [
            for (final d in HomeNews.instance.deals)
              if (d.restaurantId == shown[i].restaurantId) d,
          ],
          onTap: () => MenuScreen.open(context, shown[i].restaurantId),
        ),
      ),
    );
  }
}
