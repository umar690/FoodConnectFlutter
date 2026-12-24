import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/my_deliveries_screen.dart';
import 'package:foodconnect_pakistan/utils/contact.dart';
import 'package:foodconnect_pakistan/utils/rider_message.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 12, 24, 19);
  OrderRequest order(
    String id, {
    String status = 'ready',
    String? yes = 'r1',
    String? no,
    String? got,
    int h = 0,
    String? address = 'House 5, Gulberg',
    double? lat,
    double? lng,
  }) => OrderRequest(
    id: id,
    status: status,
    restaurantId: 'k',
    restaurantName: 'Karahi House',
    pickupCode: '4821',
    lines: ['Karahi × 2'],
    total: 1500,
    customerName: 'Sana',
    customerPhone: '+923004445566',
    deliveryAddress: address,
    deliveryLat: lat,
    deliveryLng: lng,
    riderId: 'r1',
    riderName: 'Ali',
    riderAcceptedId: yes,
    riderDeclinedId: no,
    riderPickedUpId: got,
    createdAt: now.subtract(Duration(hours: h)),
  );

  test('"picked up" counts only for the rider who accepted', () {
    expect(order('a', got: 'r1').riderPickedUp, isTrue);
    expect(order('a', got: 'other').riderPickedUp, isFalse);
    expect(order('a', yes: null, got: 'r1').riderPickedUp, isFalse);
  });

  test('a rider sees accepted orders until delivered, the ones in hand first', () {
    final list = OrderRequests.deliveriesOf(
      [
        order('new'),
        order('old', h: 2),
        order('hand', h: 1, got: 'r1'),
        order('unanswered', yes: null),
        order('no', no: 'r1'),
        order('done', status: 'delivered'),
        order('forgotten', h: 30),
      ],
      'r1',
      now,
    );
    expect([for (final o in list) o.id], ['hand', 'old', 'new']);
  });

  test('the customer is told once when the food is picked up', () {
    final o = order('a', got: 'r1');
    expect(OrderRequests.progressKey(o), 'ready:r1:picked');
    expect(OrderAlerts.answerMessage('K', o, before: 'ready').title, contains('on the way'));
    expect(OrderAlerts.answerMessage('K', o, before: 'confirmed').title, contains('is ready'));
  });

  test('an exact location is saved as two numbers and used for the map links', () {
    final m = OrderRequests.newRequest(
      customerUid: 'u',
      restaurantId: 'k',
      lines: ['Tea × 1'],
      itemCount: 1,
      total: 50,
      pickupCode: '4821',
      createdAt: now,
      customer: const OrderCustomer(name: 'Sana', phone: '03004445566', pin: (31.5204, 74.3587)),
    );
    expect(m['deliveryLat'], 31.5204);
    expect(m['deliveryLng'], 74.3587);
    final o = OrderRequest.fromMap('a', m);
    expect(o.pin, '31.520400,74.358700');
    expect(o.isDelivery, isTrue);
    expect(Contact.pinLink(o.pin!), contains('query=31.520400%2C74.358700'));
    final text = RiderMessage.build(o, Restaurant(restaurantId: 'k', restaurantName: 'K'), ready: true);
    expect(text, contains('destination=31.520400%2C74.358700'));
    expect(text, isNot(contains('No address given')));
  });

  test('without a location nothing extra is saved', () {
    final m = OrderRequests.newRequest(
      customerUid: 'u',
      restaurantId: 'k',
      lines: ['Tea × 1'],
      itemCount: 1,
      total: 50,
      pickupCode: '4821',
      createdAt: now,
      customer: const OrderCustomer(name: 'Sana', phone: '03004445566'),
    );
    expect(m.containsKey('deliveryLat'), isFalse);
    expect(OrderRequest.fromMap('a', m).isDelivery, isFalse);
  });

  Future<List<String>> show(WidgetTester t, OrderRequest o, {bool fails = false}) async {
    final picked = <String>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryList(
            orders: [o],
            restaurant: (_) async =>
                Restaurant(restaurantId: 'k', restaurantName: 'Karahi House', address: '12 Main Road'),
            pickUp: (id, rider) async {
              if (fails) throw StateError('offline');
              picked.add('$id by $rider');
              return true;
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return picked;
  }

  testWidgets('shows both places and asks before saving "Picked up"', (t) async {
    final picked = await show(t, order('a', lat: 31.5, lng: 74.3));
    expect(find.textContaining('12 Main Road'), findsOneWidget);
    expect(find.textContaining('Exact location shared'), findsOneWidget);
    await t.ensureVisible(find.text('Picked up'));
    await t.tap(find.text('Picked up'));
    await t.pumpAndSettle();
    await t.tap(find.text('Not yet'));
    await t.pumpAndSettle();
    expect(picked, isEmpty);
    await t.tap(find.text('Picked up'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yes, picked up'));
    await t.pumpAndSettle();
    expect(picked, ['a by r1']);
  });

  testWidgets('keeps the button when saving failed, and drops it once picked up', (t) async {
    await show(t, order('a'), fails: true);
    await t.ensureVisible(find.text('Picked up'));
    await t.tap(find.text('Picked up'));
    await t.pumpAndSettle();
    await t.tap(find.text('Yes, picked up'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Couldn’t save it'), findsOneWidget);
    expect(find.text('Picked up'), findsOneWidget);
    await show(t, order('a', got: 'r1'));
    expect(find.text('Picked up'), findsNothing);
    expect(find.textContaining('You have the food'), findsOneWidget);
  });
}
