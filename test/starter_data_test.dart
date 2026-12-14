import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/data_repository.dart';
import 'package:foodconnect_pakistan/repositories/places_repository.dart';
import 'package:foodconnect_pakistan/repositories/starter_data_parser.dart';
import 'package:foodconnect_pakistan/utils/formatters.dart';
import 'package:foodconnect_pakistan/utils/opening_hours.dart';
import 'package:foodconnect_pakistan/utils/phone_utils.dart';

/// Validates the bundled assets/starter_data.json (the Hasilpur restaurants).
void main() {
  final data = StarterDataParser.parse(File('assets/starter_data.json').readAsStringSync());

  Restaurant find(String id) => data.restaurants.firstWhere((r) => r.restaurantId == id);

  test('has all thirty Hasilpur restaurants (incl. bakeries and Velvet Cafe Grill)', () {
    expect(data.restaurants, hasLength(30));
    final ids = <String>{};
    for (final r in data.restaurants) {
      expect(ids.add(r.restaurantId), isTrue, reason: 'duplicate id ${r.restaurantId}');
      expect(r.cityId, 'hasilpur');
      expect(r.cityName, 'Hasilpur');
      expect(r.approvalStatus, Restaurant.statusApproved);
      expect(r.menuIsSample, isTrue);
      expect(r.createdAt, isNotNull);
      expect(r.hasLocation, isTrue, reason: r.restaurantName);
      expect(r.latitude, inExclusiveRange(29.65, 29.75), reason: r.restaurantName);
      expect(r.longitude, inExclusiveRange(72.50, 72.58), reason: r.restaurantName);
      expect(r.area, isNotNull);
      expect(r.address, isNotNull);
      // Hours are either both present and valid, or both left empty (not invented).
      expect(r.openingTime == null, r.closingTime == null, reason: r.restaurantName);
      if (r.openingTime != null) {
        expect(OpeningHours.parseMinutes(r.openingTime), greaterThanOrEqualTo(0));
        expect(OpeningHours.parseMinutes(r.closingTime), greaterThanOrEqualTo(0));
      }
    }
  });

  test('only confirmed facts are filled in', () {
    expect(find('hasilpur-pizza-62').deliveryAvailable, isTrue);
    expect(find('hasilpur-hfc').deliveryAvailable, isNull);
    expect(find('hasilpur-hamza-pizza-club').openingTime, isNull);
    expect(find('hasilpur-baba-tikka-shop').openingTime, isNull);
    final tasty = find('hasilpur-tasty-hotel');
    expect(OpeningHours.formatRange(tasty.openingTime, tasty.closingTime), 'Open 24 hours');
    final areas = RestaurantFilter.distinctAreas(data.restaurants, 'hasilpur');
    expect(areas, contains('Bahawalpur Road'));
    expect(areas.length, greaterThanOrEqualTo(8));
  });

  test('phone numbers are valid Pakistani numbers', () {
    var withPhone = 0;
    for (final r in data.restaurants) {
      if (r.phoneNumber != null) {
        withPhone++;
        expect(PhoneUtils.toInternationalDigits(r.phoneNumber), isNotNull, reason: 'bad phone for ${r.restaurantName}');
      }
      if (r.whatsappNumber != null) {
        expect(PhoneUtils.toInternationalDigits(r.whatsappNumber), isNotNull,
            reason: 'bad WhatsApp for ${r.restaurantName}');
      }
    }
    expect(withPhone, 27); // 3 places (incl. Baba Mehnga) have no verified number
    final baba = find('hasilpur-baba-mehnga');
    expect(baba.phoneNumber, isNull);
    expect(baba.hasWhatsapp, isFalse);
    expect(find('hasilpur-hfc').hasWhatsapp, isFalse); // landline
    expect(PhoneUtils.toInternationalDigits(find('hasilpur-yadgar-restaurant').whatsappNumber), '923002448334');
  });

  test('every category is a known category', () {
    final known = {
      for (final c in CategoryRepository.instance.allCategoriesIncludingInactive) c.categoryName.toLowerCase(),
      'broast', // shown as a label; these restaurants also list "Fast Food"
    };
    for (final r in data.restaurants) {
      for (final part in r.category!.split('/')) {
        expect(known, contains(part.trim().toLowerCase()), reason: '${r.restaurantName}: unknown category $part');
      }
    }
  });

  test('every restaurant has a grouped menu with prices', () {
    final itemIds = <String>{};
    for (final r in data.restaurants) {
      final menu = data.menus[r.restaurantId];
      expect(menu, isNotNull);
      expect(menu!.length, greaterThanOrEqualTo(8), reason: '${r.restaurantName} menu too short');
      for (final item in menu) {
        expect(item.restaurantId, r.restaurantId);
        expect(item.price, greaterThan(0));
        expect(item.isAvailable, isTrue);
        expect(itemIds.add(item.itemId), isTrue);
      }
      expect(MenuRepository.groupByCategory(menu).length, greaterThanOrEqualTo(3));
    }
  });
}
