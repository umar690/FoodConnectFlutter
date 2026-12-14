import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;

import '../models/models.dart';
import '../utils/map_places_parser.dart';

/// Bakeries and Chinese restaurants from Google Maps (Places API), for every city the app
/// serves. Only works when a key is set at build time
/// (`flutter build ... --dart-define=PLACES_API_KEY=...`); otherwise it does nothing and the app
/// uses OpenStreetMap alone. The key is never logged.
///
/// Google's terms don't allow saving their place details, so results are kept in memory only
/// and fetched again on the next app start. Loaded by `MapPlacesCache` after each city's map
/// places.
class GooglePlacesCache {
  GooglePlacesCache._();

  static const _key = String.fromEnvironment('PLACES_API_KEY');
  static const _urlSearch = 'https://places.googleapis.com/v1/places:searchText';

  /// Up to 3 pages of 20 per search (Google's maximum is 60).
  static const _maxPages = 3;
  static const _retryAfter = Duration(minutes: 5);

  static final Map<String, List<Restaurant>> _places = {};
  static final Map<String, DateTime> _lastFailure = {};

  static bool get isEnabled => _key.trim().isNotEmpty;

  /// Snapshot of the loaded Google places by cityId.
  static Map<String, List<Restaurant>> get snapshot => Map.of(_places);

  /// A Google place by restaurantId, or null.
  static Restaurant? find(String? restaurantId) {
    if (restaurantId == null || !restaurantId.startsWith('gplace_')) return null;
    for (final list in _places.values) {
      for (final r in list) {
        if (r.restaurantId == restaurantId) return r;
      }
    }
    return null;
  }

  /// Loads one city once per app run. Returns true if its places arrived. Failures are retried
  /// after a few minutes.
  static Future<bool> load(City city, double lat, double lon) async {
    if (!isEnabled) return false;
    final id = city.cityId;
    if (_places.containsKey(id)) return false;
    final failed = _lastFailure[id];
    if (failed != null && DateTime.now().difference(failed) < _retryAfter) return false;
    try {
      final all = <Restaurant>[];
      final seen = <String>{};
      for (final (term, category) in GooglePlacesParser.searches) {
        String? token;
        for (var page = 0; page < _maxPages; page++) {
          final json = await _post(GooglePlacesParser.requestBody(term, city, lat, lon, token));
          for (final r in GooglePlacesParser.parse(json, city, category)) {
            if (seen.add(r.restaurantId)) all.add(r);
          }
          token = GooglePlacesParser.nextPageToken(json);
          if (token == null) break;
        }
      }
      _places[id] = List.unmodifiable(all);
      _lastFailure.remove(id);
      return true;
    } catch (e) {
      debugPrint('Google places for $id not loaded: $e');
      _lastFailure[id] = DateTime.now();
      return false;
    }
  }

  static Future<String> _post(String body) async {
    final res = await http
        .post(Uri.parse(_urlSearch),
            headers: {
              'Content-Type': 'application/json; charset=UTF-8',
              'X-Goog-Api-Key': _key.trim(),
              'X-Goog-FieldMask': GooglePlacesParser.fieldMask,
            },
            body: body)
        .timeout(const Duration(seconds: 30));
    // Only the status code: the response or request could echo details we don't want in logs.
    if (res.statusCode >= 400) throw HttpException('Places API HTTP ${res.statusCode}');
    return utf8.decode(res.bodyBytes);
  }
}
