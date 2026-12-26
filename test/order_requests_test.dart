import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';

void main() {
  final now = DateTime(2026, 12, 21, 19);

  group('OrderRequests', () {
    test('only approved restaurants with an owner login confirm in the app', () {
      final r = Restaurant(restaurantId: 'r1', approvalStatus: Restaurant.statusApproved, hasOwnerLogin: true);
      expect(OrderRequests.canConfirmInApp(r), isTrue);
      expect(
        OrderRequests.canConfirmInApp(Restaurant(restaurantId: 'r1', approvalStatus: Restaurant.statusApproved)),
        isFalse,
      );
      expect(OrderRequests.canConfirmInApp(Restaurant(restaurantId: 'r1', hasOwnerLogin: true)), isFalse);
    });

    test('owner email is read, never written back', () {
      final r = Restaurant.fromMap('r1', {'ownerEmail': 'owner@x.pk', 'approvalStatus': 'approved'});
      expect(r.hasOwnerLogin, isTrue);
      expect(r.toMap().containsKey('ownerEmail'), isFalse);
      expect(Restaurant.fromMap('r2', {}).hasOwnerLogin, isFalse);
    });

    test('a new request has exactly the fields the rules allow', () {
      final m = OrderRequests.newRequest(
        customerUid: 'uid',
        restaurantId: 'r1',
        lines: ['Karahi × 2'],
        itemCount: 2,
        total: 1500,
        pickupCode: '4821',
        createdAt: 'SERVER_TIME',
      );
      expect(m.keys.toSet(), {
        'restaurantId', 'restaurantName', 'customerUid', 'lines', 'itemCount', 'total', 'pickupCode', 'status', //
        'createdAt',
      });
      expect(m['status'], 'sent');
      expect(m['restaurantName'], '');
    });

    test('ready time only when confirmed', () {
      final waiting = OrderRequest(id: 'a', readyInMinutes: 30, respondedAt: now);
      expect(waiting.readyAt, isNull);
      final confirmed = OrderRequest(id: 'a', status: 'confirmed', readyInMinutes: 30, respondedAt: now);
      expect(confirmed.readyAt, now.add(const Duration(minutes: 30)));
    });

    test('an order being prepared or sent today holds back deleting the account', () {
      OrderRequest order(String status, Duration age) =>
          OrderRequest(id: status, status: status, createdAt: now.subtract(age));
      const hour = Duration(hours: 1);
      for (final s in ['confirmed', 'ready']) {
        expect(OrderRequests.stillGoing([order('delivered', hour), order(s, hour)], now)?.status, s);
        // Never marked delivered: it doesn't hold the account back for ever.
        expect(OrderRequests.stillGoing([order(s, const Duration(hours: 25))], now), isNull);
      }
      for (final s in ['sent', 'delivered', 'declined']) {
        expect(OrderRequests.stillGoing([order(s, hour)], now), isNull);
      }
      expect(OrderRequests.stillGoing(const [], now), isNull);
    });

    test('owner sees the last day, newest first, unstamped as just now', () {
      final list = [
        OrderRequest(id: 'old', createdAt: now.subtract(const Duration(hours: 25))),
        OrderRequest(id: 'a', createdAt: now.subtract(const Duration(minutes: 5))),
        OrderRequest(id: 'b', createdAt: now.subtract(const Duration(minutes: 1))),
        OrderRequest(id: 'pending'),
      ];
      expect(OrderRequests.recentNewestFirst(list, now).map((r) => r.id), ['pending', 'b', 'a']);
    });
  });

  group('OrderAlerts', () {
    test('new orders: one each, or one summary for many; known ones skipped', () {
      final orders = [
        OrderRequest(id: '1', restaurantName: 'Tandoori House', pickupCode: '4821', itemCount: 2, total: 1500),
        OrderRequest(id: '2', restaurantName: 'Tandoori House', pickupCode: '5932', itemCount: 1, total: 700),
        OrderRequest(id: '3', restaurantName: 'Tandoori House', pickupCode: '6043', itemCount: 1, total: 700),
      ];
      final fresh = OrderAlerts.unknown(orders, {'3'});
      expect(fresh.map((o) => o.id), ['1', '2']);
      final two = OrderAlerts.ownerMessages(fresh);
      expect(two.length, 2);
      expect(two.first.title, '🧾 New order for Tandoori House');
      expect(two.first.body, contains('4821'));
      final many = OrderAlerts.ownerMessages(orders);
      expect(many.single.title, '🧾 3 new orders');
      expect(OrderAlerts.ownerMessages(const []), isEmpty);
    });

    test('the customer is told the answer', () {
      final ok = OrderRequest(id: 'a', status: 'confirmed', readyInMinutes: 30, respondedAt: now);
      final m = OrderAlerts.answerMessage('Tandoori House', ok);
      expect(m.title, '✅ Tandoori House confirmed your order');
      expect(m.body, 'Ready in about 30 min (around 7:30 PM).');
      final no = OrderAlerts.answerMessage('', OrderRequest(id: 'b', status: 'declined'));
      expect(no.title, 'the restaurant can’t take your order');
    });

    test('clock', () {
      expect(OrderAlerts.clock(DateTime(2026, 1, 1, 0, 5)), '12:05 AM');
      expect(OrderAlerts.clock(DateTime(2026, 1, 1, 12, 0)), '12:00 PM');
      expect(OrderAlerts.clock(DateTime(2026, 1, 1, 19, 45)), '7:45 PM');
    });
  });
}
