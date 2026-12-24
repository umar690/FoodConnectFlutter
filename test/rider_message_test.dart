import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/data_repository.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/utils/rider_message.dart';

void main() {
  final restaurant = Restaurant(
    restaurantId: 'r1',
    restaurantName: 'Karahi House',
    address: '12 Main Road',
    area: 'Model Town',
    cityName: 'Lahore',
    phoneNumber: '+923001112233',
    latitude: 31.5,
    longitude: 74.3,
  );
  final order = OrderRequest(
    id: 'o1',
    restaurantName: 'Karahi House',
    lines: ['Karahi × 2', 'Naan × 4'],
    total: 1500,
    pickupCode: '4821',
    customerName: 'Sana',
    customerPhone: '+923004445566',
    deliveryAddress: 'House 5, Gulberg',
    note: 'Ring twice',
  );

  test('has the pickup place, the customer, both directions links and the dishes', () {
    final m = RiderMessage.build(order, restaurant, ready: true);
    expect(m, contains('4821'));
    expect(m, contains('The food is ready'));
    expect(m, contains('12 Main Road, Model Town, Lahore'));
    expect(m, contains('destination=31.500000%2C74.300000'));
    expect(m, contains('+923004445566'));
    expect(m, contains('destination=House+5%2C+Gulberg%2C+Lahore%2C+Pakistan'));
    expect(m, contains('• Karahi × 2\n• Naan × 4'));
    expect(m, contains('Ring twice'));
    expect(m.indexOf('COLLECT FROM'), lessThan(m.indexOf('DELIVER TO')));
  });

  test('says when the food will be ready while it is being prepared', () {
    expect(RiderMessage.build(order, restaurant, ready: false, readyBy: '7:30 PM'), contains('ready by 7:30 PM'));
    expect(RiderMessage.build(order, restaurant, ready: false), contains('being prepared'));
  });

  test('without a map pin the restaurant is searched by address; missing details leave no gaps', () {
    final m = RiderMessage.build(
      OrderRequest(id: 'o2', lines: ['Tea × 1']),
      Restaurant(restaurantId: 'r2', restaurantName: 'Chai', cityName: 'Hasilpur'),
      ready: false,
    );
    expect(m, contains('destination=Chai%2C+Hasilpur%2C+Pakistan'));
    expect(m, contains('No address given'));
    expect(m, isNot(contains('null')));
    expect(m, isNot(contains('👤')));
  });

  test('uses the WhatsApp number of the rider, or else the phone number', () {
    expect(RiderRepository.whatsAppOf(DeliveryRider(phoneNumber: '1', whatsappNumber: '2')), '2');
    expect(RiderRepository.whatsAppOf(DeliveryRider(phoneNumber: '1', whatsappNumber: ' ')), '1');
  });
}
