import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/admin_problems_screen.dart';
import 'package:foodconnect_pakistan/ui/dish_sheet.dart';
import 'package:foodconnect_pakistan/ui/menu_item_dialog.dart';
import 'package:foodconnect_pakistan/ui/order_problem.dart';
import 'package:foodconnect_pakistan/utils/formatters.dart';
import 'package:foodconnect_pakistan/utils/payment.dart';
import 'package:foodconnect_pakistan/utils/reorder.dart';
import 'package:foodconnect_pakistan/utils/rider_message.dart';
import 'package:foodconnect_pakistan/utils/validators.dart';
import 'package:material_ui/material_ui.dart';

const _small = DishOption('Small', 600), _large = DishOption('Large', 1400);
const _cheese = DishOption('Extra cheese', 150), _olives = DishOption('Olives', 80);

MenuItem _pizza({bool available = true}) => MenuItem(
  itemId: 'p',
  restaurantId: 'r1',
  itemName: 'Chicken Pizza',
  category: 'Pizza',
  price: 600,
  isAvailable: available,
  sizes: const [_small, _large],
  extras: const [_cheese, _olives],
);
MenuItem _naan() => MenuItem(itemId: 'n', restaurantId: 'r1', itemName: 'Naan', category: 'Bread', price: 40);

OrderRequest _order(String status, {String? problem, DateTime? solved, String? payment}) => OrderRequest(
  id: 'o1',
  restaurantId: 'r1',
  restaurantName: 'Test Pizza',
  lines: const ['Chicken Pizza (Large) × 1'],
  itemCount: 1,
  total: 1400,
  pickupCode: '4821',
  status: status,
  problem: problem,
  problemSolvedAt: solved,
  payment: payment,
);

