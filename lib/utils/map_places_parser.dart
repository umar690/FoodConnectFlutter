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
  static const nominatimTerms = ['restaurant', 'cafe', 'fast food', 'ice cream', 'bakery', 'chinese restaurant'];
  static const _foodTypes = {'restaurant', 'fast_food', 'cafe', 'ice_cream', 'food_court'};

  /// Map shop types listed as bakeries (bakers, pastry and sweets/mithai shops).
  static const _bakeryShops = 'bakery|pastry|confectionery';
  static final _bakeryTypes = _bakeryShops.split('|').toSet();

  /// Overpass query: named restaurants (including Chinese), fast food, cafés, ice-cream shops
  /// and bakeries around a point.
  static String overpassQuery(double lat, double lon, int radiusMeters, int limit) {
    final around = '(around:$radiusMeters,${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)});';
    return '[out:json][timeout:90];('
        'nwr["amenity"~"^(restaurant|fast_food|cafe|ice_cream|food_court)\$"]["name"]$around'
        'nwr["shop"~"^($_bakeryShops)\$"]["name"]$around'
        ');out center tags $limit;';
  }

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
        final food = p['category'] == 'amenity' && _foodTypes.contains(type);
        final bakery = p['category'] == 'shop' && _bakeryTypes.contains(type);
        if (!food && !bakery) continue;
        final osmType = p['osm_type'] as String? ?? 'node';
        final id = (p['osm_id'] as num?)?.toInt() ?? 0;
        if (id == 0 || !seen.add('$osmType$id')) continue;

        final tags = <String, dynamic>{};
        final extra = p['extratags'];
        if (extra is Map) extra.forEach((k, v) => tags['$k'] = '$v');
        tags[food ? 'amenity' : 'shop'] = type;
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
      category: category(_opt(tags, 'amenity'), _opt(tags, 'shop'), _opt(tags, 'cuisine'), name),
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

  /// App category (up to two, joined with "/") from the map's tags: a bakery/sweets shop is a
  /// Bakery; then the cuisine tag; then words in the place's own name ("Hot Wok Chinese",
  /// "Shaheen Bakers"); otherwise the kind of place.
  static String category(String amenity, String shop, String cuisineTag, String? name) {
    final found = <String>{};
    if (_bakeryTypes.contains(shop)) found.add('Bakery');
    for (final raw in cuisineTag.toLowerCase().split(RegExp(r'[;,]'))) {
      final c = raw.trim();
      if (c.isEmpty) continue;
      final mapped = _cuisineCategory(c);
      if (mapped != null) found.add(mapped);
    }
    final byName = nameCategory(name);
    if (byName != null) found.add(byName);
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

  /// Words in a real place name that say it is a bakery or a Chinese restaurant (whole words).
  static final _bakeryName = RegExp(r'\b(bakery|bakeries|bakers?|bake house|cakes?|patisserie|pastry|pastries)\b');
  static final _chineseName = RegExp(r'\b(chinese|china|chinatown|wok|szechuan|sichuan)\b');

  /// "Chinese" or "Bakery" from the place's own name, or null.
  static String? nameCategory(String? name) {
    if (name == null) return null;
    final n = name.toLowerCase();
    if (_chineseName.hasMatch(n)) return 'Chinese';
    if (_bakeryName.hasMatch(n)) return 'Bakery';
    return null;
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

/// Turns Google Places API (New) Text Search results into restaurant listings for a city.
/// Only what Google returns is copied: name, position, address and phone. Nothing is guessed.
///
/// Google's terms: these listings are kept in memory only (never saved or uploaded), are
/// credited to Google Maps, and are not drawn on the app's OpenStreetMap map.
class GooglePlacesParser {
  GooglePlacesParser._();

  static const sourceGoogle = 'google';
  static const attribution = 'Listed from Google Maps. Details may be out of date — please call or visit to confirm.';

  /// What is searched in every city, with the category used when Google gives none we know.
  static const searches = [('bakery', 'Bakery'), ('chinese restaurant', 'Chinese')];

  /// Fields asked from Google (each one is billed; keep it short).
  static const fieldMask = 'places.id,places.displayName,places.formattedAddress,'
      'places.shortFormattedAddress,places.location,places.nationalPhoneNumber,'
      'places.internationalPhoneNumber,places.types,places.businessStatus,nextPageToken';

  /// About 10 km around the city centre, in degrees.
  static const _boxDegrees = 0.09;

  /// Request body for a Text Search inside the city's box ("bakery in Hasilpur").
  static String requestBody(String term, City city, double lat, double lon, [String? pageToken]) => jsonEncode({
        'textQuery': '$term in ${city.cityName}',
        'languageCode': 'en',
        'regionCode': 'PK',
        'pageSize': 20,
        'locationRestriction': {
          'rectangle': {
            'low': {'latitude': lat - _boxDegrees, 'longitude': lon - _boxDegrees},
            'high': {'latitude': lat + _boxDegrees, 'longitude': lon + _boxDegrees},
          },
        },
        'pageToken': ?pageToken,
      });

  static String documentId(String placeId) => 'gplace_$placeId';

  /// Next page token of a response, or null.
  static String? nextPageToken(String json) {
    final t = (jsonDecode(json) as Map)['nextPageToken'];
    return t is String && t.isNotEmpty ? t : null;
  }

  /// Listings from one Text Search response; places closed for good are dropped.
  static List<Restaurant> parse(String json, City city, String searchCategory) {
    final places = (jsonDecode(json) as Map)['places'];
    if (places is! List) return [];
    return [
      for (final p in places.whereType<Map>())
        ?toRestaurant(Map<String, dynamic>.from(p), city, searchCategory),
    ];
  }

  static Restaurant? toRestaurant(Map<String, dynamic> p, City city, String searchCategory) {
    final id = p['id'] is String ? p['id'] as String : '';
    final display = p['displayName'];
    final name = display is Map && display['text'] is String ? (display['text'] as String).trim() : '';
    final loc = p['location'];
    if (id.isEmpty || name.isEmpty || loc is! Map) return null;
    if (p['businessStatus'] == 'CLOSED_PERMANENTLY') return null;
    final lat = (loc['latitude'] as num?)?.toDouble(), lon = (loc['longitude'] as num?)?.toDouble();
    if (lat == null || lon == null || lat.isNaN || lon.isNaN) return null;

    String str(String key) => p[key] is String ? (p[key] as String).trim() : '';
    final address = str('formattedAddress');
    final phone = [str('internationalPhoneNumber'), str('nationalPhoneNumber')].firstWhere((v) => v.isNotEmpty,
        orElse: () => '');
    return Restaurant(
      restaurantId: documentId(id),
      restaurantName: name,
      cityId: city.cityId,
      cityName: city.cityName,
      latitude: lat,
      longitude: lon,
      category: category(p['types'] is List ? (p['types'] as List).whereType<String>().toList() : const [], name,
          searchCategory),
      address: address.isEmpty ? null : address,
      area: area(str('shortFormattedAddress'), city.cityName),
      phoneNumber: MapPlacesParser.phone(phone.isEmpty ? null : phone),
      description: attribution,
      deliveryAvailable: null,
      menuIsSample: false,
      isFeatured: false,
      approvalStatus: Restaurant.statusApproved,
      source: sourceGoogle,
    );
  }

  /// Category from Google's place types, then the place's name, then what was searched.
  static String category(List<String> types, String name, String searchCategory) {
    const bakeryTypes = {'bakery', 'confectionery', 'dessert_shop', 'cake_shop', 'pastry_shop'};
    var bakery = types.any(bakeryTypes.contains);
    var chinese = types.contains('chinese_restaurant');
    final byName = MapPlacesParser.nameCategory(name);
    if (byName == 'Chinese') chinese = true;
    if (byName == 'Bakery') bakery = true;
    if (chinese && bakery) return 'Chinese/Bakery';
    if (chinese) return 'Chinese';
    if (bakery) return 'Bakery';
    return searchCategory;
  }

  /// First part of Google's short address ("Model Town, Hasilpur" → "Model Town"), unless it's the city.
  static String? area(String? shortAddress, String cityName) {
    if (shortAddress == null) return null;
    final first = shortAddress.split(',')[0].trim();
    if (first.isEmpty || first.toLowerCase() == cityName.toLowerCase()) return null;
    return first;
  }
}
