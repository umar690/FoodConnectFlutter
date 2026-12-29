import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/customer_contact.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/admin_dashboard_screen.dart';
import 'package:foodconnect_pakistan/ui/mode_switch.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // 7 pm in Pakistan (14:00 UTC).
  final now = DateTime.utc(2026, 12, 21, 14);

  OrderRequest order(
    String id,
    String status, {
    Duration ago = const Duration(minutes: 5),
    double total = 1000,
    String? riderId,
  }) => OrderRequest(
    id: id,
    status: status,
    total: total,
    createdAt: now.subtract(ago),
    riderId: riderId,
    riderName: riderId == null ? null : 'Bilal',
    riderPhone: riderId == null ? null : '+923001234567',
  );

  group('Order steps', () {
    test('confirmed (preparing) → ready → delivered; finished ones stop', () {
      expect(OrderRequests.nextStatus(OrderRequests.statusConfirmed), OrderRequests.statusReady);
      expect(OrderRequests.nextStatus(OrderRequests.statusReady), OrderRequests.statusDelivered);
      expect(OrderRequests.nextStatus(OrderRequests.statusDelivered), isNull);
      expect(OrderRequests.nextStatus(OrderRequests.statusSent), isNull);
      expect(OrderRequests.isFinished(OrderRequests.statusDelivered), isTrue);
      expect(OrderRequests.isFinished(OrderRequests.statusDeclined), isTrue);
      expect(OrderRequests.isFinished(OrderRequests.statusReady), isFalse);
    });

    test('a rider is picked only while the order is preparing or ready', () {
      expect(OrderRequests.canAssignRider(OrderRequests.statusConfirmed), isTrue);
      expect(OrderRequests.canAssignRider(OrderRequests.statusReady), isTrue);
      expect(OrderRequests.canAssignRider(OrderRequests.statusSent), isFalse);
      expect(OrderRequests.canAssignRider(OrderRequests.statusDelivered), isFalse);
    });
  });

  group('Owner tabs and today', () {
    final all = [
      order('new2', OrderRequests.statusSent, ago: const Duration(minutes: 2)),
      order('new1', OrderRequests.statusSent, ago: const Duration(minutes: 9)),
      order('stale', OrderRequests.statusSent, ago: const Duration(days: 2)),
      order('cooking', OrderRequests.statusConfirmed, total: 500),
      order('ready', OrderRequests.statusReady, total: 700),
      order('done', OrderRequests.statusDelivered, ago: const Duration(hours: 1), total: 300),
      order('no', OrderRequests.statusDeclined, ago: const Duration(hours: 2)),
      order('yesterday', OrderRequests.statusDelivered, ago: const Duration(days: 1), total: 9000),
    ];

    test('new oldest first, active, done newest first with stale unanswered ones', () {
      List<String> ids(OrderTab t) => [for (final o in OrderRequests.inTab(all, t, now)) o.id];
      expect(ids(OrderTab.newOrders), ['new1', 'new2']);
      expect(ids(OrderTab.active), containsAll(['cooking', 'ready']));
      expect(ids(OrderTab.done), ['done', 'no', 'yesterday', 'stale']);
    });

    test("today's orders and sales count confirmed, ready and delivered ones of today only", () {
      final s = OrderRequests.today(all, now);
      expect(s.orders, 3);
      expect(s.sales, 1500);
      expect(s.waiting, 2);
    });

    test('a dish line is read as name and count', () {
      expect(OrderRequests.parseLine('Chicken Biryani × 2'), ('Chicken Biryani', 2));
      expect(OrderRequests.parseLine('Naan'), ('Naan', 1));
      expect(OrderRequests.parseLine('Tea × x'), ('Tea × x', 1));
    });

    test('the last 7 days count taken orders and rank the dishes sold most', () {
      OrderRequest withLines(String id, String status, List<String> lines, {Duration ago = const Duration(hours: 1)}) =>
          OrderRequest(id: id, status: status, total: 1000, lines: lines, createdAt: now.subtract(ago));
      final week = OrderRequests.week([
        withLines('a', OrderRequests.statusDelivered, ['Biryani × 2', 'Naan × 4']),
        withLines('b', OrderRequests.statusConfirmed, ['biryani × 3']),
        withLines('c', OrderRequests.statusDeclined, ['Naan × 50']),
        withLines('d', OrderRequests.statusSent, ['Naan × 50']),
        withLines('old', OrderRequests.statusDelivered, ['Naan × 50'], ago: const Duration(days: 9)),
      ], now);
      expect(week.orders, 2);
      expect(week.sales, 2000);
      expect(week.topDishes, [('Biryani', 5), ('Naan', 4)]);
    });

    test('the same order from two lists is shown once', () {
      final a = order('x', OrderRequests.statusSent);
      final b = order('x', OrderRequests.statusConfirmed);
      final merged = OrderRequests.merge([
        [a],
        [b],
      ]);
      expect(merged, hasLength(1));
      expect(merged.single.status, OrderRequests.statusConfirmed);
    });
  });

  group('Pakistan days', () {
    test('day keys follow Pakistan time, not UTC', () {
      // 20:30 UTC is 01:30 the next day in Pakistan.
      expect(OrderRequests.dayKey(DateTime.utc(2026, 12, 21, 20, 30)), '20261222');
      expect(OrderRequests.dayKey(DateTime.utc(2026, 12, 21, 18, 59)), '20261221');
    });

    test('the last 7 days, today first', () {
      final days = OrderRequests.lastDays(now, 7);
      expect(days, hasLength(7));
      expect(days.first, '20261221');
      expect(days.last, '20261215');
    });
  });

  group('Customer updates', () {
    test('a new step or a newly picked rider changes what the customer is told', () {
      final cooking = order('a', OrderRequests.statusConfirmed);
      final withRider = order('a', OrderRequests.statusConfirmed, riderId: 'r9');
      expect(OrderRequests.progressKey(cooking), 'confirmed');
      expect(OrderRequests.progressKey(withRider), 'confirmed:r9');
      expect(OrderRequests.statusOfKey('confirmed:r9'), 'confirmed');
      expect(OrderRequests.statusOfKey(''), '');
    });

    test('notifications for the rider, ready and delivered', () {
      final rider = OrderAlerts.answerMessage(
        'Tandoori House',
        order('a', OrderRequests.statusConfirmed, riderId: 'r9'),
        before: OrderRequests.statusConfirmed,
      );
      expect(rider.title, contains('Bilal'));
      final ready = OrderAlerts.answerMessage('Tandoori House', order('a', OrderRequests.statusReady, riderId: 'r9'));
      expect(ready.title, contains('ready'));
      expect(ready.body, contains('Bilal'));
      final done = OrderAlerts.answerMessage('Tandoori House', order('a', OrderRequests.statusDelivered));
      expect(done.title, contains('delivered'));
    });
  });

  group('Customer details', () {
    test('a new order carries the name, a callable phone, address and note', () {
      final m = OrderRequests.newRequest(
        customerUid: 'u1',
        restaurantId: 'r1',
        lines: const ['Naan × 2'],
        itemCount: 2,
        total: 80,
        pickupCode: '1234',
        createdAt: now,
        day: '20261221',
        customer: const OrderCustomer(name: ' Ali ', phone: '0300 1234567', address: 'House 12', note: ' '),
      );
      expect(m['customerName'], 'Ali');
      expect(m['customerPhone'], '+923001234567');
      expect(m['deliveryAddress'], 'House 12');
      expect(m.containsKey('note'), isFalse);
      expect(m['day'], '20261221');
    });

    test('name and phone checks', () {
      expect(CustomerContact.isValidName('Ali'), isTrue);
      expect(CustomerContact.isValidName(' A '), isFalse);
      expect(CustomerContact.isValidName('علی'), isTrue);
      expect(CustomerContact.isValidPhone('0300 1234567'), isTrue);
      expect(CustomerContact.isValidPhone('12'), isFalse);
    });

    test('saved details come back, and empty ones are filled from the profile', () async {
      SharedPreferences.setMockInitialValues({});
      await const CustomerContact(name: 'Ali', phone: '03001234567').save();
      final c = (await CustomerContact.load()).withProfile(name: 'Other', address: 'Model Town');
      expect(c.name, 'Ali');
      expect(c.phone, '03001234567');
      expect(c.address, 'Model Town');
    });

    test('the WhatsApp message has phone, address and note on their own lines', () {
      final cart = OrderCarts().forRestaurant('r1')..change(MenuItem(itemId: 'n', itemName: 'Naan', price: 40), 2);
      final m = cart.message(
        note: 'Less spicy',
        customerName: 'Ali',
        customerPhone: '0300 1234567',
        address: 'House 12, Model Town',
      );
      expect(m, contains('Name: Ali\nPhone: 0300 1234567\nDelivery address: House 12, Model Town\nNote: Less spicy\n'));
      expect(m, isNot(contains('Delivery address / note')));
    });
  });

  testWidgets('the switch animation plays, then opens the owner app as the only screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                ModeSwitch.go(context, to: AppMode.owner, name: 'Tandoori House', next: (_) => const Text('OWNER APP')),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('Switching to your restaurant'), findsOneWidget);
    expect(find.text('Tandoori House'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('OWNER APP'), findsOneWidget);
    expect(find.text('go'), findsNothing);
    expect(Navigator.of(tester.element(find.text('OWNER APP'))).canPop(), isFalse);
  });

  testWidgets('the administrator switch shows the shield, then the dashboard as the only screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => ModeSwitch.go(context, to: AppMode.admin, next: (_) => const Text('ADMIN APP')),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('Switching to Administrator'), findsOneWidget);
    expect(find.text('Restaurants, riders, cities and news'), findsOneWidget);
    expect(find.byIcon(Icons.admin_panel_settings_outlined), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('ADMIN APP'), findsOneWidget);
    expect(Navigator.of(tester.element(find.text('ADMIN APP'))).canPop(), isFalse);
  });

  test('a restaurant without the switch is taking orders', () {
    expect(Restaurant.fromMap('r1', {'restaurantName': 'A'}).acceptingOrders, isTrue);
    expect(Restaurant.fromMap('r1', {'restaurantName': 'A', 'acceptingOrders': false}).acceptingOrders, isFalse);
  });

  testWidgets('the administrator app has Home, Restaurants, Riders and More tabs', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump();
    final bar = find.byType(NavigationBar);
    expect(bar, findsOneWidget);
    for (final t in ['Home', 'Restaurants', 'Riders', 'More']) {
      expect(find.descendant(of: bar, matching: find.text(t)), findsOneWidget);
    }
    expect(find.text('Overview'), findsOneWidget);
    await tester.tap(find.descendant(of: bar, matching: find.text('More')));
    await tester.pump();
    expect(find.text('Cities'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Starter data'), 100, scrollable: find.byType(Scrollable).last);
    expect(find.text('Starter data'), findsOneWidget);
  });
}
