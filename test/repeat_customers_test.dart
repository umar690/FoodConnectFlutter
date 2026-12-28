import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/repositories/owner_repository.dart';
import 'package:foodconnect_pakistan/repositories/promo_codes.dart';
import 'package:foodconnect_pakistan/repositories/reward_cards.dart';
import 'package:foodconnect_pakistan/repositories/rider_ratings_repository.dart';
import 'package:foodconnect_pakistan/ui/order_sheet.dart';
import 'package:foodconnect_pakistan/ui/order_time_box.dart';
import 'package:foodconnect_pakistan/ui/owner_dashboard.dart';
import 'package:foodconnect_pakistan/ui/owner_reviews_screen.dart';
import 'package:foodconnect_pakistan/ui/promo_box.dart';
import 'package:foodconnect_pakistan/ui/restaurant_ratings.dart';
import 'package:foodconnect_pakistan/ui/reward_box.dart';
import 'package:foodconnect_pakistan/ui/reward_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/order_time.dart';
import 'package:foodconnect_pakistan/utils/sales_report.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Restaurant restaurant({int? orders = 10, int? percent = 20, double? most = 300, bool login = true}) => Restaurant(
  restaurantId: 'r1',
  restaurantName: 'Savour Foods Hasilpur',
  phoneNumber: '0300 1234567',
  whatsappNumber: '0300 1234567',
  deliveryAvailable: true,
  approvalStatus: Restaurant.statusApproved,
  hasOwnerLogin: login,
  rewardOrders: orders,
  rewardPercent: percent,
  rewardMax: most,
);

final burger = MenuItem(itemId: '1', itemName: 'Zinger Burger', category: 'Burgers', price: 450);
const plan = RewardPlan(orders: 10, percent: 20, most: 300);

OrderRequest order(String status, {DateTime? later, String? reason, int cost = 0, List<String>? lines, String id = 'o'}) =>
    OrderRequest(
      id: id,
      restaurantId: 'r1',
      restaurantName: 'HFC',
      status: status,
      pickupCode: '4821',
      total: 720,
      discount: cost > 0 ? 180 : 0,
      itemCount: 2,
      lines: lines ?? const ['Zinger Burger × 2'],
      deliveryAddress: 'Street 1',
      createdAt: DateTime.now(),
      scheduledFor: later,
      declineReason: reason,
      rewardCost: cost,
    );

Widget app(Widget home, {TextDirection dir = TextDirection.ltr, double text = 1}) => MaterialApp(
  theme: buildTheme(),
  home: home,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: Directionality(textDirection: dir, child: child!),
  ),
);

