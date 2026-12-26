import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../repositories/order_requests.dart';
import '../utils/formatters.dart';
import 'app_notifications.dart';
import 'owner_push.dart';

/// Tells a rider that a restaurant picked them: where to collect, where to deliver and what it is.
/// Kept behind the Home bell; also a phone notification when the app isn't on the screen (on it,
/// the order pops up instead: see RiderOrders).
class RiderAlerts {
  RiderAlerts._();

  /// A delivery notification's target: this and the order id.
  static const target = 'delivery:';

  static const _kKnown = 'rider_alerts.known';
  static const maxKnown = 100;
  static const _maxAddress = 150;

  /// One at a time, so an order arriving twice at once is still announced once.
  static Future<void> _last = Future.value();

  /// Announces the [orders] that weren't yet. [phone]: the app isn't on the screen.
  static Future<void> announce(Iterable<OrderRequest> orders, {required bool phone}) => _last = _last
      .then((_) => _announce(orders.toList(), phone))
      .catchError((Object e) => debugPrint('Rider alert: $e'));

  static Future<void> _announce(List<OrderRequest> orders, bool phone) async {
    if (orders.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    final known = p.getStringList(_kKnown) ?? const [];
    final fresh = [
      for (final o in orders)
        if (o.id.isNotEmpty && !known.contains(o.id)) o,
    ];
    if (fresh.isEmpty) return;
    await p.setStringList(_kKnown, [for (final o in fresh) o.id, ...known].take(maxKnown).toList());
    for (final o in fresh) {
      final m = message(o);
      // The alert server rings a registered phone by itself.
      await AppNotifications.instance.postDelivery(m.title, m.body, o.id, phone: phone && !RiderPush.isRegistered);
    }
  }

  /// The order is in the popup now: keep it in the list; the phone's notification isn't needed any more.
  static Future<void> shown(OrderRequest o) async {
    await announce([o], phone: false);
    await AppNotifications.instance.cancelDelivery(o.id);
  }

  /// They can't take it: if the restaurant picks them for it again, that's news again.
  static Future<void> declined(String orderId) => _last = _last
      .then((_) async {
        final p = await SharedPreferences.getInstance();
        await p.setStringList(_kKnown, [...?p.getStringList(_kKnown)]..remove(orderId));
      })
      .catchError((Object e) => debugPrint('Rider alert: $e'));

  @visibleForTesting
  static void resetForTest() => _last = Future.value();

  static ({String title, String body}) message(OrderRequest o) {
    final address = shorten(o.deliveryAddress ?? '');
    return (
      title: trf('🛵 New delivery from {restaurant}', {'restaurant': o.restaurantName}),
      body: [
        trf('Order {code} · {items} · {total}', {
          'code': o.pickupCode ?? '',
          'items': trn(o.itemCount, '1 item', '{n} items'),
          'total': Formatters.pkr(o.total),
        }),
        if (address.isNotEmpty) '📍 $address',
        if (o.pin != null) tr('📌 Exact location shared'),
        if (!o.isDelivery) tr('📍 No address given. Ask the restaurant or call the customer.'),
        ...o.lines,
        o.isReady ? tr('✅ Ready to collect now') : tr('⏳ Being prepared'),
        tr('Tap to answer.'),
      ].join('\n'),
    );
  }

  static String shorten(String address) {
    final one = address.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length <= _maxAddress ? one : '${one.substring(0, _maxAddress - 1).trim()}…';
  }

  /// The order a notification's target names, or null when it isn't about a delivery.
  static String? orderOf(String? t) => t != null && t.startsWith(target) ? t.substring(target.length) : null;
}
