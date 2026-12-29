import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import '../utils/payment.dart';
import 'promo_codes.dart';
import 'reward_cards.dart';

/// One dish in a cart and how many.
class CartLine {
  const CartLine(this.item, this.quantity);

  final MenuItem item;
  final int quantity;

  double get total => item.price * quantity;
}

/// The dishes a customer picked from one restaurant's menu. Nothing is ordered or paid in the app:
/// the cart only becomes a WhatsApp message that the customer sends to the restaurant themselves.
/// Carts live in [OrderCarts] and are kept in memory while the app is open.
class OrderCart {
  OrderCart._(this.restaurantId, this._owner);

  /// Most of one dish a customer can add (stops accidental huge numbers).
  static const maxQuantity = 50;

  final String restaurantId;
  final OrderCarts _owner;

  /// Remembered so the Cart tab can show whose cart it is.
  String? restaurantName;

  PromoCode? _promo;

  /// The promo code the customer added, kept until the cart is cleared.
  PromoCode? get promo => _promo;

  set promo(PromoCode? p) {
    _promo = p;
    // One discount per order.
    if (p != null) _reward = null;
    _owner._changed();
  }

  RewardPlan? _reward;

  /// The full reward card the customer uses for this order.
  RewardPlan? get reward => _reward;

  set reward(RewardPlan? p) {
    _reward = p;
    if (p != null) _promo = null;
    _owner._changed();
  }

  /// What the promo code or the reward takes off now; 0 without one, or while the order is too small.
  double get discount => _reward?.discountFor(total) ?? _promo?.discountFor(total, DateTime.now()) ?? 0;

  /// The dishes less the discount.
  double get payable => total - discount;

  final _items = <String, MenuItem>{};
  final _quantities = <String, int>{};

  static String _dishKey(MenuItem item) => item.itemId.isNotEmpty ? item.itemId : '${item.dishName}';

  /// A large pizza and a small one are two lines.
  static String _key(MenuItem item) =>
      item.choice.isEmpty ? _dishKey(item) : '${_dishKey(item)}|${item.choice}';

  int quantity(MenuItem item) => _quantities[_key(item)] ?? 0;

  /// How many of a dish, in any size and with any extras.
  int quantityOfDish(MenuItem dish) => _items.entries.fold(
    0,
    (n, e) => _dishKey(e.value) == _dishKey(dish) ? n + (_quantities[e.key] ?? 0) : n,
  );

  /// Adds (delta > 0) or removes (delta < 0) portions of a dish; 0 removes it from the cart.
  void change(MenuItem item, int delta) => setQuantity(item, quantity(item) + delta);

  void setQuantity(MenuItem item, int quantity) {
    final k = _key(item);
    final q = math.max(0, math.min(maxQuantity, quantity));
    if (q == 0) {
      _quantities.remove(k);
      _items.remove(k);
    } else {
      _items[k] = item;
      _quantities[k] = q;
    }
    _owner._changed();
  }

  void clear() {
    _items.clear();
    _quantities.clear();
    _promo = null;
    _reward = null;
    _owner._changed();
  }

  bool get isEmpty => _quantities.isEmpty;

  /// Total number of portions, e.g. 2 karahi + 4 naan = 6.
  int get count => _quantities.values.fold(0, (n, q) => n + q);

  /// The dishes at menu prices, before any promo code.
  double get total => lines.fold(0.0, (t, l) => t + l.total);

  /// Dishes in the order they were first added.
  List<CartLine> get lines => [for (final e in _quantities.entries) CartLine(_items[e.key]!, e.value)];

