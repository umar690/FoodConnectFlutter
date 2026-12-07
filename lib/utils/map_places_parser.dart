import 'dart:convert';
import 'dart:math' as math;

import '../models/models.dart';
import 'phone_utils.dart';

/// Turns OpenStreetMap places (Overpass API, or Nominatim search as a fallback) into
/// restaurant listings for a city. Only facts on the map are copied: name, position, address,
/// phone and simple daily hours. Nothing is guessed — no menus, ratings, delivery or WhatsApp.
class MapPlacesParser {
  MapPlacesParser._();

  static const sourceOsm = 'openstreetmap';

  /// Shown on every imported listing; OpenStreetMap's licence (ODbL) requires the credit.
  static const attribution = 'Listed from OpenStreetMap map data (© OpenStreetMap contributors). '
      'Details may be out of date — please call or visit to confirm.';

  /// Places closer than this with the same name are the same restaurant mapped twice.
  static const _duplicateMeters = 150.0;
  static final _dailyHours = RegExp(r'^(?:Mo-Su\s+)?(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})$');

  /// Search words for the Nominatim fallback, one request each.
  static const nominatimTerms = ['restaurant', 'cafe', 'fast food', 'ice cream'];
  static const _foodTypes = {'restaurant', 'fast_food', 'cafe', 'ice_cream', 'food_court'};

  /// Overpass query: named restaurants, fast food, cafés and ice-cream shops around a point.
  static String overpassQuery(double lat, double lon, int radiusMeters, int limit) =>
      '[out:json][timeout:60];'
      'nwr["amenity"~"^(restaurant|fast_food|cafe|ice_cream|food_court)\$"]["name"]'
      '(around:$radiusMeters,${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)});'
      'out center tags $limit;';

  /// Stable document id for a map place, so importing again updates instead of duplicating.
  static String documentId(String osmType, int osmId) => 'osm_${osmType}_$osmId';

