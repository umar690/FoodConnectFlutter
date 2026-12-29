import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/repositories/customer_reports.dart';
import 'package:foodconnect_pakistan/repositories/data_repository.dart';
import 'package:foodconnect_pakistan/repositories/delivery_codes.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/admin_customers_screen.dart';
import 'package:foodconnect_pakistan/ui/deal_editor.dart';
import 'package:foodconnect_pakistan/ui/delivery_code.dart';
import 'package:foodconnect_pakistan/ui/menu_item_dialog.dart';
import 'package:foodconnect_pakistan/ui/my_deliveries_screen.dart';
import 'package:foodconnect_pakistan/ui/owner_dashboard.dart';
import 'package:foodconnect_pakistan/ui/receipt_screen.dart';
import 'package:foodconnect_pakistan/utils/delivery_fees.dart';
import 'package:foodconnect_pakistan/utils/receipt.dart';
import 'package:foodconnect_pakistan/utils/reorder.dart';
import 'package:foodconnect_pakistan/utils/sales_report.dart';
import 'package:material_ui/material_ui.dart';

OrderRequest order({
  String id = 'o1',
  String status = 'ready',
  bool needsCode = true,
  double? fee = 80,
  List<double> prices = const [1500, 60],
  double discount = 0,
  String? address = 'House 5',
}) => OrderRequest(
  id: id,
  status: status,
  restaurantId: 'k',
  restaurantName: 'Karahi House',
  customerUid: 'u1',
  pickupCode: '4821',
  lines: const ['Karahi × 2', 'Naan × 3'],
  total: 1560 - discount,
  discount: discount,
  promoCode: discount > 0 ? 'EID' : null,
  customerName: 'Sana',
  customerPhone: '+923004445566',
  deliveryAddress: address,
  riderId: 'r1',
  riderName: 'Ali',
  riderAcceptedId: 'r1',
  riderPickedUpId: 'r1',
  createdAt: DateTime.utc(2026, 12, 28, 10),
  deliveryFee: fee,
  linePrices: prices,
  needsCode: needsCode,
);

Restaurant far({List<DeliveryTier> tiers = const [DeliveryTier(3, 50), DeliveryTier(6, 100)], double? charge}) =>
    Restaurant(
      restaurantId: 'k',
      restaurantName: 'Karahi House',
      deliveryAvailable: true,
      deliveryCharges: charge,
      deliveryTiers: tiers,
      latitude: 29.69,
      longitude: 72.55,
    );

