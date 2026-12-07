import 'package:flutter/foundation.dart' hide Category;

import '../models/models.dart';
import 'backend.dart';

/// The cities the app serves: Hasilpur, Bahawalpur and Lahore. Cities an administrator added in
/// Firestore stay there and in the admin screens, but are not shown to users.
class CityRepository extends ChangeNotifier {
  CityRepository._() {
    _cities.addAll([
      City('bahawalpur', 'Bahawalpur', _punjab, 29.3956, 71.6836),
      City('hasilpur', 'Hasilpur', _punjab, 29.6890, 72.5525),
      City('lahore', 'Lahore', _punjab, 31.5204, 74.3587),
    ]);
  }

  static final instance = CityRepository._();

  static const _punjab = 'Punjab';

  /// The default city when the user hasn't picked one.
  static const defaultCityId = 'hasilpur';

  /// The cities shown to users, in this order.
  static const supportedIds = ['hasilpur', 'bahawalpur', 'lahore'];

  static bool isSupported(String? cityId) => supportedIds.contains(cityId);

  final List<City> _cities = [];

  /// The built-in cities can be switched off but not deleted.
  static bool isBuiltIn(String? cityId) => isSupported(cityId);

  static int _byName(City a, City b) => a.cityName.toLowerCase().compareTo(b.cityName.toLowerCase());

  /// The supported cities that are switched on, alphabetical.
  List<City> get activeCities =>
      _cities.where((c) => c.isActive && isSupported(c.cityId)).toList()..sort(_byName);

  /// Every city including switched-off ones (administrator screens).
  List<City> get allCitiesIncludingInactive => List.of(_cities)..sort(_byName);

  /// The supported cities that are switched on, in [supportedIds] order.
  List<City> get popularCities => [
        for (final id in supportedIds)
          if (findById(id)?.isActive ?? false) findById(id)!,
      ];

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

  /// Merges the Firestore cities: new ones added, existing updated, isActive=false hides one.
  Future<void> refresh() async {
    if (!Backend.isConfigured) return;
    try {
      final snap = await Backend.db.collection(Backend.cities).get();
      for (final doc in snap.docs) {
        try {
          final fresh = City.fromMap(doc.id, doc.data());
          final existing = findById(doc.id);
          if (existing == null) {
            _cities.add(fresh);
          } else {
            existing
              ..cityName = fresh.cityName
              ..province = fresh.province
              ..isActive = fresh.isActive;
            if (fresh.latitude != 0 || fresh.longitude != 0) {
              existing
                ..latitude = fresh.latitude
                ..longitude = fresh.longitude;
            }
          }
        } catch (_) {
          // skip malformed documents
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Cities not refreshed: $e');
    }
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
