import 'package:flutter/foundation.dart' hide Category;

import '../models/models.dart';
import 'backend.dart';

/// The cities the app serves: the built-in Hasilpur, Bahawalpur and Lahore, plus every city an
/// administrator adds (and keeps switched on) in Admin → Cities. The user's city comes from the
/// phone's location (see `UserLocation`).
class CityRepository extends ChangeNotifier {
  CityRepository._() {
    _addBuiltIn();
  }

  /// A fresh repository with only the built-in cities, for tests.
  @visibleForTesting
  CityRepository.forTest() {
    _addBuiltIn();
  }

  static final instance = CityRepository._();

  static const _punjab = 'Punjab';

  /// The default city when the user hasn't picked one.
  static const defaultCityId = 'hasilpur';

  /// The cities built into the app, in display order (always first in lists).
  static const builtInIds = ['hasilpur', 'bahawalpur', 'lahore'];

  /// Whether the app serves this city: a known city (built-in or added by the administrator)
  /// that is switched on.
  static bool isSupported(String? cityId) => instance.serves(cityId);

  final List<City> _cities = [];

  /// True once the administrator's cities were read from Firestore in this app run.
  bool loaded = false;

  void _addBuiltIn() => _cities.addAll([
        City('bahawalpur', 'Bahawalpur', _punjab, 29.3956, 71.6836),
        City('hasilpur', 'Hasilpur', _punjab, 29.6890, 72.5525),
        City('lahore', 'Lahore', _punjab, 31.5204, 74.3587),
      ]);

  /// The built-in cities can be switched off but not deleted.
  static bool isBuiltIn(String? cityId) => builtInIds.contains(cityId);

  static int _byName(City a, City b) => a.cityName.toLowerCase().compareTo(b.cityName.toLowerCase());

  /// Whether this repository serves [cityId] (see [isSupported]).
  bool serves(String? cityId) => findById(cityId)?.isActive ?? false;

  /// The served cities (built-in and administrator-added) that are switched on, alphabetical.
  List<City> get activeCities => _cities.where((c) => c.isActive).toList()..sort(_byName);

  /// Every city including switched-off ones (administrator screens).
  List<City> get allCitiesIncludingInactive => List.of(_cities)..sort(_byName);

  /// The served cities that are switched on: the built-in ones in [builtInIds] order, then the
  /// cities the administrator added, A to Z.
  List<City> get supportedCities => [
        for (final id in builtInIds)
          if (findById(id)?.isActive ?? false) findById(id)!,
        ...(_cities.where((c) => c.isActive && !isBuiltIn(c.cityId)).toList()..sort(_byName)),
      ];

  /// Same as [supportedCities] (the cities offered when the location isn't served).
  List<City> get popularCities => supportedCities;

  List<City> search(String? query) {
    final q = (query ?? '').trim().toLowerCase();
    return activeCities
        .where((c) => q.isEmpty || c.cityName.toLowerCase().contains(q) || c.province.toLowerCase().contains(q))
        .toList();
  }

  City? findById(String? id) {
    if (id == null) return null;
    for (final c in _cities) {
      if (c.cityId == id) return c;
    }
    return null;
  }

  /// Reads the administrator's cities from Firestore unless that already happened in this run.
  Future<void> ensureLoaded() => loaded ? Future.value() : refresh();

  /// Reads the Firestore cities (Firestore answers from its cache when offline) and merges them.
  Future<void> refresh() async {
    if (!Backend.isConfigured) return;
    try {
      final snap = await Backend.db.collection(Backend.cities).get();
      final fresh = <City>[];
      for (final doc in snap.docs) {
        try {
          fresh.add(City.fromMap(doc.id, doc.data()));
        } catch (_) {
          // skip malformed documents
        }
      }
      loaded = true;
      if (merge(fresh)) notifyListeners();
    } catch (e) {
      debugPrint('Cities not refreshed: $e');
    }
  }

  /// Merges cities from Firestore: new ones added, existing ones updated, isActive=false hides
  /// one. Returns true when anything changed (listeners are not notified).
  bool merge(Iterable<City> fresh) {
    var changed = false;
    for (final f in fresh) {
      final existing = findById(f.cityId);
      if (existing == null) {
        _cities.add(f);
        changed = true;
        continue;
      }
      final before = existing.toMap().toString();
      existing
        ..cityName = f.cityName
        ..province = f.province
        ..isActive = f.isActive;
      if (f.latitude != 0 || f.longitude != 0) {
        existing
          ..latitude = f.latitude
          ..longitude = f.longitude;
      }
      if (existing.toMap().toString() != before) changed = true;
    }
    return changed;
  }

  /// Forgets a city deleted from Firestore.
  void remove(String cityId) {
    if (isBuiltIn(cityId)) return;
    _cities.removeWhere((c) => c.cityId == cityId);
    notifyListeners();
  }

  /// Adds or updates a city in memory (after an administrator saved it).
  void put(City city) {
    final existing = findById(city.cityId);
    if (existing != null) _cities.remove(existing);
    _cities.add(city);
    notifyListeners();
  }
}

/// Restaurant categories: the built-in list plus administrator changes in Firestore.
class CategoryRepository extends ChangeNotifier {
  CategoryRepository._() {
    const names = [
      'Pakistani Food', 'Fast Food', 'Chinese', 'BBQ', 'Pizza', 'Burgers', 'Biryani', 'Desi Food',
      'Continental', 'Italian', 'Seafood', 'Bakery', 'Desserts', 'Ice Cream', 'Cafes', 'Breakfast',
      'Traditional Food',
    ];
    for (final n in names) {
      _categories.add(Category(n.toLowerCase().replaceAll(' ', '_'), n));
    }
  }

  static final instance = CategoryRepository._();

  final List<Category> _categories = [];

  /// Active categories, in list order.
  List<Category> get activeCategories => _categories.where((c) => c.isActive).toList();

  List<Category> get allCategoriesIncludingInactive => List.of(_categories);

  Category? findById(String id) {
    for (final c in _categories) {
      if (c.categoryId == id) return c;
    }
    return null;
  }

  Future<void> refresh() async {
    if (!Backend.isConfigured) return;
    try {
      final snap = await Backend.db.collection(Backend.categories).get();
      for (final doc in snap.docs) {
        try {
          final fresh = Category.fromMap(doc.id, doc.data());
          final existing = findById(doc.id);
          if (existing == null) {
            _categories.add(fresh);
          } else {
            existing
              ..categoryName = fresh.categoryName
              ..categoryImage = fresh.categoryImage
              ..isActive = fresh.isActive;
          }
        } catch (_) {
          // skip malformed documents
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Categories not refreshed: $e');
    }
  }

  void put(Category category) {
    final existing = findById(category.categoryId);
    if (existing != null) _categories.remove(existing);
    _categories.add(category);
    notifyListeners();
  }
}