void phone(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Widget opener(void Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open')),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderCarts.instance.clearAll();
    PromoLookup.public = (_) async => const [];
    PromoLookup.used = (_, _, _) async => false;
    RewardLookup.status = (r, {freshPlan = false}) async => const RewardStatus(plan, 3);
  });
  tearDown(() => AppLanguage.instance.setForTest('en'));

  group('why an order was not taken', () {
    test('the customer reads the reason; without one the text is as before', () {
      expect(
        OrderRequests.declinedText(order('declined', reason: 'busy'), 'HFC'),
        'HFC can’t take this order: Too busy right now. Call them, or order from another restaurant.',
      );
      expect(OrderRequests.declinedText(order('declined'), 'HFC'), contains('right now. Call them'));
      expect(OrderRequests.declinedText(order('declined', reason: 'other'), 'HFC'), contains('this order right now'));
      expect(OrderAlerts.answerMessage('HFC', order('declined', reason: 'finished')).body, startsWith('A dish is finished.'));
      expect(SalesReport.statusText(order('declined', reason: 'far')), 'Declined by restaurant: Too far to deliver');
      expect(SalesReport.statusText(order('declined')), 'Declined by restaurant');
      expect(OrderRequest.fromMap('x', {'declineReason': 'closing'}).declineReason, 'closing');
    });

    testWidgets('a reason must be picked first', (t) async {
      phone(t, const Size(390, 800));
      String? answer;
      await t.pumpWidget(app(opener((c) async => answer = await showDeclineDialog(c, order('sent')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Can’t take it'));
      await t.pumpAndSettle();
      expect(answer, isNull);
      await t.tap(find.text('Too busy right now'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Can’t take it'));
      await t.pumpAndSettle();
      expect(answer, 'busy');
    });
  });

  group('codes for one use', () {
    const once = PromoCode(restaurantId: 'r1', code: 'EID20', isPercent: true, value: 20, oncePerCustomer: true);

    test('saved only when switched on, and shown in the terms', () {
      expect(once.toMap()['oncePerCustomer'], isTrue);
      expect(PromoCode.fromMap(once.toMap()).oncePerCustomer, isTrue);
      const many = PromoCode(restaurantId: 'r1', code: 'EID20', isPercent: true, value: 20);
      expect(many.toMap().containsKey('oncePerCustomer'), isFalse);
      expect(once.terms, 'Once per customer');
      expect(many.terms, isEmpty);
    });

    testWidgets('used before: said in the cart, and checked again before sending', (t) async {
      phone(t, const Size(390, 1900));
      PromoLookup.find = (_, _) async => once;
      final asked = <String?>[];
      PromoLookup.used = (_, _, phone) async {
        asked.add(phone);
        return true;
      };
      final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 2);
      await t.pumpWidget(app(opener((c) => showOrderSheet(c, restaurant(orders: null)))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Your name'), 'Ali Khan');
      await t.enterText(find.widgetWithText(TextField, 'Phone number'), '0300 1234567');
      await t.enterText(find.widgetWithText(TextField, 'Delivery address'), 'House 12, Model Town');
      await t.tap(find.text('Have a promo code?'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Promo code'), 'eid20');
      await t.tap(find.text('Apply'));
      await t.pumpAndSettle();
      expect(asked, ['0300 1234567']);
      expect(find.text(PromoBox.usedAlready), findsOneWidget);
      expect(cart.promo, isNull);
      // Put in the cart from the menu page, where no number is known.
      cart.promo = once;
      await t.pumpAndSettle();
      await t.tap(find.text('Send order on WhatsApp'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(cart.promo, isNull);
      expect(find.text('Send order on WhatsApp'), findsOneWidget); // nothing was sent
      await t.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  test('the sales report names the best, the least sold and the unsold dishes', () {
    final s = SalesReport([
      order('delivered', id: '1', lines: ['A × 8', 'a × 1', 'B × 8', 'C × 7', 'D × 6', 'E × 5', 'F × 2', 'Pizza (Large) × 1']),
      order('delivered', id: '2', lines: ['A × 1', 'F × 1']),
      order('declined', id: '3', lines: ['G × 50']),
    ]);
    expect(s.best, [('A', 10), ('B', 8), ('C', 7), ('D', 6), ('E', 5)]);
    expect(s.least, [('Pizza (Large)', 1), ('F', 3)]);
    MenuItem dish(String n) => MenuItem(itemId: n, itemName: n, price: 1);
    expect(s.notSold([dish('A'), dish('Pizza'), dish('G'), dish('Piz')]), ['G', 'Piz']);
    final csv = s.csv('HFC', DateTime.utc(2026, 12, 27), DateTime.utc(2026, 12, 27));
    expect(csv, contains('Dish,Sold\r\nA,10\r\nB,8\r\n'));
    expect(SalesReport(const []).dishes, isEmpty);
  });

  group('order for later', () {
    final now = DateTime(2026, 12, 28, 18, 10);

    test('only half hours when it is open, from 45 minutes to 20 hours ahead', () {
      final open = OrderTime.slots(now, '11:00', '23:00');
      expect(open.first, DateTime(2026, 12, 28, 19));
      expect(open.contains(DateTime(2026, 12, 28, 23)), isFalse); // closing time
      expect(open.contains(DateTime(2026, 12, 29, 11)), isTrue);
      expect(open.last, DateTime(2026, 12, 29, 14));
      expect(OrderTime.slots(now, null, null).length, 39); // timings not known
      expect(open.every((t) => OrderTime.isStillPossible(t, now)), isTrue);
      expect(OrderTime.isStillPossible(now.add(const Duration(minutes: 10)), now), isFalse);
    });

    test('written with the day', () {
      expect(OrderTime.label(DateTime(2026, 12, 28, 20, 30), now), 'Today, 8:30 PM');
      expect(OrderTime.label(DateTime(2026, 12, 29, 0, 0), now), 'Tomorrow, 12:00 AM');
      expect(OrderTime.written(DateTime(2026, 12, 29, 13), now), 'Tomorrow, 1:00 PM (29/12/2026)');
    });

    test('saved with the order, told on WhatsApp, and in its turn', () {
      final at = DateTime.now().add(const Duration(hours: 3));
      final map = OrderRequests.newRequest(
        customerUid: 'u',
        restaurantId: 'r1',
        lines: const ['A × 1'],
        itemCount: 1,
        total: 1,
        pickupCode: '4821',
        createdAt: Timestamp.now(),
        scheduledFor: at,
      );
      expect(map['scheduledFor'], Timestamp.fromDate(at));
      expect(map.containsKey('rewardCost'), isFalse);
      final back = OrderRequest.fromMap('o', {...map, 'status': 'confirmed', 'readyInMinutes': 180});
      expect(back.readyAt, at);
      final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 1);
      expect(cart.message(forLater: 'Today, 8:30 PM'), contains('*For later: Today, 8:30 PM*'));
      expect(cart.message(), isNot(contains('later')));
      final soon = order('confirmed', id: 'soon'), later = order('confirmed', id: 'later', later: at);
      final list = OrderRequests.inTab([later, soon], OrderTab.active, DateTime.now());
      expect(list.map((o) => o.id), ['soon', 'later']);
      expect(OrderTime.isDue(at, DateTime.now()), isFalse);
      expect(OrderTime.isDue(at, at.subtract(const Duration(minutes: 40))), isTrue);
      expect(OrderTime.minutesUntil(now.add(const Duration(hours: 9)), now), 180); // what the rules allow
    });

    testWidgets('picked in the cart, and taken off again', (t) async {
      phone(t, const Size(390, 800));
      DateTime? picked;
      await t.pumpWidget(
        app(
          Scaffold(
            body: StatefulBuilder(
              builder: (_, set) => OrderTimeBox(
                restaurant: restaurant(),
                time: picked,
                now: now,
                onChanged: (v) => set(() => picked = v),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Order for later'));
      await t.pumpAndSettle();
      await t.tap(find.text('Today, 8:30 PM'));
      await t.pumpAndSettle();
      expect(picked, DateTime(2026, 12, 28, 20, 30));
      expect(find.text('Today, 8:30 PM'), findsOneWidget);
      await t.tap(find.text('As soon as possible'));
      await t.pumpAndSettle();
      expect(picked, isNull);
    });
  });

  testWidgets('the restaurant replies to a review, and customers see it', (t) async {
    phone(t, const Size(390, 800));
    var list = const [
      RiderReview(4, 'Tasty but late', null, id: 'r1_u1'),
      RiderReview(5, '', null, id: 'r1_u2'),
    ];
    final saved = <(String, String)>[];
    await t.pumpWidget(
      app(
        OwnerReviewsScreen(
          restaurant: restaurant(),
          load: () async => list,
          reply: (id, text) async {
            saved.add((id, text));
            list = [RiderReview(4, 'Tasty but late', null, id: id, reply: text), list[1]];
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('★ 4.5 (2 ratings)'), findsOneWidget);
    expect(find.text('Reply'), findsOneWidget); // not for stars without words
    await t.tap(find.text('Reply'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Sorry, we were busy.');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(saved, [('r1_u1', 'Sorry, we were busy.')]);
    expect(find.byType(ReviewReply), findsOneWidget);
    expect(find.text('Change reply'), findsOneWidget);
  });

  group('reward card', () {
    test('needs an owner login; whole rupees with a limit; always something left to pay', () {
      expect(RewardPlan.of(restaurant())!.label, '20% off (up to Rs. 300)');
      expect(RewardPlan.of(restaurant(login: false)), isNull);
      expect(RewardPlan.of(restaurant(orders: null)), isNull);
      expect(plan.discountFor(999), 199);
      expect(plan.discountFor(5000), 300);
      expect(const RewardPlan(orders: 5, percent: 90).discountFor(1), 0);
      expect(RewardPlan.validate('10', '20', ''), isEmpty);
      expect(RewardPlan.validate('1', '95', '0'), RewardField.values.toSet());
    });

    test('one stamp for an order; the reward takes them off', () {
      expect(RewardCards.stampsAfter(null, 0), 1);
      expect(RewardCards.stampsAfter(9, 0), 10);
      expect(RewardCards.stampsAfter(12, 10), 2);
      expect(RewardCards.stampsAfter(null, 10), isNull);
      expect(RewardCards.stampsAfter(4, 10), isNull);
      expect(const RewardStatus(plan, 10).canUse, isTrue);
      expect(const RewardStatus(plan, 10, inUse: true).canUse, isFalse);
    });

    test('one discount per order: a code or the reward', () {
      final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 2);
      cart.promo = const PromoCode(restaurantId: 'r1', code: 'EID20', isPercent: true, value: 50);
      cart.reward = plan;
      expect(cart.promo, isNull);
      expect(cart.payable, 720);
      expect(cart.message(), contains('Reward card: Rs. 180 off'));
      cart.promo = const PromoCode(restaurantId: 'r1', code: 'EID20', isPercent: true, value: 50);
      expect(cart.reward, isNull);
      cart
        ..reward = plan
        ..clear();
      expect(cart.reward, isNull);
      final map = OrderRequests.newRequest(
        customerUid: 'u',
        restaurantId: 'r1',
        lines: const ['A × 1'],
        itemCount: 1,
        total: 720,
        pickupCode: '4821',
        createdAt: Timestamp.now(),
        discount: 180,
        rewardCost: 10,
      );
      expect((map['rewardCost'], map['discount'], map['promoCode']), (10, 180, null));
      expect(OrderRequest.fromMap('o', map).usesReward, isTrue);
    });

    test('owners may save it, and nothing else writes it', () {
      expect(OwnerAccess.ownerFields, containsAll(['rewardOrders', 'rewardPercent', 'rewardMax']));
      expect(restaurant().toMap().keys.where((k) => k.startsWith('reward')), isEmpty);
      expect(OwnerAccess.ownerUpdate(restaurant()).keys.where((k) => k.startsWith('reward')), isEmpty);
    });

    testWidgets('used in the cart when full; taken off when it can’t be used any more', (t) async {
      phone(t, const Size(390, 1900));
      RewardLookup.status = (r, {freshPlan = false}) async => RewardStatus(plan, 10, inUse: freshPlan);
      final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 2);
      await t.pumpWidget(app(opener((c) => showOrderSheet(c, restaurant()))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('🎁 Your reward is ready: 20% off (up to Rs. 300)'), findsOneWidget);
      await t.tap(find.text('Use'));
      await t.pumpAndSettle();
      expect(find.text('Reward card discount'), findsOneWidget);
      expect(find.text('Rs. 720'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Your name'), 'Ali Khan');
      await t.enterText(find.widgetWithText(TextField, 'Phone number'), '0300 1234567');
      await t.enterText(find.widgetWithText(TextField, 'Delivery address'), 'House 12, Model Town');
      await t.tap(find.text('Send order on WhatsApp'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(cart.reward, isNull);
      expect(find.text('Rs. 720'), findsNothing);
      await t.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('the owner sets it up and switches it off', (t) async {
      phone(t, const Size(390, 900));
      final saved = <RewardPlan?>[];
      final r = restaurant(orders: null, percent: null, most: null);
      Future<void> open() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          app(
            opener(
              (c) => Navigator.push(
                c,
                MaterialPageRoute<void>(
                  builder: (_) => RewardScreen(restaurant: r, save: (p) async => saved.add(p)),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
      }

      await open();
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Orders needed'), '1');
      await t.tap(find.text('Save'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Enter a number from 2 to 50'), findsOneWidget);
      expect(saved, isEmpty);
      await t.enterText(find.widgetWithText(TextField, 'Orders needed'), '5');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle(const Duration(seconds: 5));
      expect((saved.single!.orders, saved.single!.percent, saved.single!.most), (5, 20, 300));
      expect(r.rewardOrders, 5);
      await open();
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle(const Duration(seconds: 5));
      expect(saved.last, isNull);
      expect(RewardPlan.of(r), isNull);
    });
  });

  testWidgets('the new parts fit a small phone, in English and Urdu, with large text', (t) async {
    phone(t, const Size(320, 640));
    for (final (lang, dir, text) in [('en', TextDirection.ltr, 1.3), ('ur', TextDirection.rtl, 1.3)]) {
      AppLanguage.instance.setForTest(lang);
      for (final status in const [RewardStatus(plan, 3), RewardStatus(plan, 10), RewardStatus(plan, 10, inUse: true)]) {
        RewardLookup.status = (r, {freshPlan = false}) async => status;
        final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 1);
        for (final screen in [
          Scaffold(body: ListView(children: [RewardBox(restaurant: restaurant(), cart: cart)])),
          RewardScreen(restaurant: restaurant()),
          Scaffold(
            body: ListView(
              children: [OrderTimeBox(restaurant: restaurant(), time: DateTime.now(), onChanged: (_) {})],
            ),
          ),
          OwnerReviewsScreen(
            restaurant: restaurant(),
            load: () async => [RiderReview(2, 'Cold food ' * 12, DateTime.now(), id: 'a', reply: 'Sorry ' * 20)],
          ),
          opener((c) => showDeclineDialog(c, order('sent'))),
        ]) {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(app(screen, dir: dir, text: text));
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          if (find.text('open').evaluate().isNotEmpty) {
            await t.tap(find.text('open'));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull, reason: '${screen.runtimeType} $lang');
        }
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
