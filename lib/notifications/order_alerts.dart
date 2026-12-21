import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/last_order.dart';
import '../repositories/order_requests.dart';
import '../repositories/owner_repository.dart';
import '../utils/formatters.dart';
import 'app_notifications.dart';

/// Orders confirmed in the app: tells the customer the restaurant's answer (if it wasn't seen on
/// the Home order card yet), and tells a signed-in restaurant owner about new orders. Runs with
/// [UpdateChecks] (app start and return, at most every 15 minutes); while the app is open the
/// order card and the owner's "New orders" follow changes live.
class OrderAlerts {
  OrderAlerts._();

  /// Target of a "new order" notification: the owner screen.
  static const targetOwner = 'owner';

  /// Most "new order" notifications at once; more become one summary (as on Android).
  static const maxEach = 2;

  static const _kKnown = 'order_alerts.owner_known';
  static const maxKnown = 300;

  static Future<void> check() => Future.wait([_checkAnswer(), _checkOwner()]);

  /// The restaurant's answer was seen (order card) or announced: no "did they confirm?"
  /// reminder and no second notification for it.
  static Future<void> answerSeen(String status) async {
    if (LastOrder.instance.notifiedStatus == status) return;
    await LastOrder.instance.setNotifiedStatus(status);
    await AppNotifications.instance.cancelOrderReminder();
  }

  static Future<void> _checkAnswer() async {
    try {
      final last = LastOrder.instance;
      await last.load();
      final o = last.recent(DateTime.now());
      final id = last.requestId;
      if (o == null || id == null || last.notifiedStatus.isNotEmpty) return;
      final r = await OrderRequests.get(id);
      if (r == null || r.isWaiting) return;
      await answerSeen(r.status);
      final n = AppNotifications.instance;
      await n.load();
      if (!n.isEnabled(AppNotifications.typeOrder)) return;
      final m = answerMessage(o.restaurantName, r);
      await n.post(AppNotifications.typeOrder, m.title, m.body);
    } catch (e) {
      debugPrint('Order answer check: $e');
    }
  }

  /// "✅ Tandoori House confirmed your order" / "… can't take your order".
  static ({String title, String body}) answerMessage(String restaurant, OrderRequest r) {
    final name = restaurant.isEmpty ? tr('the restaurant') : restaurant;
    if (r.isConfirmed) {
      final readyAt = r.readyAt;
      return (
        title: trf('✅ {restaurant} confirmed your order', {'restaurant': name}),
        body: readyAt == null
            ? tr('Open the app to see your order.')
            : trf('Ready in about {n} min (around {time}).', {'n': r.readyInMinutes, 'time': clock(readyAt)}),
      );
    }
    return (
      title: trf('{restaurant} can’t take your order', {'restaurant': name}),
      body: tr('Call them, or order from another restaurant.'),
    );
  }

  /// "7:45 PM" (no BuildContext here).
  static String clock(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  static Future<void> _checkOwner() async {
    final owner = OwnerRepository.instance;
    if (owner.currentEmailUser == null) return;
    try {
      final n = AppNotifications.instance;
      await n.load();
      if (!n.isEnabled(AppNotifications.typeOrder)) return;
      final restaurants = [
        for (final r in await owner.myRestaurants())
          if (r.approvalStatus == Restaurant.statusApproved) r,
      ];
      final all = <OrderRequest>[];
      for (final r in restaurants) {
        all.addAll(await OrderRequests.getWaiting(r.restaurantId));
      }
      final fresh = unknown(OrderRequests.recentNewestFirst(all, DateTime.now()), await known());
      for (final m in ownerMessages(fresh)) {
        await n.post(AppNotifications.typeOrder, m.title, m.body, target: targetOwner);
      }
      await markSeen(fresh);
    } catch (e) {
      debugPrint('Owner order check: $e');
    }
  }

  /// The notifications for [fresh] orders: one each, or one summary for many.
  static List<({String title, String body})> ownerMessages(List<OrderRequest> fresh) {
    if (fresh.isEmpty) return const [];
    if (fresh.length <= maxEach) {
      return [
        for (final o in fresh)
          (
            title: trf('🧾 New order for {restaurant}', {'restaurant': o.restaurantName}),
            body: trf('Order {code} · {items} · {total}. Tap to confirm it.', {
              'code': o.pickupCode ?? '',
              'items': trn(o.itemCount, '1 item', '{n} items'),
              'total': Formatters.pkr(o.total),
            }),
          ),
      ];
    }
    return [
      (title: trn(fresh.length, '🧾 1 new order', '🧾 {n} new orders'), body: tr('Tap to see them and confirm.')),
    ];
  }

  static Future<Set<String>> known() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kKnown) ?? '';
    return raw.isEmpty ? <String>{} : raw.split(',').toSet();
  }

  /// Orders the owner already saw (owner screen or notification) aren't announced again.
  static Future<void> markSeen(Iterable<OrderRequest> orders) async {
    final ids = [
      for (final o in orders)
        if (o.id.isNotEmpty) o.id,
    ];
    if (ids.isEmpty) return;
    final merged = {...ids, ...await known()}.take(maxKnown).toList();
    await (await SharedPreferences.getInstance()).setString(_kKnown, merged.join(','));
  }

  /// Orders not announced yet.
  static List<OrderRequest> unknown(List<OrderRequest> orders, Set<String> known) => [
    for (final o in orders)
      if (o.id.isNotEmpty && !known.contains(o.id)) o,
  ];
}
