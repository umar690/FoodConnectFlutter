import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../utils/formatters.dart';
import 'cart_refresh.dart';
import 'admin_restaurants_screen.dart';
import 'admin_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: cities or categories. Add new ones, rename them, and switch them on/off
/// (switched-off entries are hidden from the app but not deleted). Cities the administrator
/// added can be deleted; a new city is filled with the restaurants and cafés on the map.
class AdminPlacesScreen extends StatefulWidget {
  const AdminPlacesScreen({super.key, required this.categories});

  final bool categories;

  @override
  State<AdminPlacesScreen> createState() => _AdminPlacesScreenState();
}

class _AdminPlacesScreenState extends State<AdminPlacesScreen> {
  static const _defaultProvince = 'Punjab';

  final _repo = AdminRepository.instance;
  bool _loading = true;

  bool get _categories => widget.categories;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_categories) {
      await CategoryRepository.instance.refresh();
    } else {
      await CityRepository.instance.refresh();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleCity(City city, bool on) async {
    await runAdminChange(context, () => _repo.saveCity(city.copy()..isActive = on), done: tr('Saved'));
    if (!mounted) return;
    setState(() {});
    // Switching a city on fills it with its restaurants and cafés from the map.
    if (on && CityRepository.instance.findById(city.cityId)?.isActive == true) _fetchFromMap(city);
  }

  Future<void> _toggleCategory(Category c, bool on) async {
    await runAdminChange(context, () => _repo.saveCategory(c.copy()..isActive = on), done: tr('Saved'));
    if (mounted) setState(() {});
  }

  Future<void> _deleteCity(City city) async {
    if (!await confirmDelete(
        context,
        trf('Delete {city}?', {'city': city.cityName}),
        tr('The city will be removed from the app, together with the restaurants and cafés added to it from '
            'the map. This can’t be undone.\n\nTo hide it for now instead, switch it Off.'))) {
      return;
    }
    try {
      await _repo.deleteCity(city.cityId);
      if (!mounted) return;
      toast(context, trf('{city} deleted', {'city': city.cityName}));
      setState(() {});
    } on CityInUseException catch (e) {
      if (!mounted) return;
      final n = e.registeredRestaurants;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(trf('Can’t delete {city} yet', {'city': city.cityName})),
          content: Text(trn(
              n,
              '{n} restaurant registered by its owner is listed in this city. Move or delete it in '
                  'Restaurants & menus first.',
              '{n} restaurants registered by their owners are listed in this city. Move or delete them in '
                  'Restaurants & menus first.')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t do that: {error}', {'error': e}));
    }
  }

  /// Downloads the city's restaurants and cafés from OpenStreetMap, with a progress dialog.
  Future<void> _fetchFromMap(City city) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(trf('Finding restaurants in {city}…', {'city': city.cityName})),
          content: Row(children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(
                child: Text(tr('Looking up restaurants, fast food places and cafés on OpenStreetMap. This can take up '
                    'to a minute.'))),
          ]),
        ),
      ),
    );
    try {
      final r = await MapRestaurantImporter.importCity(city);
      if (!mounted) return;
      Navigator.pop(context); // progress
      CityRepository.instance.put(r.city);
      setState(() {});
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(trf('{city} is ready', {'city': city.cityName})),
          content: Text(trf('Added {added} restaurants from the map. {listed} were already listed and '
              'were left as they are.', {'added': r.added, 'listed': r.alreadyListed})),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AdminRestaurantsScreen(initialTab: 1)));
              },
              child: OneLineText(tr('Restaurants & menus')),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK'))),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // progress
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Couldn’t fetch restaurants')),
          content: Text('$e'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _fetchFromMap(city);
              },
              child: OneLineText(tr('Retry')),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK'))),
          ],
        ),
      );
    }
  }

  /// [existing] is the City/Category to rename, or null to add one.
  Future<void> _edit(Object? existing) async {
    final name = TextEditingController();
    final province = TextEditingController();
    final location = TextEditingController();
    if (existing is Category) name.text = existing.categoryName;
    if (existing is City) {
      name.text = existing.cityName;
      province.text = existing.province;
      if (existing.latitude != 0 || existing.longitude != 0) {
        location.text = LocationParser.format(existing.latitude, existing.longitude);
      }
    } else if (!_categories) {
      province.text = _defaultProvince;
    }
    String? nameError, locationError;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(existing == null
              ? (_categories ? tr('Add category') : tr('Add city'))
              : (_categories ? tr('Edit category') : tr('Edit city'))),
          content: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: name,
                autofocus: existing == null,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: _categories ? tr('Category name') : tr('City name'), errorText: nameError),
              ),
              if (!_categories) ...[
                TextField(
                  controller: province,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: tr('Province')),
                ),
                TextField(
                  controller: location,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: tr('Centre location (optional)'),
                    helperText: tr('Coordinates or a Google Maps link'),
                    errorText: locationError,
                  ),
                ),
              ],
            ]),
          ),
          actions: [
            if (existing is City)
              TextButton(onPressed: () => Navigator.pop(ctx, 'fetch'), child: OneLineText(tr('Fetch from map'))),
            TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
            FilledButton(
              onPressed: () {
                final n = name.text.trim();
                final id = existing != null ? null : AdminFilters.slug(n);
                final loc = location.text.trim();
                setDialog(() {
                  nameError = n.length < 2
                      ? tr('Enter a name (2 characters or more).')
                      : (id != null && (id.isEmpty || _exists(id)))
                          ? tr('That already exists.')
                          : null;
                  locationError = !_categories && loc.isNotEmpty && LocationParser.parse(loc) == null
                      ? tr('Paste a Google Maps link with coordinates, or type the coordinates')
                      : null;
                });
                if (nameError == null && locationError == null) Navigator.pop(ctx, 'save');
              },
              child: OneLineText(tr('Save')),
            ),
          ],
        ),
      ),
    );
    final n = name.text.trim();
    final prov = province.text.trim().isEmpty ? _defaultProvince : province.text.trim();
    final coords = LocationParser.parse(location.text);
    // The controllers aren't disposed here: the dialog may still be animating out with them.
    if (!mounted || result == null) return;
    if (result == 'fetch') {
      _fetchFromMap(existing as City);
      return;
    }

    if (_categories) {
      final c = existing is Category ? (existing.copy()..categoryName = n) : Category(AdminFilters.slug(n), n);
      await runAdminChange(context, () => _repo.saveCategory(c), done: tr('Saved'));
      if (mounted) setState(() {});
      return;
    }
    final c = existing is City ? existing.copy() : City(AdminFilters.slug(n), n, prov, 0, 0);
    c
      ..cityName = n
      ..province = prov;
    if (coords != null) {
      c
        ..latitude = coords[0]
        ..longitude = coords[1];
    }
    var saved = false;
    await runAdminChange(context, () async {
      await _repo.saveCity(c);
      saved = true;
    }, done: tr('Saved'));
    if (!mounted) return;
    setState(() {});
    // New city: fill it with restaurants from the map.
    if (saved && existing == null) _fetchFromMap(c);
  }

  bool _exists(String id) => _categories
      ? CategoryRepository.instance.findById(id) != null
      : CityRepository.instance.findById(id) != null;

  @override
  Widget build(BuildContext context) {
    final title = _categories ? tr('Categories') : tr('Cities');
    return Scaffold(
      appBar: GradientAppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: Text(_categories ? tr('Add category') : tr('Add city')),
      ),
      body: _loading
          ? const Skeleton(SkeletonKind.rows)
          : CartRefresh(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 96), children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
                  child: Text(
                    _categories
                        ? tr('Switch On or Off to show or hide in the app. Tap a row to rename it.')
                        : tr('Switch On or Off to show or hide in the app. Tap a row to rename it, and the bin to '
                            'delete a city you added. A new city is filled automatically with the restaurants and '
                            'cafés found on the map.'),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                if (_categories)
                  for (final c in CategoryRepository.instance.allCategoriesIncludingInactive)
                    AdminRowCard(
                      icon: CategoryIcons.forCategory(c.categoryName),
                      title: c.categoryName,
                      subtitle: c.categoryId,
                      badge: c.isActive ? null : tr('Hidden'),
                      switchOn: c.isActive,
                      onToggle: (on) => _toggleCategory(c, on),
                      onTap: () => _edit(c),
                    )
                else
                  for (final c in CityRepository.instance.allCitiesIncludingInactive)
                    AdminRowCard(
                      icon: c.cityName.isEmpty ? '?' : c.cityName.substring(0, 1),
                      title: c.cityName,
                      subtitle: c.province,
                      detail: c.latitude != 0 || c.longitude != 0 ? LocationParser.format(c.latitude, c.longitude) : null,
                      badge: c.isActive ? null : tr('Hidden'),
                      switchOn: c.isActive,
                      onToggle: (on) => _toggleCity(c, on),
                      onTap: () => _edit(c),
                      onDelete: CityRepository.isBuiltIn(c.cityId) ? null : () => _deleteCity(c),
                    ),
              ]),
            ),
    );
  }
}
