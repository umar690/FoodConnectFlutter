import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/map_places_parser.dart';
import 'backend.dart';
import 'google_places.dart';
import 'places_repository.dart';

/// Downloads food places from OpenStreetMap (free, no API key).
class MapPlacesDownloader {
  MapPlacesDownloader._();

  static const radiusMeters = 10000;
  /// Enough for every restaurant, café and bakery within 10 km of a city centre.
  static const maxPlaces = 1000;
  static const _userAgent = 'CityFoodCart/1.0 (Flutter app)';

  /// Public Overpass servers, tried in turn: each is sometimes at capacity.
  static const _overpass = [
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  /// About 10 km around the centre, in degrees (Nominatim fallback search box).
  static const _boxDegrees = 0.09;

  static const busyMessage = 'The map service is busy. Please try again in a minute.';

  static Map<String, String> get _headers => {'User-Agent': _userAgent, 'Accept': 'application/json'};

  /// Overpass-style JSON with the named food places within 10 km of a point. Falls back to
  /// OpenStreetMap's place search when every Overpass server is busy.
  static Future<String> download(double lat, double lon) async {
    final query = MapPlacesParser.overpassQuery(lat, lon, radiusMeters, maxPlaces);
    Object? last;
    for (final server in _overpass) {
      try {
        final res = await http
            .post(Uri.parse(server), headers: _headers, body: {'data': query})
            .timeout(const Duration(seconds: 45));
        final body = utf8.decode(res.bodyBytes);
        // A busy server can answer 200 with an HTML/XML error page instead of JSON.
        if (res.statusCode == 200 && body.trimLeft().startsWith('{') && body.contains('"elements"')) return body;
        last = HttpException(res.statusCode >= 400 ? trf('Map service error {code}', {'code': res.statusCode}) : tr(busyMessage));
      } catch (e) {
        last = e;
      }
    }
    try {
      return await _searchNominatim(lat, lon);
    } catch (e) {
      throw last ?? e;
    }
  }

  static Future<String> _searchNominatim(double lat, double lon) async {
    final box = [lon - _boxDegrees, lat + _boxDegrees, lon + _boxDegrees, lat - _boxDegrees]
        .map((v) => v.toStringAsFixed(5))
        .join(',');
    final bodies = <String>[];
    Object? last;
    for (final term in MapPlacesParser.nominatimTerms) {
      // Nominatim's usage policy: at most one request per second.
      if (bodies.isNotEmpty || last != null) await Future<void>.delayed(const Duration(milliseconds: 1100));
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'format': 'jsonv2',
          'limit': '50',
          'extratags': '1',
          'addressdetails': '1',
          'bounded': '1',
          'countrycodes': 'pk',
          'accept-language': 'en',
          'viewbox': box,
          'q': term,
        });
        final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) throw HttpException(tr(busyMessage));
        bodies.add(utf8.decode(res.bodyBytes));
      } catch (e) {
        last = e;
      }
    }
    if (bodies.isEmpty) throw last ?? HttpException(tr('Map service unavailable'));
    return MapPlacesParser.nominatimToOverpass(bodies);
  }

  /// City centre from OpenStreetMap's Nominatim search, or null if not found.
  static Future<List<double>?> geocode(String cityName) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search',
        {'format': 'json', 'limit': '1', 'countrycodes': 'pk', 'q': '$cityName, Pakistan'});
    final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw HttpException(tr(busyMessage));
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    if (list.isEmpty) return null;
    final first = list.first as Map;
    return [double.parse('${first['lat']}'), double.parse('${first['lon']}')];
  }
}

class NothingFoundException implements Exception {
  @override
  String toString() => tr('No restaurants are mapped near this city yet.');
}

class CityNotFoundException implements Exception {
  final String name;
  CityNotFoundException(this.name);
  @override
  String toString() =>
      trf('Couldn\'t find "{name}" on the map. Add its centre location and try again.', {'name': name});
}

class MapImportResult {
  final int found, added, alreadyListed;

  /// The city with its map centre filled in (when it had none).
  final City city;

  MapImportResult(this.found, this.added, this.alreadyListed, this.city);
}

/// Administrator: fills a city in Firestore with the restaurants and cafés on the map, as
/// approved listings marked "from OpenStreetMap". Places already listed (any status) are left
/// untouched, so importing again only adds new ones and never undoes an admin's edit.
class MapRestaurantImporter {
  MapRestaurantImporter._();