  /// Nominatim search results (format=jsonv2, extratags=1, addressdetails=1) in Overpass shape,
  /// so [parse] handles both. Non-food results and repeats are dropped.
  static String nominatimToOverpass(List<String> searchResults) {
    final elements = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final body in searchResults) {
      for (final p in (jsonDecode(body) as List).whereType<Map<String, dynamic>>()) {
        final type = p['type'] as String? ?? '';
        if (p['category'] != 'amenity' || !_foodTypes.contains(type)) continue;
        final osmType = p['osm_type'] as String? ?? 'node';
        final id = (p['osm_id'] as num?)?.toInt() ?? 0;
        if (id == 0 || !seen.add('$osmType$id')) continue;

        final tags = <String, dynamic>{};
        final extra = p['extratags'];
        if (extra is Map) extra.forEach((k, v) => tags['$k'] = '$v');
        tags['amenity'] = type;
        tags['name'] = p['name'] ?? '';
        final addr = p['address'];
        if (addr is Map) {
          void copy(String key, String toKey) {
            final v = addr[key];
            if (v is String && v.isNotEmpty && !tags.containsKey(toKey)) tags[toKey] = v;
          }

          copy('road', 'addr:street');
          copy('suburb', 'addr:suburb');
          copy('neighbourhood', 'addr:neighbourhood');
          copy('quarter', 'addr:quarter');
          copy('house_number', 'addr:housenumber');
        }
        elements.add({
          'type': osmType,
          'id': id,
          'lat': double.tryParse('${p['lat']}') ?? double.nan,
          'lon': double.tryParse('${p['lon']}') ?? double.nan,
          'tags': tags,
        });
      }
    }
    return jsonEncode({'elements': elements});
  }

  /// Overpass JSON → restaurants in [city], without near-duplicates.
  static List<Restaurant> parse(String overpassJson, City city) {
    final decoded = jsonDecode(overpassJson);
    final elements = decoded is Map ? decoded['elements'] : null;
    final out = <Restaurant>[];
    if (elements is! List) return out;
    for (final el in elements.whereType<Map>()) {
      final r = toRestaurant(Map<String, dynamic>.from(el), city);
      if (r != null && !_isDuplicate(out, r)) out.add(r);
    }
    return out;
  }

  static String _opt(Map tags, String key) => tags[key] is String ? tags[key] as String : '';

  static Restaurant? toRestaurant(Map<String, dynamic> el, City city) {
    final tags = el['tags'];
    if (tags is! Map) return null;
    final name = _firstNonBlank([_opt(tags, 'name:en'), _opt(tags, 'name')]);
    if (name == null) return null;

    double? lat, lon;
    if (el.containsKey('lat')) {
      lat = (el['lat'] as num?)?.toDouble();
      lon = (el['lon'] as num?)?.toDouble();
    } else if (el['center'] is Map) {
      lat = (el['center']['lat'] as num?)?.toDouble();
      lon = (el['center']['lon'] as num?)?.toDouble();
    }
    if (lat == null || lon == null || lat.isNaN || lon.isNaN) return null;

    final street = _firstNonBlank([_opt(tags, 'addr:street')]);
    final hours = dailyHours(_opt(tags, 'opening_hours'));
    final cuisine = _opt(tags, 'cuisine').replaceAll('_', ' ').replaceAll(';', ', ').trim();
    return Restaurant(
      restaurantId: documentId(el['type'] as String? ?? 'node', (el['id'] as num?)?.toInt() ?? 0),
      restaurantName: name.trim(),
      cityId: city.cityId,
      cityName: city.cityName,
      latitude: lat,
      longitude: lon,
      category: category(_opt(tags, 'amenity'), _opt(tags, 'cuisine')),
      area: _firstNonBlank([
        _opt(tags, 'addr:suburb'),
        _opt(tags, 'addr:neighbourhood'),
        _opt(tags, 'addr:quarter'),
        street ?? '',
      ]),
      address: _address(tags, city.cityName),
      phoneNumber: phone(_firstNonBlank([_opt(tags, 'phone'), _opt(tags, 'contact:phone')])),
      openingTime: hours?[0],
      closingTime: hours?[1],
      description: cuisine.isEmpty ? attribution : 'Cuisine: $cuisine. $attribution',
      deliveryAvailable: null,
      menuIsSample: false,
      isFeatured: false,
      approvalStatus: Restaurant.statusApproved,
      source: sourceOsm,
    );
  }

  /// App category from the map's amenity and cuisine tags (up to two, joined with "/").
  static String category(String amenity, String cuisineTag) {
    final found = <String>{};
    for (final raw in cuisineTag.toLowerCase().split(RegExp(r'[;,]'))) {
      final c = raw.trim();
      if (c.isEmpty) continue;
      final mapped = _cuisineCategory(c);
      if (mapped != null) found.add(mapped);
    }
    if (found.isEmpty) {
      switch (amenity) {
        case 'cafe':
          found.add('Cafes');
        case 'ice_cream':
          found.add('Ice Cream');
        case 'fast_food':
        case 'food_court':
          found.add('Fast Food');
        default:
          found.add('Pakistani Food');
      }
    }
    final list = found.toList();
    return list.length > 2 ? '${list[0]}/${list[1]}' : list.join('/');
  }

  static String? _cuisineCategory(String c) {
    bool has(List<String> words) => words.any(c.contains);
    if (has(['pizza'])) return 'Pizza';
    if (has(['burger'])) return 'Burgers';
    if (has(['chinese', 'asian'])) return 'Chinese';
    if (has(['bbq', 'barbecue', 'grill', 'tikka', 'kebab'])) return 'BBQ';
    if (has(['biryani'])) return 'Biryani';
    if (has(['pakistani', 'regional', 'indian', 'punjabi', 'desi', 'karahi'])) return 'Pakistani Food';
    if (has(['italian', 'pasta'])) return 'Italian';
    if (has(['seafood', 'fish'])) return 'Seafood';
    if (has(['chicken', 'sandwich', 'shawarma'])) return 'Fast Food';
    if (has(['coffee', 'tea'])) return 'Cafes';
    if (has(['ice_cream', 'ice cream'])) return 'Ice Cream';
    if (has(['dessert', 'cake'])) return 'Desserts';
    if (has(['bakery', 'bread'])) return 'Bakery';
    if (has(['breakfast'])) return 'Breakfast';
    if (has(['steak', 'international', 'continental'])) return 'Continental';
    return null;
  }

  static String? _address(Map tags, String cityName) {
    final full = _firstNonBlank([_opt(tags, 'addr:full')]);
    if (full != null) return full;
    final house = _firstNonBlank([_opt(tags, 'addr:housenumber')]);
    final street = _firstNonBlank([_opt(tags, 'addr:street')]);
    if (street == null) return null;
    return '${house == null ? '' : '$house '}$street, $cityName';
  }

  /// The first number of a phone tag, if it's a valid Pakistani number; otherwise null.
  static String? phone(String? tag) {
    if (tag == null) return null;
    final first = tag.split(RegExp(r'[;,/]'))[0].trim();
    return PhoneUtils.toInternationalDigits(first) == null ? null : first;
  }

  /// Simple daily hours ("11:00-23:00", "Mo-Su 12:00-01:00", "24/7") as [open, close] in HH:mm;
  /// null for anything more detailed, which is better left unknown.
  static List<String>? dailyHours(String? tag) {
    if (tag == null) return null;
    final t = tag.trim();
    if (t == '24/7') return ['00:00', '23:59'];
    final m = _dailyHours.firstMatch(t);
    if (m == null) return null;
    final oh = int.parse(m.group(1)!), om = int.parse(m.group(2)!);
    final ch = int.parse(m.group(3)!), cm = int.parse(m.group(4)!);
    if (oh > 23 || om > 59 || ch > 24 || cm > 59) return null;
    String two(int v) => v.toString().padLeft(2, '0');
    return ['${two(oh)}:${two(om)}', ch == 24 ? '23:59' : '${two(ch)}:${two(cm)}'];
  }

  static bool _isDuplicate(List<Restaurant> existing, Restaurant r) => existing.any((e) =>
      (e.restaurantName ?? '').toLowerCase() == (r.restaurantName ?? '').toLowerCase() &&
      meters(e.latitude, e.longitude, r.latitude, r.longitude) < _duplicateMeters);

  static double meters(double lat1, double lon1, double lat2, double lon2) {
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 6371000 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static String? _firstNonBlank(List<String> values) {
    for (final v in values) {
      if (v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}
