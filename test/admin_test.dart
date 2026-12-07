import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/admin_repository.dart';
import 'package:foodconnect_pakistan/utils/validators.dart';

void main() {
  group('AdminFilters', () {
    test('unknown or missing status counts as pending', () {
      final all = [
        Restaurant(restaurantId: 'a', approvalStatus: 'approved'),
        Restaurant(restaurantId: 'b', approvalStatus: 'rejected'),
        Restaurant(restaurantId: 'c', approvalStatus: 'something'),
        Restaurant(restaurantId: 'd'),
      ];
      expect(AdminFilters.withStatus(all, Restaurant.statusPending).map((r) => r.restaurantId), ['c', 'd']);
      expect(AdminFilters.withStatus(all, Restaurant.statusApproved).single.restaurantId, 'a');
    });

    test('rider tabs: deactivated wins over verified', () {
      expect(AdminFilters.tabOf(DeliveryRider()), RiderTab.pending);
      expect(AdminFilters.tabOf(DeliveryRider(isVerified: true)), RiderTab.verified);
      expect(AdminFilters.tabOf(DeliveryRider(isVerified: true, deactivatedByAdmin: true)), RiderTab.deactivated);
    });

    test('a verified rider is public only while available and consenting', () {
      expect(AdminFilters.isPublic(DeliveryRider(isVerified: true, publicContactConsent: true)), isTrue);
      expect(AdminFilters.isPublic(DeliveryRider(isVerified: true, publicContactConsent: false)), isFalse);
      expect(AdminFilters.isPublic(DeliveryRider(isVerified: true, publicContactConsent: true, isAvailable: false)),
          isFalse);
    });

    test('slug', () {
      expect(AdminFilters.slug('Rahim Yar Khan'), 'rahim_yar_khan');
      expect(AdminFilters.slug(' Café & Bakery! '), 'cafe_bakery');
      expect(AdminFilters.slug('!!'), '');
    });
  });

  group('RestaurantValidator.validateAdmin', () {
    test('only name, city, area, address and category are required', () {
      final errors = RestaurantValidator.validateAdmin(
          name: 'Al Madina', cityId: 'hasilpur', area: 'Main Bazaar', address: 'Near Chowk, Hasilpur', category: 'BBQ');
      expect(errors, isEmpty);
    });

    test('what is filled in must still be valid', () {
      final errors = RestaurantValidator.validateAdmin(
          name: 'Al Madina', cityId: 'hasilpur', area: 'Main Bazaar', address: 'Near Chowk, Hasilpur', category: 'BBQ',
          phone: '123', opening: '11:00', locationText: 'somewhere', description: 'short');
      expect(errors, {RestaurantField.phone, RestaurantField.closing, RestaurantField.location, RestaurantField.description});
    });

    test('an empty form still needs the basics', () {
      expect(RestaurantValidator.validateAdmin(), {
        RestaurantField.name, RestaurantField.city, RestaurantField.area, RestaurantField.address, RestaurantField.category,
      });
    });
  });
}