  static Future<MapImportResult> importCity(City city) async {
    var located = city;
    if (located.latitude == 0 && located.longitude == 0) {
      final centre = await MapPlacesDownloader.geocode(city.cityName);
      if (centre == null) throw CityNotFoundException(city.cityName);
      located = city.copy()
        ..latitude = centre[0]
        ..longitude = centre[1];
      await Backend.db.collection(Backend.cities).doc(located.cityId).set(located.toMap());
    }
    final json = await MapPlacesDownloader.download(located.latitude, located.longitude);
    final places = MapPlacesParser.parse(json, located);
    if (places.isEmpty) throw NothingFoundException();

    final existing = await Backend.db.collection(Backend.restaurants).where('cityId', isEqualTo: located.cityId).get();
    final ids = {for (final d in existing.docs) d.id};
    final fresh = places.where((r) => !ids.contains(r.restaurantId)).toList();
    final now = DateTime.now();
    for (var start = 0; start < fresh.length; start += 400) {
      final batch = Backend.db.batch();
      for (final r in fresh.sublist(start, (start + 400).clamp(0, fresh.length))) {
        r.createdAt = now;
        batch.set(Backend.db.collection(Backend.restaurants).doc(r.restaurantId), r.toMap());
      }
      await batch.commit();
    }
    return MapImportResult(places.length, fresh.length, places.length - fresh.length, located);
  }
}

/// Restaurants and cafés from the map for every city, fetched on the phone when a city is
/// shown or switched to, so each city lists its eateries even before an administrator imports
/// them. Saved on the phone and refreshed weekly. Once an administrator has imported a city's
/// map places into Firestore, Firestore is used for that city instead.
class MapPlacesCache extends ChangeNotifier {
  MapPlacesCache._();

  static final instance = MapPlacesCache._();

  static const _maxAge = Duration(days: 7);

  /// Don't retry a failed city more often than this (the free map servers limit requests).
  static const _retryAfter = Duration(minutes: 2);
  static const _maxAutoRetries = 5;

  final Map<String, List<Restaurant>> _places = {};
  final Map<String, DateTime> _lastAttempt = {};
  final Map<String, int> _failures = {};
  final Set<String> _queued = {};
  Future<void> _queue = Future.value();

  /// Snapshot of loaded map places by cityId.
  Map<String, List<Restaurant>> get snapshot => Map.of(_places);

  List<Restaurant> forCity(String? cityId) => _places[cityId] ?? const [];

  /// A map place (OpenStreetMap or Google) by restaurantId, or null.
  Restaurant? find(String? restaurantId) {
    if (restaurantId == null) return null;
    final google = GooglePlacesCache.find(restaurantId);
    if (google != null) return google;
    for (final list in _places.values) {
      for (final r in list) {
        if (r.restaurantId == restaurantId) return r;
      }
    }
    return null;
  }

  /// Loads every served city's map places, starting with [first] (the user's city).
  void refreshActiveCities([City? first]) {
    // Only the cities the app serves (built-in and administrator-added).
    final order = <City>[
      ?first,
      for (final c in CityRepository.instance.supportedCities)
        if (c.cityId != first?.cityId) c,
    ];
    refresh(order);
  }

  /// Loads each city's places (saved copy first, then a download if stale), one at a time.
  void refresh(List<City> cities) {
    for (final city in cities) {
      if (!_queued.add(city.cityId)) continue;
      _queue = _queue.then((_) async {
        try {
          var changed = await _load(city);
          if (await _loadGoogle(city)) changed = true;
          if (changed) notifyListeners();
        } finally {
          _queued.remove(city.cityId);
        }
        final failed = _failures[city.cityId];
        if (failed != null && failed <= _maxAutoRetries) {
          Timer(_retryAfter + const Duration(seconds: 1), () => refresh([city]));
        }
      });
    }
  }

  /// Google Maps bakeries and Chinese restaurants for a city, if a Places key is set.
  Future<bool> _loadGoogle(City city) async {
    if (!GooglePlacesCache.isEnabled) return false;
    var lat = city.latitude, lon = city.longitude;
    if (lat == 0 && lon == 0) {
      try {
        final centre = await MapPlacesDownloader.geocode(city.cityName);
        if (centre == null) return false;
        lat = centre[0];
        lon = centre[1];
      } catch (_) {
        return false;
      }
    }
    return GooglePlacesCache.load(city, lat, lon);
  }

  /// Saved downloads. "_v2" adds bakeries, so phones fetch again instead of keeping the old list.
  static const _dir = 'map_places_v2';
  static const _oldDir = 'map_places';
  bool _oldDeleted = false;