CustomerReport report(String id, {String uid = 'u1', String? phone, String restaurant = 'k'}) => CustomerReport(
  id: id,
  restaurantId: restaurant,
  restaurantName: 'Karahi House',
  uid: uid,
  phone: phone,
  name: 'Sana',
  reason: 'fake',
  total: 500,
);

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('Delivery code', () {
    test('has four digits and is never the pickup code', () {
      for (var i = 0; i < 300; i++) {
        final code = DeliveryCodes.newCode('4821');
        expect(DeliveryCodes.isValid(code), isTrue);
        expect(code, isNot('4821'));
      }
      expect(DeliveryCodes.isValid('0123'), isFalse);
      expect(DeliveryCodes.isValid('123'), isFalse);
    });

    test('the code is not in the order the restaurant and rider can read', () {
      final m = OrderRequests.newRequest(
        restaurantId: 'k',
        restaurantName: 'Karahi House',
        customerUid: 'u1',
        lines: const ['Karahi × 2'],
        itemCount: 2,
        total: 1500,
        pickupCode: '4821',
        day: '20261228',
        createdAt: 0,
        deliveryFee: 80,
        linePrices: const [1500],
        needsCode: true,
      );
      expect(m['needsCode'], isTrue);
      expect(m.containsKey('deliveryCode'), isFalse);
      expect(m['deliveryFee'], 80);
      expect(m['linePrices'], [1500]);
    });

    testWidgets('the customer sees it', (t) async {
      await t.pumpWidget(app(DeliveryCodeBox('o1', load: (_) async => '7315')));
      await t.pumpAndSettle();
      expect(find.text('7  3  1  5'), findsOneWidget);
      await t.pumpWidget(app(DeliveryCodeBox('o2', key: UniqueKey(), load: (_) async => null)));
      await t.pumpAndSettle();
      expect(find.text('Your delivery code'), findsNothing);
    });

    testWidgets('the rider types it: a wrong one is refused, the right one ends the delivery', (t) async {
      final typed = <String>[];
      await t.pumpWidget(
        app(
          DeliveryList(
            orders: [order()],
            restaurant: (_) async => Restaurant(restaurantId: 'k', restaurantName: 'Karahi House'),
            deliver: (o, r, code) async {
              typed.add(code);
              return code == '7315';
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final button = find.widgetWithText(FilledButton, 'Delivered');
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('The code has 4 digits'), findsOneWidget);
      expect(typed, isEmpty);
      await t.enterText(find.byType(TextField), '1111');
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.textContaining('isn’t the right code'), findsOneWidget);
      await t.enterText(find.byType(TextField), '7315');
      await t.tap(button);
      await t.pumpAndSettle();
      expect(typed, ['1111', '7315']);
      expect(find.textContaining('isn’t the right code'), findsNothing);
    });

    testWidgets('an order without a code keeps the old way', (t) async {
      await t.pumpWidget(app(DeliveryList(orders: [order(needsCode: false)], restaurant: (_) async => null)));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('tell the restaurant'), findsOneWidget);
    });

    testWidgets('the restaurant can type it or leave it empty', (t) async {
      String? got = 'none';
      Future<void> open(bool ask) async {
        await t.pumpWidget(
          app(
            Builder(
              builder: (c) => TextButton(
                onPressed: () async => got = await showDeliveredDialog(c, order: '4821', askCode: ask),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
      }

      await open(true);
      await t.enterText(find.byType(TextField), '12');
      await t.tap(find.text('Mark delivered'));
      await t.pumpAndSettle();
      expect(find.text('The code has 4 digits'), findsOneWidget);
      await t.enterText(find.byType(TextField), '');
      await t.tap(find.text('Mark delivered'));
      await t.pumpAndSettle();
      expect(got, '');
      await open(false);
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(got, isNull);
    });
  });

  group('Orders not taken', () {
    test('end the order, count as cancelled and not as a sale', () {
      final o = OrderRequest.fromMap('a', {
        'status': 'not_taken',
        'notTakenReason': 'refused',
        'total': 700,
        'lines': ['Tea × 1'],
      });
      expect(o.isNotTaken, isTrue);
      expect(OrderRequests.isFinished(o.status), isTrue);
      expect(OrderRequests.tabOf(o, DateTime.now()), OrderTab.done);
      final s = SalesReport([o, order(status: 'delivered')]);
      expect(s.sales, 1560);
      expect(s.cancelled, [o]);
      expect((s.notTaken, s.byCustomer, s.byRestaurant), (1, 0, 0));
      expect(SalesReport.statusText(o), 'Not taken: Customer refused it');
      expect(OrderAlerts.answerMessage('HFC', o).title, 'HFC says you didn’t take your order');
      expect(Receipt.canShow(o), isFalse);
    });

    test('the report has the customer of that order', () {
      final m = CustomerReports.newReport(order(), 'fake', 0);
      expect(m['uid'], 'u1');
      expect(m['phone'], '+923004445566');
      expect(m['total'], 1560);
      expect(m.keys, everyElement(isNot('deliveryAddress')));
    });

    test('the same phone or login is one customer, most reports first', () {
      final list = CustomerReports.byCustomer([
        report('1', uid: 'x', phone: '+92300'),
        report('2', uid: 'a', phone: '+92301'),
        report('3', uid: 'b', phone: '+92302'),
        report('4', uid: 'b', phone: '+92301', restaurant: 'other'),
      ]);
      expect(list.length, 2);
      expect(list.first.reports.map((r) => r.id), unorderedEquals(['2', '3', '4']));
      expect(list.first.keys, {'a', 'b', '+92301', '+92302'});
      expect(list.first.restaurants, 2);
    });

    test('the restaurant is warned about its own earlier reports only', () {
      final o = order();
      expect(CustomerReports.about(o, [report('o1')]), 0);
      expect(CustomerReports.about(o, [report('o0'), report('o9', uid: 'z', phone: '+923004445566')]), 2);
      expect(CustomerReports.about(o, [report('o0', uid: 'z', phone: '+92399')]), 0);
    });

    testWidgets('the restaurant picks a reason first', (t) async {
      String? got;
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () async => got = await showNotTakenDialog(c, order()),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.text('End order'));
      await t.pumpAndSettle();
      expect(got, isNull);
      await t.tap(find.text('No answer, nobody there'));
      await t.pumpAndSettle();
      await t.tap(find.text('End order'));
      await t.pumpAndSettle();
      expect(got, 'no_answer');
    });

    testWidgets('the administrator sees who is blocked', (t) async {
      t.view.physicalSize = const Size(1200, 3000);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: AdminCustomersScreen(
            load: () async => ([report('1', phone: '+92300'), report('2', uid: 'b', phone: '+92301')], {'b', '+92399'}),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Block'), findsOneWidget);
      expect(find.text('Blocked'), findsOneWidget);
      expect(find.text('Unblock'), findsNWidgets(2));
      expect(find.text('+92399'), findsOneWidget);
      await t.tap(find.text('Block'));
      await t.pumpAndSettle();
      expect(find.textContaining('call it first'), findsOneWidget);
    });
  });

  group('Deals', () {
    final burger = MenuItem(itemId: 'b', itemName: 'Burger', category: 'Burgers', price: 400);
    final fries = MenuItem(itemId: 'f', itemName: 'Fries', category: 'Sides', price: 250);
    MenuItem deal() => MenuItem(
      itemId: 'd',
      itemName: 'Family Deal',
      category: 'Deals',
      price: 999,
      oldPrice: 1050,
      dealItems: const [DealItem('Burger', 2), DealItem('Fries', 1)],
    );

    test('are saved and read back', () {
      final d = MenuItem.fromMap('d', deal().toMap());
      expect(d.isDeal, isTrue);
      expect(d.dealText, '2 Burger, 1 Fries');
      expect(d.saving, 51);
      expect(burger.toMap().containsKey('dealItems'), isFalse);
      expect(burger.toMap().containsKey('oldPrice'), isFalse);
    });

    test('an old price that isn’t higher, or on a dish with sizes, shows nothing', () {
      expect(MenuItem(itemName: 'Tea', price: 50, oldPrice: 50).saving, 0);
      expect(
        MenuItem(itemName: 'Pizza', price: 500, oldPrice: 900, sizes: const [DishOption('Small', 500)]).saving,
        0,
      );
    });

    test('come first on the menu', () {
      expect(MenuRepository.groupByCategory([burger, fries, deal()]).keys, ['Deals', 'Burgers', 'Sides']);
    });

    test('the kitchen reads what is in it, and "Order again" finds it', () {
      final cart = OrderCarts().forRestaurant('r')..change(deal(), 2);
      expect(cart.message(), contains('Family Deal (2 Burger, 1 Fries) x 2'));
      final again = Reorder.match(['Family Deal (2 Burger, 1 Fries) × 2'], [burger, deal()]);
      expect(again.missing, isEmpty);
      expect(again.found.single.$1.itemId, 'd');
      expect(again.found.single.$2, 2);
      final changed = deal()..dealItems = const [DealItem('Burger', 1)];
      expect(Reorder.match(['Family Deal (2 Burger, 1 Fries) × 2'], [changed]).found, isEmpty);
    });

    testWidgets('are made from the menu', (t) async {
      t.view.physicalSize = const Size(1200, 3000);
      addTearDown(t.view.reset);
      MenuItemEdit? got;
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () async => got = await showDealEditor(c, menu: [burger, fries, deal()]),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Family Deal'), findsNothing);
      Finder add(String dish) => find.descendant(
        of: find.ancestor(of: find.text(dish), matching: find.byType(Row)).first,
        matching: find.byIcon(Icons.add),
      );
      await t.tap(find.text('Save deal'));
      await t.pumpAndSettle();
      expect(find.text('Pick at least 2 dishes'), findsOneWidget);
      await t.tap(add('Burger'));
      await t.pumpAndSettle();
      await t.tap(add('Burger'));
      await t.pumpAndSettle();
      await t.tap(add('Fries'));
      await t.pumpAndSettle();
      expect(find.textContaining('Separately they cost'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Deal name, like “Family Deal”'), 'Big Deal');
      await t.enterText(find.widgetWithText(TextField, 'Deal price (Rs.)'), '1050');
      await t.tap(find.text('Save deal'));
      await t.pumpAndSettle();
      expect(find.textContaining('Must be less than'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Deal price (Rs.)'), '999');
      await t.tap(find.text('Save deal'));
      await t.pumpAndSettle();
      final d = got!.item;
      expect((d.itemName, d.category, d.price, d.oldPrice, d.dealText), (
        'Big Deal',
        'Deals',
        999,
        1050,
        '2 Burger, 1 Fries',
      ));
    });
  });

  group('Delivery charges by distance', () {
    // About 0.009 degrees of latitude is one kilometre.
    (double, double) north(double km) => (29.69 + km * 0.008993, 72.55);

    test('the nearest matching distance counts', () {
      final r = far();
      expect(DeliveryFees.feeFor(r, north(1)), 50);
      expect(DeliveryFees.feeFor(r, north(4)), 100);
      expect(DeliveryFees.feeFor(r, north(8)), isNull);
      expect(DeliveryFees.tooFar(r, north(8)), isTrue);
      expect(DeliveryFees.tooFar(r, north(4)), isFalse);
    });

    test('without a shared place the charge isn’t known and nobody is refused', () {
      expect(DeliveryFees.feeFor(far(), null), isNull);
      expect(DeliveryFees.tooFar(far(), null), isFalse);
      expect(DeliveryFees.amount(far()), 'Rs. 50 – Rs. 100');
    });

    test('one charge stays as before', () {
      final r = far(tiers: const [], charge: 70);
      expect(DeliveryFees.feeFor(r, null), 70);
      expect(DeliveryFees.amount(r), 'Rs. 70');
      expect(DeliveryFees.tooFar(r, north(40)), isFalse);
      expect(DeliveryFees.isFree(far(tiers: const [], charge: 0)), isTrue);
      expect(DeliveryFees.amount(far(tiers: const [])), isNull);
      expect(DeliveryFees.amount(Restaurant(deliveryAvailable: false, deliveryCharges: 70)), isNull);
    });

    test('the owner’s table is checked and sorted', () {
      expect(DeliveryFees.parse([('6', '100'), ('3', '50'), ('', '')]), const [
        DeliveryTier(3, 50),
        DeliveryTier(6, 100),
      ]);
      expect(DeliveryFees.parse([('3', '')]), isNull);
      expect(DeliveryFees.parse([('3', '50'), ('3.0', '60')]), isNull);
      expect(DeliveryFees.parse([('60', '50')]), isNull);
      expect(DeliveryFees.parse([('3', '6000')]), isNull);
    });

    test('is saved with the restaurant and read back', () {
      final saved = Restaurant.fromMap('k', {
        'deliveryTiers': [
          {'km': 6, 'fee': 100},
          {'km': 0, 'fee': 10},
          {'km': 3, 'fee': 50},
          'nonsense',
        ],
      });
      expect(saved.deliveryTiers, const [DeliveryTier(3, 50), DeliveryTier(6, 100)]);
    });

    test('the WhatsApp message has the delivery and the full total', () {
      final cart = OrderCarts().forRestaurant('r')..change(MenuItem(itemId: 'b', itemName: 'Burger', price: 400), 2);
      final m = cart.message(deliveryFee: 80);
      expect(m, contains('Delivery: Rs. 80'));
      expect(m, contains('Total: Rs. 880'));
      expect(cart.message(), isNot(contains('Delivery:')));
    });
  });

  group('Receipt', () {
    test('adds up', () {
      final r = Receipt.of(order(discount: 100));
      expect(r.lines, [('Karahi × 2', 1500.0), ('Naan × 3', 60.0)]);
      expect((r.subtotal, r.discount, r.deliveryFee, r.total), (1560, 100, 80, 1540));
      expect(r.discountName, 'EID');
      expect(r.fileName, 'City-Food-Cart-Karahi-House-4821.png');
    });

    test('an older order shows its dishes without prices', () {
      final r = Receipt.of(order(prices: const [], fee: null));
      expect(r.lines, [('Karahi × 2', null), ('Naan × 3', null)]);
      expect(r.total, 1560);
      expect(r.deliveryFee, isNull);
    });

    test('the rider and restaurant see what to collect', () {
      expect(Receipt.totalLine(order()), 'Total: Rs. 1,640 (with delivery Rs. 80)');
      expect(Receipt.totalLine(order(fee: null)), 'Total: Rs. 1,560');
    });

    testWidgets('fits, also with large text on the phone', (t) async {
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.6)),
          child: MaterialApp(home: ReceiptScreen(Receipt.of(order(discount: 100)))),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Rs. 1,540'), findsOneWidget);
      expect(find.text('Share receipt'), findsOneWidget);
    });
  });
}
