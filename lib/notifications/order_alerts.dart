import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/last_order.dart';
import '../repositories/order_requests.dart';
import '../repositories/owner_repository.dart';
import '../utils/formatters.dart';
import '../utils/order_time.dart';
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

  /// The restaurant's answer (a step, and the rider: see [OrderRequests.progressKey]) was seen on
  /// the order card or announced: no "did they confirm?" reminder and no second notification.
  static Future<void> answerSeen(String key) async {
    if (LastOrder.instance.notifiedStatus == key) return;
    await LastOrder.instance.setNotifiedStatus(key);
    await AppNotifications.instance.cancelOrderReminder();
  }

  static Future<void> _checkAnswer() async {
    try {
      final last = LastOrder.instance;
      await last.load();
      final o = last.recent(DateTime.now());
      final id = last.requestId;
      final told = last.notifiedStatus;
      // Followed until delivered or declined; each new step (and a newly picked rider) once.
      if (o == null || id == null || OrderRequests.isFinished(OrderRequests.statusOfKey(told))) return;
      final r = await OrderRequests.get(id);
      if (r == null || r.isWaiting || OrderRequests.progressKey(r) == told) return;
      await answerSeen(OrderRequests.progressKey(r));
      final n = AppNotifications.instance;
      await n.load();
      if (!n.isEnabled(AppNotifications.typeOrder)) return;
      final m = answerMessage(o.restaurantName, r, before: OrderRequests.statusOfKey(told));
      await n.post(AppNotifications.typeOrder, m.title, m.body);
    } catch (e) {
      debugPrint('Order answer check: $e');
    }
  }

  /// "✅ Tandoori House confirmed your order" / "… can't take your order" / ready / delivered /
  /// a rider picked ([before]: the step already told, so the same step with a rider is the rider).
  static ({String title, String body}) answerMessage(String restaurant, OrderRequest r, {String before = ''}) {
    final name = restaurant.isEmpty ? tr('the restaurant') : restaurant;
    final plate = (r.riderPlate ?? '').isEmpty ? '' : ' (${r.riderPlate})';
    if (r.riderPickedUp && before == r.status && OrderRequests.canAssignRider(r.status)) {
      return (
        title: trf('🛵 {rider} has your order and is on the way', {'rider': r.riderName ?? ''}),
        body: trf('The rider from {restaurant}{plate}. Open the app to call them.', {
          'restaurant': name,
          'plate': plate,
        }),
      );
    }
    if (canTellAccepted(r, before)) {
      return (
        title: trf('✅ {rider} accepted your delivery', {'rider': r.riderName ?? ''}),
        body: trf('The rider from {restaurant}{plate}. Open the app to call them.', {
          'restaurant': name,
          'plate': plate,
        }),
      );
    }
    if (r.isConfirmed && before == r.status && r.hasRider) {
      return (
        title: trf('🛵 {rider} is bringing your order', {'rider': r.riderName ?? ''}),
        body: trf('The rider from {restaurant}{plate}. Open the app to call them.', {
          'restaurant': name,
          'plate': plate,
        }),
      );
    }
    if (r.isReady) {
      return (
        title: trf('🛍️ Your order from {restaurant} is ready', {'restaurant': name}),
        body: r.hasRider
            ? trf('Rider {rider} is bringing it.', {'rider': '${r.riderName}$plate'})
            : tr('It’s on its way soon. Open the app to see it.'),
      );
    }
    if (r.isNotTaken) {
      return (
        title: trf('{restaurant} says you didn’t take your order', {'restaurant': name}),
        body: tr('If that’s wrong, call the restaurant.'),
      );
    }
    if (r.isDelivered) {
      return (
        title: trf('✅ Order from {restaurant} delivered', {'restaurant': name}),
        body: tr('Enjoy your meal! You can rate your rider in Riders.'),
      );
    }
    if (r.isConfirmed) {
      final readyAt = r.readyAt;
      return (
        title: trf('✅ {restaurant} confirmed your order', {'restaurant': name}),
        body: r.scheduledFor != null
            ? trf('For later: {time}', {'time': OrderTime.label(r.scheduledFor!, DateTime.now())})
            : readyAt == null
            ? tr('Open the app to see your order.')
            : trf('Ready in about {n} min (around {time}).', {'n': r.readyInMinutes, 'time': clock(readyAt)}),
      );
    }
    return (
      title: trf('{restaurant} can’t take your order', {'restaurant': name}),
      body: switch (OrderRequests.declineLabel(r.declineReason)) {
        null => tr('Call them, or order from another restaurant.'),
        final why => trf('{reason}. Call them, or order from another restaurant.', {'reason': why}),
      },
    );
  }

  /// The step didn't change but the rider said yes.
  static bool canTellAccepted(OrderRequest r, String before) =>
      r.riderAccepted && before == r.status && OrderRequests.canAssignRider(r.status);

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
              'total':
                  Formatters.pkr(o.toPay) +
                  (o.scheduledFor == null
                      ? ''
                      : ' · ${trf('For later: {time}', {'time': OrderTime.label(o.scheduledFor!, DateTime.now())})}'),
            }),
          ),
      ];
    }
    return [
      (title: trn(fresh.length, '🧾 1 new order', '🧾 {n} new orders'), body: tr('Tap to see them and confirm.')),
    ];
  }

  static Future<Set<String>> known() async {
    final p = await SharedPreferences.getInstance();
    // A push alert may have added some while the app was in the background.
    await p.reload();
    final raw = p.getString(_kKnown) ?? '';
    return raw.isEmpty ? <String>{} : raw.split(',').toSet();
  }

  /// Orders the owner already saw (owner screen or notification) aren't announced again.
  static Future<void> markSeen(Iterable<OrderRequest> orders) => markSeenIds([
    for (final o in orders)
      if (o.id.isNotEmpty) o.id,
  ]);

  static Future<void> markSeenIds(List<String> ids) async {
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
