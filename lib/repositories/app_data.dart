import 'package:flutter/foundation.dart' hide Category;

import '../models/models.dart';
import 'data_repository.dart';
import 'map_places.dart';
import 'places_repository.dart';

/// The approved restaurants and all menu items, loaded once and shared by every screen.
/// Reloads by itself when the map finds new places or the cities change.
class AppData extends ChangeNotifier {
  AppData._() {
    MapPlacesCache.instance.addListener(reload);
    CityRepository.instance.addListener(reload);
  }

  static final instance = AppData._();

  List<Restaurant> restaurants = const [];
  List<MenuItem> menuItems = const [];

  /// True until the first restaurant load finishes.
  bool loading = true;

  /// True until the first menu load finishes (or fails).
  bool loadingMenus = true;
  bool loaded = false;
  Object? error;

  Future<void>? _running;
  bool _again = false;

  /// Loads restaurants, then menus. Calls made while a load runs are merged into one more load.
  Future<void> reload() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _load().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        reload();
      }
    });
  }

  Future<void> _load() async {
    try {
      // Only the cities the app serves (restaurants in other cities stay in Firestore).
      restaurants = (await RestaurantRepository.instance.approvedRestaurants())
          .where((r) => CityRepository.isSupported(r.cityId))
          .toList();
      error = null;
      loaded = true;
    } catch (e) {
      error = e;
    }
    loading = false;
    notifyListeners();
    try {
      menuItems = await MenuRepository.instance.allMenuItems();
    } catch (e) {
      // Popular dishes and dish search stay empty; everything else still works.
      debugPrint('Menu items not loaded: $e');
    }
    loadingMenus = false;
    notifyListeners();
  }

  Restaurant? findRestaurant(String id) {
    for (final r in restaurants) {
      if (r.restaurantId == id) return r;
    }
    return null;
  }

  List<Restaurant> inCity(String? cityId) =>
      cityId == null ? restaurants : restaurants.where((r) => r.cityId == cityId).toList();
}
