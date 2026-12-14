import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/map_places.dart';
import 'package:foodconnect_pakistan/utils/map_places_parser.dart';

/// Map import: only facts on the map are copied, nothing is invented.
void main() {
  final multan = City('multan', 'Multan', 'Punjab', 30.1575, 71.5249);

  const sample = '{"elements":['
      // Full node: cuisine, phone, simple hours, address
      '{"type":"node","id":101,"lat":30.19,"lon":71.47,"tags":{"amenity":"restaurant",'
      '"name":"Ghanta Ghar Karahi","cuisine":"pakistani;bbq","phone":"+92 61 4512345",'
      '"opening_hours":"Mo-Su 12:00-24:00","addr:street":"Hussain Agahi Road","addr:suburb":"Old City"}},'
      // Way with centre, cafe, no cuisine, complex hours, bad phone
      '{"type":"way","id":202,"center":{"lat":30.2,"lon":71.45},"tags":{"amenity":"cafe",'
      '"name":"Chai Point","phone":"123","opening_hours":"Mo-Fr 09:00-17:00; Sa 10:00-14:00"}},'
      // Same name mapped twice nearby -> dropped
      '{"type":"node","id":103,"lat":30.1901,"lon":71.4701,"tags":{"amenity":"restaurant",'
      '"name":"Ghanta Ghar Karahi"}},'
      // No name -> skipped
      '{"type":"node","id":104,"lat":30.1,"lon":71.4,"tags":{"amenity":"fast_food"}}'
      ']}';

  test('parses only real facts', () {
    final list = MapPlacesParser.parse(sample, multan);
    expect(list, hasLength(2));

    final a = list[0];
    expect(a.restaurantId, 'osm_node_101');
    expect(a.restaurantName, 'Ghanta Ghar Karahi');
    expect(a.cityId, 'multan');
    expect(a.category, 'Pakistani Food/BBQ');
    expect(a.area, 'Old City');
    expect(a.address, 'Hussain Agahi Road, Multan');
    expect(a.phoneNumber, '+92 61 4512345');
    expect(a.openingTime, '12:00');
    expect(a.closingTime, '23:59');
    expect(a.approvalStatus, Restaurant.statusApproved);
    expect(a.source, MapPlacesParser.sourceOsm);
    expect(a.description, contains('OpenStreetMap contributors'));
    // Never assumed:
    expect(a.deliveryAvailable, isNull);
    expect(a.hasWhatsapp, isFalse);
    expect(a.menuIsSample, isFalse);
    expect(a.isFeatured, isFalse);

    final b = list[1];
    expect(b.restaurantId, 'osm_way_202');
    expect(b.latitude, closeTo(30.2, 1e-9));
    expect(b.category, 'Cafes');
    expect(b.phoneNumber, isNull, reason: 'invalid phone is dropped');
    expect(b.openingTime, isNull, reason: 'detailed hours are left unknown');
    expect(b.address, isNull);
  });

  test('daily hours', () {
    expect(MapPlacesParser.dailyHours('11:00-23:00'), ['11:00', '23:00']);
    expect(MapPlacesParser.dailyHours('Mo-Su 12:00-01:00'), ['12:00', '01:00']);
    expect(MapPlacesParser.dailyHours('24/7'), ['00:00', '23:59']);
    expect(MapPlacesParser.dailyHours('Mo-Th 10:00-22:00'), isNull);
    expect(MapPlacesParser.dailyHours(''), isNull);
  });

  test('query asks for named food places around the city', () {
    final q = MapPlacesParser.overpassQuery(30.1575, 71.5249, 10000, 400);
    expect(q, contains('around:10000,30.157500,71.524900'));
    expect(q, contains('fast_food|cafe'));
    expect(q, contains('["name"]'));
    expect(q, endsWith('out center tags 400;'));
    // Bakeries, pastry and sweets shops too.
    expect(q, contains('nwr["shop"~"^(bakery|pastry|confectionery)\$"]["name"](around:10000,30.157500,71.524900);'));
  });

  test('bakery shops are listed as Bakery', () {
    const json = '{"elements":['
        '{"type":"node","id":1,"lat":30.19,"lon":71.47,"tags":{"shop":"bakery","name":"Shaheen Sweets"}},'
        '{"type":"node","id":2,"lat":30.18,"lon":71.46,"tags":{"shop":"confectionery","name":"Lovely Mithai",'
        '"cuisine":"pizza"}},'
        '{"type":"node","id":3,"lat":30.17,"lon":71.45,"tags":{"amenity":"cafe","name":"Ahmad Bakers & Cafe"}}'
        ']}';
    final list = MapPlacesParser.parse(json, multan);
    expect(list.map((r) => r.category), ['Bakery', 'Bakery/Pizza', 'Bakery']);
  });

  test('Chinese restaurants found from the cuisine or the name (whole words)', () {
    expect(MapPlacesParser.category('restaurant', '', 'chinese', 'Golden Dragon'), 'Chinese');
    expect(MapPlacesParser.category('restaurant', '', '', 'Hot Wok'), 'Chinese');
    expect(MapPlacesParser.category('restaurant', '', '', 'China Town Restaurant'), 'Chinese');
    expect(MapPlacesParser.category('fast_food', '', 'burger', 'Velvet Chinese & Burgers'), 'Burgers/Chinese');
    // Not part of another word:
    expect(MapPlacesParser.category('restaurant', '', '', 'Woktail Lounge'), 'Pakistani Food');
    expect(MapPlacesParser.category('cafe', '', '', 'Chinar Cafe'), 'Cafes');
    expect(MapPlacesParser.nameCategory('Pak Bakers'), 'Bakery');
    expect(MapPlacesParser.nameCategory('Cake Corner'), 'Bakery');
    expect(MapPlacesParser.nameCategory('Baker Street Grill'), 'Bakery');
    expect(MapPlacesParser.nameCategory('Karachi Biryani'), isNull);
    expect(MapPlacesParser.nameCategory(null), isNull);
  });

  test('Nominatim fallback becomes listings', () {
    const restaurants = '[{"osm_type":"node","osm_id":4755921467,"lat":"30.2290086","lon":"71.5550864",'
        '"category":"amenity","type":"fast_food","name":"Mehar Food & Families",'
        '"address":{"road":"Khanewal Road","neighbourhood":"Hassanabad"},"extratags":null},'
        '{"osm_type":"way","osm_id":12,"lat":"30.2","lon":"71.5","category":"shop",'
        '"type":"bakery","name":"Shaheen Sweets"},'
        '{"osm_type":"node","osm_id":13,"lat":"30.2","lon":"71.5","category":"shop",'
        '"type":"clothes","name":"Not food"}]';
    const cafes = '[{"osm_type":"node","osm_id":4755921467,"lat":"30.2290086","lon":"71.5550864",'
        '"category":"amenity","type":"fast_food","name":"Mehar Food & Families"},'
        '{"osm_type":"node","osm_id":99,"lat":"30.21","lon":"71.51","category":"amenity",'
        '"type":"cafe","name":"Chai Point","extratags":{"opening_hours":"09:00-23:00"}}]';
    final out = MapPlacesParser.parse(MapPlacesParser.nominatimToOverpass([restaurants, cafes]), multan);
    expect(out, hasLength(3));
    expect(out[0].restaurantId, 'osm_node_4755921467');
    expect(out[0].cityId, 'multan');
    expect(out[0].area, 'Hassanabad');
    expect(out[1].restaurantId, 'osm_way_12');
    expect(out[1].category, 'Bakery');
    expect(out[2].openingTime, '09:00');
    expect(MapPlacesParser.nominatimTerms, containsAll(['bakery', 'chinese restaurant']));
  });

  group('Google Maps places', () {
    const response = '{"places":['
        '{"id":"abc","displayName":{"text":"Hot Wok"},"location":{"latitude":30.19,"longitude":71.47},'
        '"formattedAddress":"Bosan Road, Multan, Pakistan","shortFormattedAddress":"Gulgasht, Multan",'
        '"nationalPhoneNumber":"0300 1234567","types":["restaurant"]},'
        '{"id":"def","displayName":{"text":"Shut Bakery"},"location":{"latitude":30.1,"longitude":71.4},'
        '"businessStatus":"CLOSED_PERMANENTLY"},'
        '{"id":"ghi","displayName":{"text":"Fresh Bites"},"location":{"latitude":30.2,"longitude":71.5},'
        '"shortFormattedAddress":"Multan","types":["bakery","store"]}'
        '],"nextPageToken":"next"}';

    test('only facts from Google, closed places dropped', () {
      final list = GooglePlacesParser.parse(response, multan, 'Chinese');
      expect(list, hasLength(2));
      final a = list[0];
      expect(a.restaurantId, 'gplace_abc');
      expect(a.category, 'Chinese');
      expect(a.area, 'Gulgasht');
      expect(a.address, 'Bosan Road, Multan, Pakistan');
      expect(a.phoneNumber, '0300 1234567');
      expect(a.source, GooglePlacesParser.sourceGoogle);
      expect(a.description, contains('Google Maps'));
      expect(a.deliveryAvailable, isNull);
      expect(list[1].category, 'Bakery');
      expect(list[1].area, isNull, reason: 'just the city name');
      expect(GooglePlacesParser.nextPageToken(response), 'next');
      expect(GooglePlacesParser.nextPageToken('{"places":[]}'), isNull);
    });

    test('request searches inside the city', () {
      final body = GooglePlacesParser.requestBody('bakery', multan, 30.1575, 71.5249);
      expect(body, contains('"textQuery":"bakery in Multan"'));
      expect(body, contains('"regionCode":"PK"'));
      expect(body, isNot(contains('pageToken')));
      expect(GooglePlacesParser.requestBody('bakery', multan, 30, 71, 'tok'), contains('"pageToken":"tok"'));
    });

    test('merged after listed places, skipping the same name', () {
      Restaurant r(String id, String name) => Restaurant(restaurantId: id, restaurantName: name, cityId: 'multan');
      final out = MapPlacesCache.addGooglePlaces([r('osm_node_1', 'Hot Wok')], {
        'multan': [r('gplace_1', 'Hot Wok'), r('gplace_2', 'Fresh Bites')],
        'karachi': [r('gplace_3', 'Elsewhere')],
      }, {'multan'});
      expect(out.map((e) => e.restaurantId), ['osm_node_1', 'gplace_2']);
    });
  });

  group('merge with listed restaurants', () {
    Restaurant r(String id, String name, String city, [String? source]) =>
        Restaurant(restaurantId: id, restaurantName: name, cityId: city, source: source);
    const osm = MapPlacesParser.sourceOsm;
    final active = {'hasilpur', 'multan'};

    test('adds map places for a city with no restaurants', () {
      final out = MapPlacesCache.merge([], {
        'multan': [r('osm_node_1', 'Cafe One', 'multan', osm), r('osm_node_2', 'Grill Two', 'multan', osm)],
      }, active);
      expect(out, hasLength(2));
    });

    test('skips same name and same id in a city', () {
      final listed = [r('hfc', 'HFC Hasilpur', 'hasilpur'), r('osm_node_9', 'Pizza Point', 'hasilpur')];
      final out = MapPlacesCache.merge(listed, {
        'hasilpur': [
          r('osm_node_5', 'HFC', 'hasilpur', osm), // prefix "hfc" too short to match -> kept
          r('osm_node_6', 'H.F.C. Hasilpur', 'hasilpur', osm), // same name -> skipped
          r('osm_node_9', 'Pizza Point', 'hasilpur', osm), // same id -> skipped
          r('osm_node_7', 'Chai Wala', 'hasilpur', osm),
        ],
      }, active);
      expect(out, hasLength(4));
    });

    test('admin-imported city and inactive city are left alone', () {
      final listed = [r('osm_node_1', 'Cafe One', 'multan', osm)];
      final out = MapPlacesCache.merge(listed, {
        'multan': [r('osm_node_3', 'Rejected Place', 'multan', osm)],
        'lahore': [r('osm_node_4', 'Elsewhere', 'lahore', osm)],
      }, active);
      expect(out, hasLength(1));
    });
  });
}