  Future<File> _file(String cityId) async {
    final dir = await getApplicationSupportDirectory();
    if (!_oldDeleted) {
      // The downloads saved before bakeries were included (once per app start).
      _oldDeleted = true;
      try {
        final old = Directory('${dir.path}/$_oldDir');
        if (await old.exists()) await old.delete(recursive: true);
      } catch (_) {
        // not important
      }
    }
    return File('${dir.path}/$_dir/${cityId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.json');
  }

  /// Returns true if the city's places changed.
  Future<bool> _load(City city) async {
    final id = city.cityId;
    var changed = false;
    try {
      final file = await _file(id);
      final exists = await file.exists();
      // 1. The saved copy, shown straight away (even offline).
      if (!_places.containsKey(id) && exists) {
        _places[id] = List.unmodifiable(MapPlacesParser.parse(await file.readAsString(), city));
        changed = true;
      }
      final fresh = exists && DateTime.now().difference(await file.lastModified()) < _maxAge;
      final tried = _lastAttempt[id];
      if (fresh || (tried != null && DateTime.now().difference(tried) < _retryAfter)) return changed;

      // 2. Download from the map.
      _lastAttempt[id] = DateTime.now();
      var lat = city.latitude, lon = city.longitude;
      if (lat == 0 && lon == 0) {
        final centre = await MapPlacesDownloader.geocode(city.cityName);
        if (centre == null) return changed;
        lat = centre[0];
        lon = centre[1];
      }
      final json = await MapPlacesDownloader.download(lat, lon);
      final parsed = MapPlacesParser.parse(json, city);
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(json);
      await tmp.rename(file.path);
      _places[id] = List.unmodifiable(parsed);
      _failures.remove(id);
      return true;
    } catch (e) {
      // Offline or the map service is busy: keep what we have and try again later.
      debugPrint('Map places for $id not updated: $e');
      _failures[id] = (_failures[id] ?? 0) + 1;
      return changed;
    }
  }

  /// Adds map places to [listed] for every active city with no administrator-imported map
  /// places yet. Places already listed (same map id, or same name in the same city) are skipped.
  static List<Restaurant> merge(
      List<Restaurant> listed, Map<String, List<Restaurant>> mapPlaces, Set<String> activeCityIds) {
    final ids = <String>{};
    final citiesWithImport = <String?>{};
    final namesByCity = <String?, List<String>>{};
    for (final r in listed) {
      ids.add(r.restaurantId);
      if (r.source == MapPlacesParser.sourceOsm) citiesWithImport.add(r.cityId);
      final key = nameKey(r.restaurantName);
      if (key.isNotEmpty) namesByCity.putIfAbsent(r.cityId, () => []).add(key);
    }
    final out = List.of(listed);
    mapPlaces.forEach((cityId, places) {
      if (!activeCityIds.contains(cityId) || citiesWithImport.contains(cityId)) return;
      final names = namesByCity[cityId];
      for (final r in places) {
        if (ids.contains(r.restaurantId)) continue;
        if (names != null && _sameName(names, nameKey(r.restaurantName))) continue;
        out.add(r);
      }
    });
    return out;
  }

  /// Adds Google Maps places to [listed], skipping any already listed in the same city (same
  /// id, or same name as a listed restaurant or map place).
  static List<Restaurant> addGooglePlaces(
      List<Restaurant> listed, Map<String, List<Restaurant>> google, Set<String> activeCityIds) {
    final ids = <String>{};
    final namesByCity = <String?, List<String>>{};
    for (final r in listed) {
      ids.add(r.restaurantId);
      final key = nameKey(r.restaurantName);
      if (key.isNotEmpty) namesByCity.putIfAbsent(r.cityId, () => []).add(key);
    }
    final out = List.of(listed);
    google.forEach((cityId, places) {
      if (!activeCityIds.contains(cityId)) return;
      final names = namesByCity[cityId];
      for (final r in places) {
        if (ids.contains(r.restaurantId)) continue;
        if (names != null && _sameName(names, nameKey(r.restaurantName))) continue;
        out.add(r);
      }
    });
    return out;
  }

  static bool _sameName(List<String> names, String key) {
    if (key.isEmpty) return false;
    for (final n in names) {
      if (n == key) return true;
      final shorter = n.length < key.length ? n : key;
      final longer = n.length < key.length ? key : n;
      if (shorter.length >= 4 && longer.startsWith(shorter)) return true;
    }
    return false;
  }

  /// Lower-case letters and digits only ("Baba Rasheed Food Club" → "babarasheedfoodclub").
  static String nameKey(String? name) =>
      (name ?? '').toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
}
