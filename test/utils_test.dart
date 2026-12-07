import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/data_repository.dart';
import 'package:foodconnect_pakistan/utils/formatters.dart';
import 'package:foodconnect_pakistan/utils/opening_hours.dart';
import 'package:foodconnect_pakistan/utils/phone_utils.dart';

DateTime at(int hour, int minute) => DateTime(2026, 1, 1, hour, minute);

Restaurant restaurant(String name, String cityId, String category, String? area, bool? delivery, bool featured,
        int created) =>
    Restaurant(
      restaurantId: name,
      restaurantName: name,
      cityId: cityId,
      category: category,
      area: area,
      deliveryAvailable: delivery,
      isFeatured: featured,
      createdAt: DateTime.fromMillisecondsSinceEpoch(created),
    );

void main() {
  group('opening hours', () {
    test('same day', () {
      expect(OpeningHours.isOpenAt('11:00', '23:00', at(12, 0)), isTrue);
      expect(OpeningHours.isOpenAt('11:00', '23:00', at(23, 0)), isFalse);
      expect(OpeningHours.isOpenAt('11:00', '23:00', at(10, 59)), isFalse);
    });

    test('past midnight', () {
      expect(OpeningHours.isOpenAt('18:00', '02:00', at(1, 30)), isTrue);
      expect(OpeningHours.isOpenAt('18:00', '02:00', at(20, 0)), isTrue);
      expect(OpeningHours.isOpenAt('18:00', '02:00', at(12, 0)), isFalse);
    });

    test('invalid is unknown, and formatting', () {
      expect(OpeningHours.isOpenAt(null, '23:00', at(12, 0)), isNull);
      expect(OpeningHours.isOpenAt('25:00', '23:00', at(12, 0)), isNull);
      expect(OpeningHours.to12Hour('23:30'), '11:30 PM');
      expect(OpeningHours.to12Hour('00:05'), '12:05 AM');
      expect(OpeningHours.formatRange('00:00', '00:00'), 'Open 24 hours');
    });
  });

  test('phone numbers: Pakistani formats', () {
    expect(PhoneUtils.toInternationalDigits('0300-1234567'), '923001234567');
    expect(PhoneUtils.toInternationalDigits('+92 300 1234567'), '923001234567');
    expect(PhoneUtils.toInternationalDigits('0092 300 1234567'), '923001234567');
    expect(PhoneUtils.toInternationalDigits('3001234567'), '923001234567');
    expect(PhoneUtils.toInternationalDigits('062-2888888'), '92622888888'); // Bahawalpur landline
    expect(PhoneUtils.toE164('0300 1234567'), '+923001234567');
    expect(PhoneUtils.toInternationalDigits('12345'), isNull);
    expect(PhoneUtils.toInternationalDigits(''), isNull);
    expect(PhoneUtils.toInternationalDigits(null), isNull);
  });

  test('PKR format', () {
    expect(Formatters.pkr(1250), 'Rs. 1,250');
    expect(Formatters.pkr(99.5), 'Rs. 99.50');
    expect(Formatters.pkr(0), 'Rs. 0');
  });

  group('filters and home sections', () {
    final sample = [
      restaurant('A', 'bahawalpur', 'BBQ', 'Model Town A', true, true, 3),
      restaurant('B', 'bahawalpur', 'Pizza', 'Satellite Town', false, false, 5),
      restaurant('C', 'hasilpur', 'BBQ', 'Main Bazaar', true, false, 1),
      restaurant('D', 'bahawalpur', 'bbq', 'model town a', false, true, 4),
    ];

    test('by city, category, area and delivery', () {
      final f = RestaurantFilter();
      expect(f.apply(sample), hasLength(4));
      f.cityId = 'bahawalpur';
      expect(f.apply(sample), hasLength(3));
      f.category = 'BBQ'; // case-insensitive
      expect(f.apply(sample), hasLength(2));
      f.area = 'Model Town A';
      expect(f.apply(sample), hasLength(2));
      f.deliveryOnly = true;
      expect(f.apply(sample).map((r) => r.restaurantName), ['A']);
      f.clear();
      expect(f.isEmpty, isTrue);
    });

    test('multi-category and unknown delivery', () {
      final r = restaurant('Yadgar', 'hasilpur', 'Pakistani Food / BBQ', null, null, false, 1);
      expect(RestaurantFilter.hasCategory(r.category, 'BBQ'), isTrue);
      expect(RestaurantFilter.hasCategory(r.category, 'pakistani food'), isTrue);
      expect(RestaurantFilter.hasCategory(r.category, 'Pizza'), isFalse);
      final f = RestaurantFilter(category: 'BBQ');
      expect(f.matches(r), isTrue);
      f.deliveryOnly = true;
      expect(f.matches(r), isFalse); // unknown delivery is not "delivery available"
    });

    test('distinct areas are case-insensitive and per city', () {
      expect(RestaurantFilter.distinctAreas(sample, 'bahawalpur'), ['Model Town A', 'Satellite Town']);
      expect(RestaurantFilter.distinctAreas(sample, null), hasLength(3));
    });

    test('counts, featured and newest', () {
      final counts = RestaurantRepository.countByCity(sample);
      expect(counts['bahawalpur'], 3);
      expect(counts['hasilpur'], 1);
      expect(RestaurantRepository.featured(sample, 'bahawalpur'), hasLength(2));
      expect(RestaurantRepository.featured(sample, 'hasilpur'), isEmpty);
      expect(RestaurantRepository.newest(sample, null, 2).map((r) => r.restaurantName), ['B', 'D']);
    });
  });

  group('Firestore wins, bundled data fills gaps', () {
    MenuItem item(String id, String rid, String section, String name) =>
        MenuItem(itemId: id, restaurantId: rid, category: section, itemName: name);

    test('restaurants', () {
      final merged = RestaurantRepository.mergeById([
        Restaurant(restaurantId: 'hasilpur-hfc', restaurantName: 'HFC (edited by admin)'),
        Restaurant(restaurantId: 'new-1', restaurantName: 'Newly Approved Cafe'),
      ], [
        Restaurant(restaurantId: 'hasilpur-hfc', restaurantName: 'HFC Hasilpur'),
        Restaurant(restaurantId: 'hasilpur-afc', restaurantName: 'AFC Hasilpur'),
      ]);
      expect(merged.map((r) => r.restaurantName).toSet(),
          {'AFC Hasilpur', 'HFC (edited by admin)', 'Newly Approved Cafe'});
    });

    test('menus: bundled only for restaurants without Firestore dishes', () {
      final firestore = [item('x1', 'hasilpur-hfc', 'Burgers', 'Real Zinger')];
      final bundled = [
        item('hasilpur-hfc-1', 'hasilpur-hfc', 'Burgers', 'Sample Zinger'),
        item('hasilpur-afc-1', 'hasilpur-afc', 'Burgers', 'Sample Zinger'),
      ];
      final merged = MenuRepository.mergeByRestaurant(firestore, bundled);
      expect(merged, [firestore[0], bundled[1]]);
    });

    test('imported starter dishes keep their original order', () {
      final items = [
        item('hasilpur-hfc-10', 'hasilpur-hfc', 'Fries & Sides', 'French Fries'),
        item('hasilpur-hfc-2', 'hasilpur-hfc', 'Burgers', 'Zinger Cheese Burger'),
        item('hasilpur-hfc-1', 'hasilpur-hfc', 'Burgers', 'Zinger Burger'),
      ]..sort(MenuRepository.compareItems);
      expect(items.map((i) => i.itemId), ['hasilpur-hfc-1', 'hasilpur-hfc-2', 'hasilpur-hfc-10']);
    });
  });

  group('dish stats', () {
    Restaurant rest(String id, bool sample) =>
        Restaurant(restaurantId: id, restaurantName: id.toUpperCase(), menuIsSample: sample);
    MenuItem item(String rid, String name, String section, double price) =>
        MenuItem(itemId: '$rid-$name', restaurantId: rid, itemName: name, category: section, price: price);

    final restaurants = [rest('a', false), rest('b', true), rest('c', false)];
    final items = [
      item('a', 'Zinger Burger', 'Burgers', 450),
      item('b', 'zinger burger ', 'Burgers', 500),
      item('c', 'Zinger Burger', 'Burgers', 550),
      item('a', 'Chicken Karahi (Half)', 'Karahi', 1200),
      item('c', 'Chicken Karahi (Half)', 'Karahi', 1300),
      item('b', 'Pizza Burger', 'Burgers', 550),
      item('a', 'Soft Drink (345 ml)', 'Drinks', 100),
      item('b', 'Soft Drink (345 ml)', 'Drinks', 100),
      item('c', 'Soft Drink (345 ml)', 'Drinks', 100),
      item('x', 'Zinger Burger', 'Burgers', 999), // restaurant not listed
    ];

    test('popular dishes rank by restaurant count, skip drinks and unlisted', () {
      final dishes = DishStats.popularDishes(restaurants, items, 2, 10);
      expect(dishes, hasLength(2));
      final zinger = dishes[0];
      expect(zinger.name, 'Zinger Burger');
      expect(zinger.restaurantCount, 3);
      expect(zinger.minPrice, 450);
      expect(zinger.maxPrice, 550);
      expect(zinger.estimated, isTrue);
      expect(DishStats.priceRange(zinger), 'Rs. 450 – 550');
      expect(dishes[1].restaurantCount, 2);
      expect(dishes[1].estimated, isFalse);
    });

    test('search matches names only from listed restaurants', () {
      final found = DishStats.searchItems(restaurants, items, 'ZINGER', 40);
      expect(found, hasLength(3));
      expect(found[0].price, 450);
      expect(DishStats.searchItems(restaurants, items, '  ', 40), isEmpty);
      expect(DishStats.searchItems(restaurants, items, 'karahi', 1), hasLength(1));
    });
  });
}