  /// The WhatsApp message, for example:
  /// ```
  /// Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to order:
  ///
  /// 1. Chicken Karahi (Full) x 1 = Rs. 2,200
  /// 2. Naan x 4 = Rs. 160
  ///
  /// Total: Rs. 2,360
  /// Delivery address / note: House 12, Model Town
  ///
  /// Please confirm availability, final price and delivery time.
  /// ```
  /// [pricesEstimated] is true for sample menus: the total is marked as an estimate.
  ///
  /// [pickupCode]: the restaurant hands the food only to the rider who tells it, so nobody else
  /// can collect the order.
  String message({
    bool pricesEstimated = false,
    String? note,
    String? customerName,
    String? pickupCode,
    String? customerPhone,
    String? address,
    String? mapLink,
    String? payment,
    String? forLater,
    double? deliveryFee,
  }) {
    // With a phone or address, the note is just a note ("less spicy"); otherwise it's the old
    // "delivery address / note" line.
    final separate =
        (customerPhone ?? '').trim().isNotEmpty || (address ?? '').trim().isNotEmpty || (mapLink ?? '').isNotEmpty;
    final sb = StringBuffer(tr('Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to order:'))
      ..write('\n\n');
    var i = 1;
    for (final l in lines) {
      sb.write('${i++}. ${l.item.orderName} x ${l.quantity}');
      if (l.item.price > 0) sb.write(' = ${Formatters.pkr(l.total)}');
      sb.write('\n');
    }
    final t = total, off = discount;
    if (t > 0) {
      sb.write('\n');
      if (off > 0) {
        sb
          ..write('${trf('Subtotal: {amount}', {'amount': Formatters.pkr(t)})}\n')
          ..write(
            _reward != null
                ? '${trf('Reward card: {amount} off', {'amount': Formatters.pkr(off)})}\n'
                : '${trf('Promo code {code}: {amount} off', {'code': _promo!.code, 'amount': Formatters.pkr(off)})}\n',
          );
      }
      if (deliveryFee != null) {
        sb.write(
          '${trf('Delivery: {amount}', {'amount': deliveryFee == 0 ? tr('Free') : Formatters.pkr(deliveryFee)})}\n',
        );
      }
      sb.write(trf('Total: {total}', {'total': Formatters.pkr(t - off + (deliveryFee ?? 0))}));
      if (pricesEstimated) sb.write(' ${tr('(estimated from the app\'s sample menu)')}');
      sb.write('\n');
    }
    if (Payment.line(payment) case final line?) sb.write('$line\n');
    if ((forLater ?? '').isNotEmpty) sb.write('*${trf('For later: {time}', {'time': forLater!})}*\n');
    if (!separate && note != null && note.trim().isNotEmpty) {
      sb.write('${trf('Delivery address / note: {note}', {'note': note.trim()})}\n');
    }
    if (customerName != null && customerName.trim().isNotEmpty) {
      sb.write('${trf('Name: {name}', {'name': customerName.trim()})}\n');
    }
    if (customerPhone != null && customerPhone.trim().isNotEmpty) {
      sb.write('${trf('Phone: {phone}', {'phone': customerPhone.trim()})}\n');
    }
    if (address != null && address.trim().isNotEmpty) {
      sb.write('${trf('Delivery address: {address}', {'address': address.trim()})}\n');
    }
    if (mapLink != null && mapLink.isNotEmpty) {
      sb.write('${trf('Exact location: {link}', {'link': mapLink})}\n');
    }
    if (separate && note != null && note.trim().isNotEmpty) {
      sb.write('${trf('Note: {note}', {'note': note.trim()})}\n');
    }
    if (pickupCode != null && pickupCode.isNotEmpty) {
      sb.write(
        '${trf('Pickup code: {code} (please give the food only to the rider who tells you this code)', {'code': pickupCode})}\n',
      );
    }
    sb
      ..write('\n')
      ..write(tr('Please confirm availability, final price and delivery time.'));
    return sb.toString();
  }
}

/// Every restaurant's cart. Listeners (the menu's cart bar, the Cart tab and its badge) hear about
/// a change in any cart.
class OrderCarts extends ChangeNotifier {
  /// Separate instances are for tests; the app uses [instance].
  @visibleForTesting
  OrderCarts();

  static final instance = OrderCarts();

  final _carts = <String, OrderCart>{};

  /// The cart for a restaurant (created empty the first time).
  OrderCart forRestaurant(String restaurantId) =>
      _carts.putIfAbsent(restaurantId, () => OrderCart._(restaurantId, this));

  /// Carts that have something in them, in the order they were opened.
  List<OrderCart> get activeCarts => [
    for (final c in _carts.values)
      if (!c.isEmpty) c,
  ];

  /// All portions in all carts (the Cart tab badge).
  int get totalCount => _carts.values.fold(0, (n, c) => n + c.count);

  /// Empties every restaurant's cart (Settings → Clear all carts).
  void clearAll() {
    for (final c in _carts.values) {
      c._items.clear();
      c._quantities.clear();
      c._promo = null;
      c._reward = null;
    }
    notifyListeners();
  }

  void _changed() => notifyListeners();
}
