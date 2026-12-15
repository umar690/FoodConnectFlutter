import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/last_order.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/ui/cart_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final karahi = MenuItem(itemId: 'k', itemName: 'Chicken Karahi (Full)', price: 2200);
  final naan = MenuItem(itemId: 'n', itemName: 'Naan', price: 40);
  final raita = MenuItem(itemId: 'r', itemName: 'Raita');

  group('OrderCart', () {
    test('counts portions and totals, in the order dishes were added', () {
      final carts = OrderCarts();
      final cart = carts.forRestaurant('r1');
      cart.change(karahi, 1);
      cart.change(naan, 4);
      expect(cart.count, 5);
      expect(cart.total, 2360);
      expect(cart.lines.map((l) => l.item.itemName), ['Chicken Karahi (Full)', 'Naan']);
      expect(cart.lines[1].total, 160);
    });

    test('quantity is clamped and 0 removes the dish', () {
      final cart = OrderCarts().forRestaurant('r1');
      cart.setQuantity(naan, 500);
      expect(cart.quantity(naan), OrderCart.maxQuantity);
      cart.change(naan, -OrderCart.maxQuantity);
      expect(cart.quantity(naan), 0);
      expect(cart.isEmpty, isTrue);
      cart.change(naan, -1);
      expect(cart.quantity(naan), 0);
    });

    test('one cart per restaurant; active carts, total count, clear all and listeners', () {
      final carts = OrderCarts();
      var notified = 0;
      carts.addListener(() => notified++);
      expect(identical(carts.forRestaurant('a'), carts.forRestaurant('a')), isTrue);
      carts.forRestaurant('a').change(karahi, 2);
      carts.forRestaurant('b');
      carts.forRestaurant('c').change(naan, 3);
      expect(carts.activeCarts.map((c) => c.restaurantId), ['a', 'c']);
      expect(carts.totalCount, 5);
      expect(notified, 2);
      carts.clearAll();
      expect(carts.totalCount, 0);
      expect(carts.activeCarts, isEmpty);
      expect(notified, 3);
    });

    test('WhatsApp message matches the Java format', () {
      final cart = OrderCarts().forRestaurant('r1')
        ..change(karahi, 1)
        ..change(naan, 4);
      expect(
        cart.message(note: '  House 12, Model Town '),
        'Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to order:\n\n'
        '1. Chicken Karahi (Full) x 1 = Rs. 2,200\n'
        '2. Naan x 4 = Rs. 160\n'
        '\nTotal: Rs. 2,360\n'
        'Delivery address / note: House 12, Model Town\n'
        '\nPlease confirm availability, final price and delivery time.',
      );
    });

    test('message marks estimates, skips unknown prices, blank notes, and adds the name', () {
      final cart = OrderCarts().forRestaurant('r1')
        ..change(raita, 2)
        ..change(naan, 1);
      expect(
        cart.message(pricesEstimated: true, note: '   ', customerName: ' Ali '),
        'Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to order:\n\n'
        '1. Raita x 2\n'
        '2. Naan x 1 = Rs. 40\n'
        "\nTotal: Rs. 40 (estimated from the app's sample menu)\n"
        'Name: Ali\n'
        '\nPlease confirm availability, final price and delivery time.',
      );
    });

    test('message without any prices has no total', () {
      final cart = OrderCarts().forRestaurant('r1')..change(raita, 1);
      expect(cart.message(), contains('1. Raita x 1\n\nPlease confirm'));
      expect(cart.message(), isNot(contains('Total')));
    });

    test('message adds the pickup code', () {
      final cart = OrderCarts().forRestaurant('r1')..change(raita, 1);
      expect(
          cart.message(customerName: 'Ali', pickupCode: '4821'),
          contains('Name: Ali\nPickup code: 4821 (please give the food only to the rider who tells you this code)\n'
              '\nPlease confirm'));
      expect(cart.message(), isNot(contains('Pickup code')));
      expect(LastOrder.pickupLineFor('Tandoori House', '4821'),
          '\n\nMy order from Tandoori House: pickup code 4821 '
          '(the restaurant gives the food only to the rider who tells this code).');
    });

    test('cart row summary', () {
      expect(cartSummary(1, 2200), '1 item · Rs. 2,200');
      expect(cartSummary(6, 2360), '6 items · Rs. 2,360');
    });
  });

  group('LastOrder', () {
    final sent = DateTime(2026, 12, 14, 13, 0);

    test('shows for a day, not when dismissed or from the future', () {
      expect(LastOrder.isShowable(sent, false, sent), isTrue);
      expect(LastOrder.isShowable(sent, false, sent.add(const Duration(hours: 23, minutes: 59))), isTrue);
      expect(LastOrder.isShowable(sent, false, sent.add(const Duration(hours: 24))), isFalse);
      expect(LastOrder.isShowable(sent, true, sent), isFalse);
      expect(LastOrder.isShowable(sent, false, sent.subtract(const Duration(seconds: 30))), isTrue);
      expect(LastOrder.isShowable(sent, false, sent.subtract(const Duration(minutes: 2))), isFalse);
      expect(LastOrder.isShowable(DateTime.fromMillisecondsSinceEpoch(0), false, sent), isFalse);
    });

    test('minutes ago and when text', () {
      expect(LastOrder.minutesAgo(sent, sent.subtract(const Duration(minutes: 1))), 0);
      expect(LastOrder.minutesAgo(sent, sent.add(const Duration(seconds: 150))), 2);
      expect(LastOrder.whenText(sent, sent.add(const Duration(seconds: 59)), '1:00 PM'), 'sent just now');
      expect(LastOrder.whenText(sent, sent.add(const Duration(minutes: 5)), '1:00 PM'), 'sent 5 min ago');
      expect(LastOrder.whenText(sent, sent.add(const Duration(minutes: 60)), '1:00 PM'), 'sent at 1:00 PM');
    });

    test('ask message', () {
      expect(
        LastOrder.askMessage('1:00 PM'),
        'Assalam-o-Alaikum, I sent an order on City Food Cart at 1:00 PM. '
        'Could you please confirm it and tell me the delivery time?',
      );
    });

    test('save, show on Home, dismiss', () async {
      SharedPreferences.setMockInitialValues({});
      final cart = OrderCarts().forRestaurant('r1')
        ..change(karahi, 1)
        ..change(naan, 4);
      await LastOrder.instance.save(
        restaurantId: 'r1',
        restaurantName: 'Lahori Karahi',
        whatsapp: '03001234567',
        cartLines: cart.lines,
        total: cart.total,
        now: sent,
      );
      final o = LastOrder.instance.current(sent.add(const Duration(minutes: 5)))!;
      expect(o.lines, ['Chicken Karahi (Full) × 1', 'Naan × 4']);
      expect(o.itemCount, 5);
      expect(
        LastOrder.metaText(o, sent.add(const Duration(minutes: 5)), '1:00 PM'),
        '5 items · Rs. 2,360 · sent 5 min ago',
      );
      expect(LastOrder.instance.current(sent.add(const Duration(days: 1))), isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('last_order.restaurantId'), 'r1');
      expect(prefs.getString('last_order.phone'), isNull);

      await LastOrder.instance.dismiss();
      expect(LastOrder.instance.current(sent), isNull);
      expect(prefs.getBool('last_order.dismissed'), isTrue);
    });
  });
}
