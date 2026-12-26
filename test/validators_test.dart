import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/utils/validators.dart';

void main() {
  group('RestaurantValidator', () {
    Set<RestaurantField> valid({
      String name = 'Yadgar Restaurant',
      String phone = '0300-1234567',
      String whatsapp = '0300-1234567',
      String location = '29.6890, 72.5525',
      String? delivery = 'yes',
      String charges = '',
      String opening = '11:00',
      String closing = '23:30',
      String description = 'Karahi, BBQ and fresh naan.',
    }) =>
        RestaurantValidator.validate(
          name: name,
          owner: 'Muhammad Ali',
          cityId: 'hasilpur',
          area: 'Main Bazaar',
          address: 'Near Railway Station, Hasilpur',
          category: 'BBQ',
          phone: phone,
          whatsapp: whatsapp,
          opening: opening,
          closing: closing,
          description: description,
          locationText: location,
          delivery: delivery,
          chargesText: charges,
        );

    test('a complete form passes', () => expect(valid(), isEmpty));

    test('empty form flags every required field', () {
      final errors = RestaurantValidator.validate();
      // Delivery charges and the minimum order are optional.
      const optional = {RestaurantField.charges, RestaurantField.minimum};
      expect(errors, RestaurantField.values.toSet().difference(optional));
    });

    test('Google Maps link with coordinates is accepted, a plain place link is not', () {
      expect(valid(location: 'https://www.google.com/maps/@29.6890,72.5525,17z'), isEmpty);
      expect(valid(location: 'https://maps.app.goo.gl/abc'), contains(RestaurantField.location));
    });

    test('bad phone, times and short description are reported', () {
      expect(valid(phone: '12345'), contains(RestaurantField.phone));
      expect(valid(opening: ''), contains(RestaurantField.opening));
      expect(valid(description: 'Good'), contains(RestaurantField.description));
    });

    test('delivery must be chosen; charges are checked only when delivering', () {
      expect(valid(delivery: null), contains(RestaurantField.delivery));
      expect(valid(charges: '9000'), contains(RestaurantField.charges));
      expect(valid(charges: '150'), isEmpty);
      expect(valid(delivery: 'no', charges: '9000'), isEmpty);
    });

    test('dish needs a name, a section and a positive price', () {
      expect(RestaurantValidator.validateItem('Zinger Burger', 'Burgers', '450'), isEmpty);
      expect(RestaurantValidator.validateItem('Z', 'B', '0'), {ItemField.name, ItemField.section, ItemField.price});
      expect(RestaurantValidator.validateItem('Family Deal', 'Deals', '1,250'), isEmpty);
      expect(RestaurantValidator.validateItem('Gold', 'Deals', '200000'), {ItemField.price});
    });

    test('parseAmount', () {
      expect(RestaurantValidator.parseAmount(' 1,500 ', 5000), 1500);
      expect(RestaurantValidator.parseAmount('-1', 5000), isNull);
      expect(RestaurantValidator.parseAmount('abc', 5000), isNull);
      expect(RestaurantValidator.parseAmount('', 5000), isNull);
    });
  });

  group('RiderValidator', () {
    Set<RiderField> valid({String areas = 'Model Town, Main Bazaar', String charges = '', bool consent = true}) =>
        RiderValidator.validate(
          name: 'Ahmed Raza',
          phone: '0301-7654321',
          whatsapp: '0301-7654321',
          cityId: 'bahawalpur',
          areasText: areas,
          vehicle: 'Motorcycle',
          hours: '11 AM – 11 PM',
          chargesText: charges,
          consent: consent,
        );

    test('a complete form passes', () => expect(valid(), isEmpty));

    test('consent is required', () => expect(valid(consent: false), {RiderField.consent}));

    test('areas: at least one, at most 15', () {
      expect(valid(areas: ' , ;'), {RiderField.areas});
      expect(valid(areas: List.generate(16, (i) => 'Block $i').join(',')), {RiderField.areas});
    });

    test('charges are optional but must be 0–5000', () {
      expect(valid(charges: '100'), isEmpty);
      expect(valid(charges: '6000'), {RiderField.charges});
    });

    test('parseAreas trims, merges spaces and drops duplicates', () {
      expect(RiderValidator.parseAreas('Model  Town, model town\nMain Bazaar; '), ['Model Town', 'Main Bazaar']);
    });
  });
}
