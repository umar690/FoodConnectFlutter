import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/app_notifications.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/notifications/owner_push.dart';
import 'package:foodconnect_pakistan/notifications/rider_alerts.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/rider_login.dart';
import 'package:foodconnect_pakistan/ui/rider_order_popup.dart';
import 'package:foodconnect_pakistan/utils/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 24, 19);
  OrderRequest order(
    String id, {
    String status = 'confirmed',
    String rider = 'r1',
    String? yes,
    String? no,
    int h = 0,
  }) => OrderRequest(
    id: id,
    status: status,
    restaurantId: 'k1',
    restaurantName: 'Karahi House',
    pickupCode: '4821',
    lines: ['Karahi × 2'],
    riderId: rider,
    riderName: 'Ali',
    riderAcceptedId: yes,
    riderDeclinedId: no,
    createdAt: now.subtract(Duration(hours: h)),
  );

  test('an answer counts only for the rider who gave it', () {
    expect(order('a', yes: 'r1').riderAccepted, isTrue);
    expect(order('a', yes: 'other').riderAccepted, isFalse);
    expect(order('a', no: 'r1').riderDeclined, isTrue);
    expect(order('a', no: 'other').riderDeclined, isFalse);
  });

  test('a rider is asked about their own, active, unanswered, recent orders, oldest first', () {
    final list = OrderRequests.forRider(
      [
        order('new'),
        order('old', h: 2, status: 'ready'),
        order('yes', yes: 'r1'),
        order('no', no: 'r1'),
        order('again', yes: 'other', h: 1),
        order('theirs', rider: 'r2'),
        order('done', status: 'delivered'),
        order('forgotten', h: 30),
      ],
      'r1',
      now,
    );
    expect([for (final o in list) o.id], ['old', 'again', 'new']);
  });

  test('the customer is told once when the rider accepts', () {
    expect(OrderRequests.progressKey(order('a')), 'confirmed:r1');
    final key = OrderRequests.progressKey(order('a', yes: 'r1'));
    expect(key, 'confirmed:r1:accepted');
    expect(OrderRequests.statusOfKey(key), 'confirmed');
    expect(OrderAlerts.answerMessage('K', order('a', yes: 'r1'), before: 'confirmed').title, contains('accepted'));
    expect(
      OrderAlerts.answerMessage(
        'K',
        order('a', yes: 'r1', status: 'ready'),
        before: 'confirmed',
      ).title,
      contains('ready'),
    );
  });

  group('notifications', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      AppNotifications.instance.resetForTest();
    });

    test('say what to collect and where it goes', () {
      final o = OrderRequest(
        id: 'a',
        status: 'ready',
        restaurantName: 'Karahi House',
        pickupCode: '4821',
        lines: ['Karahi × 2'],
        itemCount: 2,
        total: 1850,
        deliveryAddress: 'House 4,\nMain  Bazaar',
        deliveryLat: 29.7,
        deliveryLng: 72.5,
      );
      expect(RiderAlerts.message(o).body.split('\n'), [
        'Order 4821 · 2 items · ${Formatters.pkr(1850)}',
        '📍 House 4, Main Bazaar',
        '📌 Exact location shared',
        'Karahi × 2',
        '✅ Ready to collect now',
        'Tap to answer.',
      ]);
      expect(RiderAlerts.message(order('b')).body, contains('No address given'));
      expect(RiderAlerts.shorten('x' * 300).length, 150);
    });

    test('each order is announced once, and again only after "Can’t take it"', () async {
      final n = AppNotifications.instance;
      await Future.wait([
        RiderAlerts.announce([order('a')], phone: true),
        RiderAlerts.announce([order('a'), order('b')], phone: false),
      ]);
      await RiderAlerts.announce([order('a')], phone: true);
      expect([for (final i in n.items) RiderAlerts.orderOf(i.target)], ['b', 'a']);
      await n.markAllRead();
      await RiderAlerts.declined('a');
      await RiderAlerts.announce([order('a')], phone: true);
      // Listed once, as unread again.
      expect([for (final i in n.items) RiderAlerts.orderOf(i.target)], ['a', 'b']);
      expect(n.unreadCount, 1);
    });

    test('deliveries and profile notifications are told apart', () {
      expect(RiderAlerts.orderOf('${RiderAlerts.target}abc'), 'abc');
      expect(RiderAlerts.orderOf('someRiderId'), isNull);
      expect(RiderAlerts.orderOf(null), isNull);
      expect(RiderPush.isDelivery({'type': 'riderOrder'}), isTrue);
      expect(RiderPush.isDelivery({'type': 'newOrder'}), isFalse);
      expect(AppNotifications.deliveryId('AbCdEfGhIj1234567890'), greaterThanOrEqualTo(200000));
      expect(AppNotifications.deliveryId('a'), isNot(AppNotifications.deliveryId('b')));
    });

    test('nothing is registered before the alert server is set up', () async {
      await RiderPush.sync();
      await RiderPush.remove();
      expect(RiderPush.isRegistered, isFalse);
    });
  });

  group('popup', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      AppNotifications.instance.resetForTest();
    });
    late ValueNotifier<List<OrderRequest>> waiting;
    late List<bool> answers;
    late bool fails;
    late bool refused;
    late bool myRider;

    Future<void> open(WidgetTester t) async {
      waiting = ValueNotifier([order('a')]);
      answers = [];
      fails = false;
      refused = false;
      myRider = true;
      RiderAlerts.resetForTest();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showRiderOrder(
                  c,
                  waiting,
                  'r1',
                  restaurant: (_) async => Restaurant(restaurantName: 'Karahi House', address: 'Main Bazaar', cityName: 'Hasilpur'),
                  isMyRider: (_) async => myRider,
                  answer: (_, _, {required accept}) async {
                    if (fails) throw StateError('offline');
                    if (refused) throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
                    answers.add(accept);
                    return true;
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Order 4821 from Karahi House'), findsOneWidget);
    }

    testWidgets('says where to collect, and joins the notification list once', (t) async {
      await open(t);
      expect(find.text('🏪 Main Bazaar, Hasilpur'), findsOneWidget);
      expect(find.text('COLLECT FROM'), findsOneWidget);
      expect(find.text('DELIVER TO'), findsOneWidget);
      final items = AppNotifications.instance.items;
      expect(items.single.title, '🛵 New delivery from Karahi House');
      expect(RiderAlerts.orderOf(items.single.target), 'a');
      waiting.value = const [];
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
    });

    testWidgets('stays when tapped outside or on back, and closes on "available"', (t) async {
      await open(t);
      await t.tapAt(const Offset(4, 4));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('I’m available'), findsOneWidget);
      await t.ensureVisible(find.text('I’m available'));
      await t.tap(find.text('I’m available'));
      await t.pumpAndSettle();
      expect(answers, [true]);
      expect(find.text('I’m available'), findsNothing);
    });

    testWidgets('stays with a message when the answer could not be sent', (t) async {
      await open(t);
      fails = true;
      await t.ensureVisible(find.text('Can’t take it'));
      await t.tap(find.text('Can’t take it'));
      await t.pumpAndSettle();
      expect(find.textContaining('Couldn’t send your answer'), findsOneWidget);
      expect(find.text('I’m available'), findsOneWidget);
      waiting.value = const [];
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
    });

    testWidgets('closes and explains when the profile belongs to another login', (t) async {
      await open(t);
      refused = true;
      myRider = false;
      await t.ensureVisible(find.text('I’m available'));
      await t.tap(find.text('I’m available'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('I’m available'), findsNothing);
      expect(find.textContaining('made with another login'), findsOneWidget);
      expect(find.textContaining('Check your internet'), findsNothing);
      expect(RiderOrders.instance.wrongLogin.value, isTrue);
      await t.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('refused because someone else was just picked: says so, not a login problem', (t) async {
      RiderOrders.instance.wrongLogin.value = false;
      await open(t);
      refused = true;
      await t.ensureVisible(find.text('Can’t take it'));
      await t.tap(find.text('Can’t take it'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('I’m available'), findsNothing);
      expect(find.text('This order isn’t waiting for you anymore.'), findsOneWidget);
      expect(RiderOrders.instance.wrongLogin.value, isFalse);
      await t.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('a guest rider is warned before another login replaces theirs', (t) async {
      late BuildContext context;
      await t.pumpWidget(MaterialApp(home: Builder(builder: (c) { context = c; return const SizedBox(); })));
      final keep = RiderLogin.confirm(context);
      await t.pumpAndSettle();
      await t.tap(find.text('Keep my profile'));
      await t.pumpAndSettle();
      expect(await keep, isFalse);
      final go = RiderLogin.confirm(context);
      await t.pumpAndSettle();
      await t.tap(find.text('Log in anyway'));
      await t.pumpAndSettle();
      expect(await go, isTrue);
    });

    testWidgets('closes by itself when the restaurant picks someone else', (t) async {
      await open(t);
      // Marked ready: gone from one list for a moment, then back. The popup stays.
      waiting.value = const [];
      await t.pump(const Duration(milliseconds: 300));
      waiting.value = [order('a', status: 'ready')];
      await t.pump(const Duration(seconds: 2));
      expect(find.text('✅ Ready to collect now'), findsOneWidget);
      waiting.value = const [];
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('I’m available'), findsNothing);
      expect(answers, isEmpty);
    });
  });
}
