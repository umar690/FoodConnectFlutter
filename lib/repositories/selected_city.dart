import 'package:flutter/foundation.dart' hide Category;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'places_repository.dart';

/// The city the user picked, remembered across restarts. Until they choose, the default city
/// (Hasilpur) is used. A null city means "All Cities".
class SelectedCity extends ChangeNotifier {
  SelectedCity._();

  static final instance = SelectedCity._();

  static const _key = 'selected_city_id';

  /// Stored when the user explicitly picks "All Cities".
  static const _all = '__all__';

  String _id = CityRepository.defaultCityId;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _id = prefs.getString(_key) ?? CityRepository.defaultCityId;
  }

  /// The selected city (built-in or administrator-added); a city that no longer exists or was
  /// switched off falls back to the default.
  City? get city {
    if (_id == _all) return null;
    final repo = CityRepository.instance;
    return (repo.serves(_id) ? repo.findById(_id) : null) ?? repo.findById(CityRepository.defaultCityId);
  }

  Future<void> select(City? city) async {
    _id = city == null ? _all : city.cityId;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, _id);
  }
}