void main() {
  test('a size and extras make the name and the price', () {
    final c = _pizza().chosen(size: _large, extras: {_olives, _cheese});
    expect(c.itemName, 'Chicken Pizza (Large, Extra cheese, Olives)'); // in menu order
    expect(c.price, 1630);
    expect(c.dishName, 'Chicken Pizza');
    expect(_naan().chosen().itemName, 'Naan');
    expect(Formatters.dishPrice(_pizza()), 'From Rs. 600');
    expect(Formatters.dishPrice(_naan()), 'Rs. 40');
  });

  test('sizes and extras are saved and read; dishes without them stay as they were', () {
    final back = MenuItem.fromMap('p', _pizza().toMap());
    expect(back.sizes, const [_small, _large]);
    expect(back.extras, const [_cheese, _olives]);
    expect(_naan().toMap().keys, isNot(contains('sizes')));
    // Broken entries are left out.
    final odd = MenuItem.fromMap('x', {
      'itemName': 'X',
      'sizes': [
        {'name': ' ', 'price': 5},
        'text',
        {'name': 'Big', 'price': 9},
      ],
      'extras': 'none',
    });
    expect(odd.sizes, const [DishOption('Big', 9)]);
    expect(odd.extras, isEmpty);
  });

  test('the cart keeps every size apart and counts them together on the menu', () {
    final cart = OrderCarts().forRestaurant('r1');
    final large = _pizza().chosen(size: _large), small = _pizza().chosen(size: _small, extras: [_cheese]);
    cart
      ..change(large, 2)
      ..change(small, 1)
      ..change(_naan(), 4)
      ..change(_pizza().chosen(size: _large), 1);
    expect(cart.lines.length, 3);
    expect(cart.quantity(large), 3);
    expect(cart.quantityOfDish(_pizza()), 4);
    expect(cart.quantityOfDish(_naan()), 4);
    expect(cart.total, 3 * 1400 + 750 + 160);
    final text = cart.message(customerPhone: '03001234567', payment: Payment.easypaisa);
    expect(text, contains('Chicken Pizza (Large) x 3 = Rs. 4,200'));
    expect(text, contains('Payment: Easypaisa'));
    expect(cart.message(), isNot(contains('Payment')));
  });

  test('the dish editor checks sizes and extras', () {
    final (sizes, ok) = RestaurantValidator.options([(' Small ', '600'), ('', ''), ('Large', '1,400')], sizes: true);
    expect(ok, isNull);
    expect(sizes, const [_small, _large]);
    expect(RestaurantValidator.options([('Small', '')], sizes: true).$2, OptionProblem.incomplete);
    expect(RestaurantValidator.options([('Small', '0')], sizes: true).$2, OptionProblem.incomplete);
    expect(RestaurantValidator.options([('', '50')], sizes: false).$2, OptionProblem.incomplete);
    expect(RestaurantValidator.options([('A', '5'), ('a', '6')], sizes: false).$2, OptionProblem.repeated);
    // An extra may be free, and a comma can't be part of a name.
    expect(RestaurantValidator.options([('No, onions', '')], sizes: false).$1, const [DishOption('No onions', 0)]);
  });

  group('order again', () {
    final menu = [_naan(), _pizza(), MenuItem(itemId: 'k', itemName: 'Chicken Karahi (Full)', price: 2200)];

    test('finds dishes, sizes and extras at today’s prices', () {
      final r = Reorder.match([
        'Naan x 4', // My orders
        'Chicken Pizza (Large, Olives) × 2', // the order card
        'chicken karahi (full) × 1',
      ], menu);
      expect(r.missing, isEmpty);
      expect([for (final (i, n) in r.found) '${i.itemName} $n ${i.price}'], [
        'Naan 4 40.0',
        'Chicken Pizza (Large, Olives) 2 1480.0',
        'Chicken Karahi (Full) 1 2200.0',
      ]);
    });

    test('names what can’t be ordered now', () {
      final r = Reorder.match([
        'Chicken Pizza × 1', // it has sizes now
        'Chicken Pizza (Family) × 1',
        'Chicken Pizza (Large, Mushrooms) × 1',
        'Raita × 2',
        'Naan × 1',
      ], menu);
      expect(r.missing, ['Chicken Pizza', 'Chicken Pizza (Family)', 'Chicken Pizza (Large, Mushrooms)', 'Raita']);
      expect(r.found.single.$1.itemName, 'Naan');
      final off = [_pizza(available: false)];
      expect(Reorder.match(['Chicken Pizza (Small) × 1'], off).found, isEmpty);
      expect(Reorder.match(['Chicken Pizza (Small) × 1'], off, anyDish: true).found.length, 1);
    });
  });

  test('payment is saved with the order and told to the rider', () {
    final doc = OrderRequests.newRequest(
      customerUid: 'u',
      restaurantId: 'r1',
      lines: const ['Naan × 1'],
      itemCount: 1,
      total: 40,
      pickupCode: '4821',
      createdAt: 0,
      payment: Payment.cash,
    );
    expect(doc['payment'], 'cash');
    final o = _order(OrderRequests.statusReady, payment: Payment.jazzcash);
    expect(RiderMessage.build(o, Restaurant(restaurantId: 'r1'), ready: true), contains('Payment: JazzCash'));
    expect(Payment.line(null), isNull);
    expect(Payment.line('gold'), isNull);
  });

  test('a problem can be reported once, after the restaurant accepted', () {
    expect(OrderRequests.canReportProblem(_order(OrderRequests.statusSent)), isFalse);
    expect(OrderRequests.canReportProblem(_order(OrderRequests.statusDeclined)), isFalse);
    expect(OrderRequests.canReportProblem(_order(OrderRequests.statusConfirmed)), isTrue);
    expect(OrderRequests.canReportProblem(_order(OrderRequests.statusDelivered)), isTrue);
    expect(OrderRequests.canReportProblem(_order(OrderRequests.statusDelivered, problem: 'late')), isFalse);
    final solved = _order(OrderRequests.statusDelivered, problem: 'late', solved: DateTime(2026));
    final open = _order(OrderRequests.statusDelivered, problem: 'other');
    expect(solved.hasOpenProblem, isFalse);
    expect(OrderRequests.openFirst([solved, open]), [open, solved]);
  });

  Future<void> pump(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(390, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  }

  testWidgets('a size must be chosen before adding to the cart', (t) async {
    final cart = OrderCarts().forRestaurant('r1');
    await pump(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showDishSheet(
            context,
            restaurant: Restaurant(restaurantId: 'r1', whatsappNumber: '03001234567'),
            item: _pizza(),
            menu: [_pizza(), _naan()],
            cart: cart,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('From Rs. 600'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Choose a size'));
    expect(cart.isEmpty, isTrue);
    await t.ensureVisible(find.text('Large'));
    await t.tap(find.text('Large'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Extra cheese'));
    await t.tap(find.text('Extra cheese'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add to cart · Rs. 1,550'));
    await t.pumpAndSettle();
    expect(cart.lines.single.item.itemName, 'Chicken Pizza (Large, Extra cheese)');
  });

  testWidgets('the dish editor saves sizes, and the lowest becomes the price', (t) async {
    MenuItem? saved;
    await pump(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => saved = await showMenuItemDialog(context, existing: _naan()),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    for (final (name, price) in [('Large', '90'), ('Small', '50')]) {
      await t.ensureVisible(find.text('Add a size'));
      await t.tap(find.text('Add a size'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Name').last, name);
      await t.enterText(find.widgetWithText(TextField, 'Rs.').last, price);
    }
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(saved?.price, 50);
    expect(saved?.sizes.map((s) => s.name), ['Large', 'Small']);
  });

  testWidgets('the restaurant sees the problem and can mark it solved', (t) async {
    var tapped = false;
    await pump(
      t,
      OrderProblemBox(_order(OrderRequests.statusDelivered, problem: 'missing_item'), onSolve: () => tapped = true),
    );
    expect(find.textContaining('Missing item'), findsOneWidget);
    await t.tap(find.text('Mark as solved'));
    expect(tapped, isTrue);
  });

  testWidgets('the customer picks a reason before sending', (t) async {
    await pump(t, OrderProblemLine(_order(OrderRequests.statusDelivered)));
    await t.tap(find.text('Report a problem'));
    await t.pumpAndSettle();
    await t.tap(find.text('Send'));
    await t.pumpAndSettle();
    expect(find.text('Choose what went wrong'), findsOneWidget);
    await t.tap(find.text('Something else'));
    await t.pumpAndSettle();
    await t.tap(find.text('Send'));
    await t.pumpAndSettle();
    expect(find.text('Write what went wrong'), findsOneWidget);
  });

  testWidgets('the new parts fit a small phone in Urdu with large text', (t) async {
    AppLanguage.instance.setForTest('ur');
    addTearDown(() => AppLanguage.instance.setForTest('en'));
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final r = Restaurant(restaurantId: 'r1', restaurantName: 'Test Pizza', whatsappNumber: '03001234567');
    Widget app(Widget body) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: Scaffold(body: body),
    );
    Future<void> open(void Function(BuildContext) go) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(Builder(builder: (c) => TextButton(onPressed: () => go(c), child: const Text('open')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    final cart = OrderCarts().forRestaurant('r1');
    await open((c) => showDishSheet(c, restaurant: r, item: _pizza(), menu: [_pizza()], cart: cart));
    await open((c) => showMenuItemDialog(c, existing: _pizza()));
    await open((c) => showReportProblem(c, _order(OrderRequests.statusReady)));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      app(ListView(children: [ReportedOrderCard(order: _order('ready', problem: 'wrong_item'), onSolve: () {})])),
    );
    expect(t.takeException(), isNull);
  });
}
