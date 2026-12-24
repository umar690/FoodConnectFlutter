import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/rider_order_popup.dart';
import 'package:material_ui/material_ui.dart';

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

  group('popup', () {
    late ValueNotifier<List<OrderRequest>> waiting;
    late List<bool> answers;
    late bool fails;

    Future<void> open(WidgetTester t) async {
      waiting = ValueNotifier([order('a')]);
      answers = [];
      fails = false;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showRiderOrder(
                  c,
                  waiting,
                  'r1',
                  answer: (_, _, {required accept}) async {
                    if (fails) throw StateError('offline');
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
