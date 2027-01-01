import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/contact.dart';
import '../utils/order_time.dart';
import '../utils/phone_utils.dart';
import 'backend.dart';
import 'customer_reports.dart';
import 'delivery_codes.dart';
import 'order_cart.dart';
import 'promo_codes.dart';
import 'reward_cards.dart';
import 'rider_history.dart';

/// One order request (see [OrderRequests]).
class OrderRequest {
  OrderRequest({
    required this.id,
    this.restaurantId = '',
    this.restaurantName = '',
    this.lines = const [],
    this.itemCount = 0,
    this.total = 0,
    this.pickupCode,
    this.status = OrderRequests.statusSent,
    this.readyInMinutes = 0,
    this.createdAt,
    this.respondedAt,
    this.customerName,
    this.customerPhone,
    this.deliveryAddress,
    this.note,
    this.riderId,
    this.riderName,
    this.riderPhone,
    this.riderPlate,
    this.riderAcceptedId,
    this.riderDeclinedId,
    this.riderPickedUpId,
    this.deliveryLat,
    this.deliveryLng,
    this.promoCode,
    this.discount = 0,
    this.payment,
    this.problem,
    this.problemNote,
    this.problemAt,
    this.problemSolvedAt,
    this.customerUid,
    this.scheduledFor,
    this.declineReason,
    this.rewardCost = 0,
    this.deliveryFee,
    this.linePrices = const [],
    this.needsCode = false,
    this.deliveryCode,
    this.notTakenReason,
  });

  final String id;
  final String restaurantId;
  final String restaurantName;
  final List<String> lines;
  final int itemCount;
  final double total;
  final String? pickupCode;
  final String status;
  final int readyInMinutes;
  final DateTime? createdAt;
  final DateTime? respondedAt;
  final String? customerName;
  final String? customerPhone;
  final String? deliveryAddress;
  final String? note;
  final String? riderId;
  final String? riderName;
  final String? riderPhone;
  final String? riderPlate;

  /// The rider who answered "I'm available" or "Can't take it". Counts only while that rider is
  /// still the picked one.
  final String? riderAcceptedId;
  final String? riderDeclinedId;

  /// The rider who tapped "Picked up"; counts only while they're still the picked one.
  final String? riderPickedUpId;

  /// The exact place, when the customer shared it with the order.
  final double? deliveryLat;
  final double? deliveryLng;

  /// The promo code used and what it took off; [total] is what is left to pay.
  final String? promoCode;
  final double discount;

  /// How the customer will pay the restaurant (see [Payment]); null from older versions of the app.
  final String? payment;

  /// What the customer reported about this order ([OrderRequests.problems]), and when the
  /// restaurant (or an administrator) marked it solved.
  final String? problem;
  final String? problemNote;
  final DateTime? problemAt;
  final DateTime? problemSolvedAt;

  final String? customerUid;

  /// When the customer wants it; null for as soon as possible.
  final DateTime? scheduledFor;

  /// Why the restaurant didn't take it ([OrderRequests.declineReasons]); null when it didn't say.
  final String? declineReason;

  /// The stamps of the customer's full reward card this order uses; 0 without the reward.
  final int rewardCost;

  /// What the restaurant asks for this delivery, when it was known; paid on top of [total].
  final double? deliveryFee;

  /// What each of [lines] costs; empty from older versions of the app.
  final List<double> linePrices;

  /// The customer has a delivery code for the rider ([DeliveryCodes]); [deliveryCode] is the one
  /// that was typed when the food was handed over.
  final bool needsCode;
  final String? deliveryCode;

  /// Why it ended as "not taken" ([OrderRequests.notTakenReasons]).
  final String? notTakenReason;

  /// Everything the customer pays: the dishes less the discount, and the delivery if known.
  double get toPay => total + (deliveryFee ?? 0);

  bool get usesReward => rewardCost > 0 && discount > 0;

  bool get hasOpenProblem => problem != null && problemSolvedAt == null;

  bool get hasDiscount => promoCode != null && discount > 0;

  /// The dishes before the discount.
  double get subtotal => total + discount;

  /// "31.520400,74.358700": the customer's exact place for a map link, or null.
  String? get pin => deliveryLat == null || deliveryLng == null ? null : Contact.latLng(deliveryLat!, deliveryLng!);

  /// It has to be brought somewhere: an address or a pin. Otherwise the customer collects it.
  bool get isDelivery => pin != null || (deliveryAddress ?? '').trim().isNotEmpty;

  bool get isWaiting => status == OrderRequests.statusSent;
  bool get isConfirmed => status == OrderRequests.statusConfirmed;
  bool get isReady => status == OrderRequests.statusReady;
  bool get isDelivered => status == OrderRequests.statusDelivered;
  bool get isDeclined => status == OrderRequests.statusDeclined;

  /// Taken back by the customer; only the dishes, total and time are left.
  bool get isCancelled => status == OrderRequests.statusCancelled;

  /// The customer didn't take it although it was made.
  bool get isNotTaken => status == OrderRequests.statusNotTaken;
  bool get hasRider => (riderName ?? '').trim().isNotEmpty;

  bool get riderDeclined => hasRider && riderId != null && riderDeclinedId == riderId;
  bool get riderAccepted => hasRider && riderId != null && riderAcceptedId == riderId && !riderDeclined;
  bool get riderPickedUp => riderAccepted && riderPickedUpId == riderId;

  /// "Ali · LEB-1234".
  String get riderLine => '${riderName ?? ''}${(riderPlate ?? '').isEmpty ? '' : ' · $riderPlate'}';

  /// When the food should be ready (confirmed only), or null.
  DateTime? get readyAt => isConfirmed && scheduledFor != null
      ? scheduledFor
      : isConfirmed && respondedAt != null && readyInMinutes > 0
      ? respondedAt!.add(Duration(minutes: readyInMinutes))
      : null;

  factory OrderRequest.fromMap(String id, Map<String, dynamic> m) {
    final lines = m['lines'] is List
        ? [
            for (final l in m['lines'] as List)
              if (l != null) l.toString(),
          ]
        : <String>[];
    DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return OrderRequest(
      id: id,
      restaurantId: m['restaurantId'] as String? ?? '',
      restaurantName: m['restaurantName'] as String? ?? '',
      lines: lines,
      itemCount: (m['itemCount'] as num?)?.toInt() ?? lines.length,
      total: (m['total'] as num?)?.toDouble() ?? 0,
      pickupCode: m['pickupCode'] as String?,
      status: m['status'] as String? ?? OrderRequests.statusSent,
      readyInMinutes: (m['readyInMinutes'] as num?)?.toInt() ?? 0,
      createdAt: date(m['createdAt']),
      respondedAt: date(m['respondedAt']),
      customerName: text(m['customerName']),
      customerPhone: text(m['customerPhone']),
      deliveryAddress: text(m['deliveryAddress']),
      note: text(m['note']),
      riderId: text(m['riderId']),
      riderName: text(m['riderName']),
      riderPhone: text(m['riderPhone']),
      riderPlate: text(m['riderPlate']),
      riderAcceptedId: text(m['riderAcceptedId']),
      riderDeclinedId: text(m['riderDeclinedId']),
      riderPickedUpId: text(m['riderPickedUpId']),
      deliveryLat: (m['deliveryLat'] as num?)?.toDouble(),
      deliveryLng: (m['deliveryLng'] as num?)?.toDouble(),
      promoCode: text(m['promoCode']),
      discount: (m['discount'] as num?)?.toDouble() ?? 0,
      payment: text(m['payment']),
      problem: text(m['problem']),
      problemNote: text(m['problemNote']),
      problemAt: date(m['problemAt']),
      problemSolvedAt: date(m['problemSolvedAt']),
      customerUid: text(m['customerUid']),
      scheduledFor: date(m['scheduledFor']),
      declineReason: text(m['declineReason']),
      rewardCost: (m['rewardCost'] as num?)?.toInt() ?? 0,
      deliveryFee: (m['deliveryFee'] as num?)?.toDouble(),
      linePrices: m['linePrices'] is List
          ? [for (final p in m['linePrices'] as List) p is num ? p.toDouble() : 0]
          : const [],
      needsCode: m['needsCode'] == true,
      deliveryCode: text(m['deliveryCode']),
      notTakenReason: text(m['notTakenReason']),
    );
  }
}

/// What the customer typed in "Your order" (name and phone are needed; the rest is optional).
class OrderCustomer {
  const OrderCustomer({required this.name, required this.phone, this.address, this.note, this.pin});

  final String name;
  final String phone;
  final String? address;
  final String? note;

  /// Where to deliver, when the customer shared their location.
  final (double, double)? pin;

  OrderCustomer withNote(String note) =>
      OrderCustomer(name: name, phone: phone, address: address, note: note, pin: pin);
}

/// Today's numbers for the owner: orders taken (not declined), their total, and how many wait.
class OrderSummary {
  const OrderSummary({this.orders = 0, this.sales = 0, this.waiting = 0});

  final int orders;
  final double sales;
  final int waiting;
}

/// The owner's last 7 days: orders taken (not declined), their total, and the dishes sold most.
class WeekSummary {
  const WeekSummary({this.orders = 0, this.sales = 0, this.topDishes = const []});

  final int orders;
  final double sales;

  /// Dish name and how many were sold, most first.
  final List<(String, int)> topDishes;
}

/// The owner's order tabs.
enum OrderTab { newOrders, active, done }

/// What happened when the customer took an order back: it is gone, the restaurant had confirmed it
/// already, or the server could not be reached.
enum CancelResult { removed, confirmed, failed }

/// The owner answered an order the customer had just taken back.
class OrderGoneException implements Exception {
  const OrderGoneException();
}

/// Order requests: when a customer sends a WhatsApp order to a restaurant that has an owner login,
/// the phone also saves the order in `OrderRequests` (same collection and rules as the Android
/// app): the dishes, the customer's name and phone, and the delivery address and note if given.
/// Only that phone and the restaurant's owner can read it. The owner confirms it with a ready time
/// (or declines it), can pick a rider, and marks it ready and then delivered; the customer's order
/// card follows every step.
class OrderRequests {
  OrderRequests._();

  static const collection = 'OrderRequests';
  static const statusSent = 'sent';

  /// Confirmed by the restaurant: being prepared.
  static const statusConfirmed = 'confirmed';
  static const statusReady = 'ready';
  static const statusDelivered = 'delivered';
  static const statusDeclined = 'declined';

  /// Taken back by the customer before the restaurant answered.
  static const statusCancelled = 'cancelled';

  /// Made by the restaurant, but the customer didn't take it (a fake order, or refused).
  static const statusNotTaken = 'not_taken';

  /// "Ready in" choices for the owner, in minutes.
  static const readyChoices = [15, 30, 45, 60, 90];

  /// New orders older than a day are no longer "new".
  static const recentFor = Duration(hours: 24);

  /// The owner sees orders from the last 7 days.
  static const historyDays = 7;

  static const maxName = 60;
  static const maxAddress = 300;
  static const maxNote = 300;

  /// Pakistan time (UTC+5, no summer time): orders are grouped by day there.
  static const _pakistan = Duration(hours: 5);

  static CollectionReference<Map<String, dynamic>> get _col => Backend.db.collection(collection);

  /// Only approved restaurants with an owner login can confirm orders in the app.
  static bool canConfirmInApp(Restaurant r) =>
      r.hasOwnerLogin && r.approvalStatus == Restaurant.statusApproved && r.restaurantId.isNotEmpty;

  /// The day an order belongs to, "20261221", in Pakistan time.
  static String dayKey(DateTime t) {
    final p = t.toUtc().add(_pakistan);
    return '${p.year.toString().padLeft(4, '0')}${p.month.toString().padLeft(2, '0')}${p.day.toString().padLeft(2, '0')}';
  }

  /// Today first, then the days before: the owner's order history.
  static List<String> lastDays(DateTime now, int days) => [
    for (var i = 0; i < days; i++) dayKey(now.toUtc().subtract(Duration(days: i))),
  ];

  static String? _clip(String? s, int max) {
    final t = s?.trim() ?? '';
    if (t.isEmpty) return null;
    return t.length > max ? t.substring(0, max) : t;
  }

  /// [total] is what is left to pay, after [discount].
  /// The document a new request is saved as ([createdAt] is the server's time).
  static Map<String, dynamic> newRequest({
    required String customerUid,
    required String restaurantId,
    String? restaurantName,
    required List<String> lines,
    required int itemCount,
    required double total,
    required String pickupCode,
    required Object createdAt,
    OrderCustomer? customer,
    String? day,
    String? promoCode,
    double discount = 0,
    String? payment,
    int rewardCost = 0,
    DateTime? scheduledFor,
    double? deliveryFee,
    List<double>? linePrices,
    bool needsCode = false,
  }) {
    final name = _clip(customer?.name, maxName);
    final phone = PhoneUtils.toE164(customer?.phone);
    final address = _clip(customer?.address, maxAddress);
    final note = _clip(customer?.note, maxNote);
    return {
      'restaurantId': restaurantId,
      'restaurantName': restaurantName ?? '',
      'customerUid': customerUid,
      'lines': lines.take(60).toList(),
      'itemCount': itemCount.clamp(1, 999),
      'total': total,
      'pickupCode': pickupCode,
      'status': statusSent,
      'createdAt': createdAt,
      'day': ?day,
      'customerName': ?name,
      'customerPhone': ?phone,
      'deliveryAddress': ?address,
      'note': ?note,
      if (customer?.pin case (final lat, final lng)) ...{'deliveryLat': lat, 'deliveryLng': lng},
      if (promoCode != null && discount > 0) ...{'promoCode': promoCode, 'discount': discount},
      if (rewardCost > 0 && discount > 0) ...{'rewardCost': rewardCost, 'discount': discount},
      'payment': ?payment,
      if (scheduledFor != null) 'scheduledFor': Timestamp.fromDate(scheduledFor),
      'deliveryFee': ?deliveryFee,
      if (linePrices != null) 'linePrices': linePrices.take(60).toList(),
      if (needsCode) 'needsCode': true,
    };
  }

  /// Sent in the last day (a missing time means just now: the server hasn't stamped it yet).
  static bool isRecent(DateTime? createdAt, DateTime now) => createdAt == null || now.difference(createdAt) < recentFor;

  static int _created(OrderRequest r) => r.createdAt?.millisecondsSinceEpoch ?? 1 << 52;

  /// Newest first; only the last day's.
  static List<OrderRequest> recentNewestFirst(Iterable<OrderRequest> list, DateTime now) {
    final out = [
      for (final r in list)
        if (isRecent(r.createdAt, now)) r,
    ];
    out.sort((a, b) => _created(b).compareTo(_created(a)));
    return out;
  }

  /// An order a restaurant is preparing or sending right now (taken in the last day), or null.
  /// Its customer's account can't be deleted until it's over: the restaurant and rider need the details.
  static OrderRequest? stillGoing(Iterable<OrderRequest> orders, DateTime now) {
    for (final r in orders) {
      if (canAssignRider(r.status) && isRecent(r.createdAt, now)) return r;
    }
    return null;
  }

  /// Clears the way for deleting a customer's account: orders no restaurant has answered are taken
  /// back, and the ids of the others are returned to be deleted. Nothing is removed while an order
  /// is still going ([OrderInProgressException]). Asks the server, so offline it fails at once.
  static Future<List<String>> prepareRemoval(String uid) async {
    final all = _list(
      await _col
          .where('customerUid', isEqualTo: uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 20)),
    );
    final now = DateTime.now();
    final going = stillGoing(all, now);
    if (going != null) throw OrderInProgressException(going.restaurantName);
    final rest = <String>[];
    for (final r in all) {
      if (!r.isWaiting || !isRecent(r.createdAt, now)) {
        rest.add(r.id);
        continue;
      }
      switch (await cancel(r.id)) {
        case CancelResult.removed:
          break;
        case CancelResult.confirmed: // accepted a moment ago
          throw OrderInProgressException(r.restaurantName);
        case CancelResult.failed:
          throw StateError('Order not cancelled');
      }
    }
    return rest;
  }

  static Future<void> remove(String id) => _col.doc(id).delete();

  /// The step after this one for the owner's main button: ready after confirmed, delivered after ready.
  static String? nextStatus(String status) => switch (status) {
    statusConfirmed => statusReady,
    statusReady => statusDelivered,
    _ => null,
  };

  /// Delivered, declined, cancelled or not taken: nothing more will happen to it.
  static bool isFinished(String status) =>
      status == statusDelivered ||
      status == statusDeclined ||
      status == statusCancelled ||
      status == statusNotTaken;

  /// A rider can be picked while the food is being prepared or is ready.
  static bool canAssignRider(String status) => status == statusConfirmed || status == statusReady;

  /// Which tab an order is in: new (waiting, last day), active (preparing or ready) or done
  /// (delivered, declined, cancelled, or never answered).
  static OrderTab tabOf(OrderRequest r, DateTime now) {
    if (r.isWaiting) return isRecent(r.createdAt, now) ? OrderTab.newOrders : OrderTab.done;
    if (r.isConfirmed || r.isReady) return OrderTab.active;
    return OrderTab.done;
  }

  /// The moment an order counts from in the queue: when it is wanted, or when it came.
  static int _turn(OrderRequest r) => r.scheduledFor?.millisecondsSinceEpoch ?? _created(r);

  /// One tab's orders: new and active ones oldest first (first come, first served; those for later
  /// at their time), done newest first.
  static List<OrderRequest> inTab(Iterable<OrderRequest> all, OrderTab tab, DateTime now) {
    final out = [
      for (final r in all)
        if (tabOf(r, now) == tab) r,
    ];
    if (tab == OrderTab.done) {
      out.sort((a, b) => _created(b).compareTo(_created(a)));
    } else {
      out.sort((a, b) => _turn(a).compareTo(_turn(b)));
    }
    return out;
  }

  /// One copy of each order (the same order can come from the "waiting" and the "today" lists).
  static List<OrderRequest> merge(Iterable<List<OrderRequest>> lists) {
    final byId = <String, OrderRequest>{};
    for (final l in lists) {
      for (final r in l) {
        byId[r.id] = r;
      }
    }
    return byId.values.toList();
  }

  static OrderSummary today(Iterable<OrderRequest> all, DateTime now) {
    var orders = 0, waiting = 0;
    var sales = 0.0;
    final today = dayKey(now);
    for (final r in all) {
      if (r.isWaiting && isRecent(r.createdAt, now)) waiting++;
      if (dayKey(r.createdAt ?? now) != today) continue;
      if (r.isConfirmed || r.isReady || r.isDelivered) {
        orders++;
        sales += r.total;
      }
    }
    return OrderSummary(orders: orders, sales: sales, waiting: waiting);
  }

  /// "Chicken Biryani × 2" → ("Chicken Biryani", 2); a line without a count is one.
  static (String, int) parseLine(String line) {
    final i = line.lastIndexOf(' × ');
    if (i <= 0) return (line.trim(), 1);
    final n = int.tryParse(line.substring(i + 3).trim());
    return n == null || n < 1 ? (line.trim(), 1) : (line.substring(0, i).trim(), n);
  }

  /// The last [historyDays] days (taken orders only) and the [top] dishes sold most.
  static WeekSummary week(Iterable<OrderRequest> all, DateTime now, {int top = 5}) {
    final days = lastDays(now, historyDays).toSet();
    var orders = 0;
    var sales = 0.0;
    final dishes = <String, int>{};
    final names = <String, String>{};
    for (final r in all) {
      if (!(r.isConfirmed || r.isReady || r.isDelivered)) continue;
      if (!days.contains(dayKey(r.createdAt ?? now))) continue;
      orders++;
      sales += r.total;
      for (final line in r.lines) {
        final (name, n) = parseLine(line);
        if (name.isEmpty) continue;
        final key = name.toLowerCase();
        names.putIfAbsent(key, () => name);
        dishes[key] = (dishes[key] ?? 0) + n;
      }
    }
    final sorted = dishes.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return WeekSummary(
      orders: orders,
      sales: sales,
      topDishes: [for (final e in sorted.take(top)) (names[e.key]!, e.value)],
    );
  }

  /// What the customer has been told about: the step plus the rider, their "I'm available" and
  /// "Picked up", so each is announced once.
  static String progressKey(OrderRequest r) =>
      r.status +
      (r.hasRider ? ':${r.riderId ?? r.riderName}' : '') +
      (r.riderPickedUp
          ? ':picked'
          : r.riderAccepted
          ? ':accepted'
          : '');

  /// The step part of [progressKey].
  static String statusOfKey(String? key) {
    if (key == null) return '';
    final i = key.indexOf(':');
    return i < 0 ? key : key.substring(0, i);
  }

  /// Called when an order for a restaurant that confirms in the app could not be saved even after
  /// retrying (the order still went out on WhatsApp). Set by the app to tell the customer.
  static void Function(String restaurantName)? onNotDelivered;

  /// Saves the request for an order just sent on WhatsApp and returns its id, or null when the
  /// restaurant can't confirm in the app or saving failed (the order already went out on WhatsApp,
  /// so the app simply works as before).
  ///
  /// The restaurant is checked again on the server first: this phone's copy may be old (saved
  /// before the owner registered) or the bundled one (no owner) when the list couldn't load. That
  /// mismatch made an order reach only some phones. When the server can't be reached, the request
  /// is sent anyway and the security rules decide. Sign-in and saving are retried on network
  /// errors, so an order from any phone (Android or iPhone) reaches the restaurant's app.
  static Future<String?> create(
    Restaurant r,
    List<CartLine> cartLines,
    double total,
    String pickupCode, {
    OrderCustomer? customer,
    String? promoCode,
    double discount = 0,
    String? payment,
    bool promoOnce = false,
    int rewardCost = 0,
    DateTime? scheduledFor,
    double? deliveryFee,
  }) async {
    if (!Backend.isConfigured || r.restaurantId.isEmpty || cartLines.isEmpty) return null;
    // Now: the cart may change while signing in.
    final lines = [for (final l in cartLines) '${l.item.orderName} × ${l.quantity}'];
    final prices = [for (final l in cartLines) l.total];
    final count = cartLines.fold(0, (n, l) => n + l.quantity);
    final day = dayKey(DateTime.now());
    final (known, fresh) = await _freshRestaurant(r.restaurantId);
    if (known) {
      if (fresh == null || !canConfirmInApp(fresh) || !fresh.takesOrdersAt(DateTime.now())) return null;
    } else if (r.approvalStatus != Restaurant.statusApproved) {
      return null;
    }
    final name = fresh?.restaurantName ?? r.restaurantName ?? '';
    // One id for every try: a try that timed out may still arrive, and is never doubled.
    final doc = _col.doc();
    var pay = payment;
    var later = scheduledFor;
    var who = customer;
    final isDelivery = (customer?.address ?? '').trim().isNotEmpty || customer?.pin != null;
    // Newer details; left out when the published rules don't know them yet.
    var extras = true;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        if (attempt > 0 && await _arrived(doc)) return doc.id;
        final user = await Backend.withUser();
        final request = newRequest(
          customerUid: user.uid,
          restaurantId: r.restaurantId,
          restaurantName: name,
          lines: lines,
          itemCount: count,
          total: total,
          pickupCode: pickupCode,
          createdAt: FieldValue.serverTimestamp(),
          customer: who,
          day: day,
          promoCode: promoCode,
          discount: discount,
          payment: pay,
          rewardCost: rewardCost,
          scheduledFor: later,
          deliveryFee: extras && isDelivery ? deliveryFee : null,
          linePrices: extras ? prices : null,
          needsCode: extras && isDelivery,
        );
        // One step: an order never arrives without the note that its code or reward is used.
        final batch = Backend.db.batch()..set(doc, request);
        if (request['needsCode'] == true) {
          batch.set(DeliveryCodes.doc(doc.id), {'uid': user.uid, 'code': DeliveryCodes.newCode(pickupCode)});
        }
        final phone = request['customerPhone'] as String?;
        if (promoOnce && promoCode != null && phone != null) {
          batch.set(PromoCodes.useDoc(r.restaurantId, promoCode, phone), {
            'uid': user.uid,
            'restaurantId': r.restaurantId,
            'code': promoCode,
            'orderId': doc.id,
            'usedAt': FieldValue.serverTimestamp(),
          });
        }
        if (rewardCost > 0) {
          batch.update(RewardCards.doc(r.restaurantId, user.uid), {
            'orderId': doc.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit().timeout(const Duration(seconds: 20));
        return doc.id;
      } on FirebaseException catch (e) {
        debugPrint('Order request: $e');
        // Refused by the rules: this restaurant doesn't take orders in the app (no retry).
        if (e.code == 'permission-denied') {
          if (attempt > 0 && await _arrived(doc)) return doc.id;
          if (extras) {
            extras = false;
            attempt--;
            continue;
          }
          // The chosen time was refused (this phone's clock may be wrong): written in the note.
          if (later != null) {
            who = customer?.withNote(
              [trf('For later: {time}', {'time': OrderTime.written(later, DateTime.now())}), ?customer.note]
                  .where((s) => s.trim().isNotEmpty)
                  .join('\n'),
            );
            later = null;
            attempt--;
            continue;
          }
          // The rules may not know the payment choice yet: it is in the WhatsApp message anyway.
          if (pay != null) {
            pay = null;
            attempt--;
            continue;
          }
          return known ? _notDelivered(name) : null;
        }
      } catch (e) {
        debugPrint('Order request: $e');
      }
      await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
    }
    return _notDelivered(name);
  }

  /// An earlier try of this request reached the server.
  static Future<bool> _arrived(DocumentReference<Map<String, dynamic>> doc) async {
    try {
      return (await doc.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8))).exists;
    } catch (_) {
      return false;
    }
  }

  static String? _notDelivered(String name) {
    onNotDelivered?.call(name);
    return null;
  }

  /// The restaurant as the server has it now: (true, restaurant) or (true, null) when it isn't
  /// in Firestore or isn't approved; (false, null) when the server couldn't be reached.
  static Future<(bool, Restaurant?)> _freshRestaurant(String id) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final d = await Backend.db
            .collection(Backend.restaurants)
            .doc(id)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 8));
        final data = d.data();
        return (true, data == null ? null : Restaurant.fromMap(d.id, data));
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') return (true, null);
      } catch (_) {
        // Network: try again.
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    return (false, null);
  }

  /// Follows one request (the customer's order card).
  static Stream<OrderRequest?> watch(String id) =>
      _col.doc(id).snapshots().map((s) => s.exists ? OrderRequest.fromMap(s.id, s.data()!) : null);

  /// One check of a request (background), or null if it's gone or can't be read.
  static Future<OrderRequest?> get(String id) async {
    if (!Backend.isConfigured) return null;
    try {
      final s = await _col.doc(id).get();
      return s.exists ? OrderRequest.fromMap(s.id, s.data()!) : null;
    } catch (_) {
      return null;
    }
  }

  /// The order never happened: cancelled, declined or removed (a removed one can't be read). Throws
  /// without internet.
  static Future<bool> isOff(String id) async {
    try {
      final s = await _col.doc(id).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10));
      final status = s.data()?['status'];
      return !s.exists || status == statusCancelled || status == statusDeclined || status == statusNotTaken;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return true;
      rethrow;
    }
  }

  static List<OrderRequest> _list(QuerySnapshot<Map<String, dynamic>> q) => [
    for (final d in q.docs) OrderRequest.fromMap(d.id, d.data()),
  ];

  static Query<Map<String, dynamic>> _waiting(String restaurantId) =>
      _col.where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: statusSent);

  /// Follows a restaurant's orders waiting for an answer (the owner's "New orders").
  static Stream<List<OrderRequest>> watchWaiting(String restaurantId) => _waiting(restaurantId).snapshots().map(_list);

  /// Follows all of a restaurant's orders from one day ("20261221").
  static Stream<List<OrderRequest>> watchDay(String restaurantId, String day) =>
      _col.where('restaurantId', isEqualTo: restaurantId).where('day', isEqualTo: day).snapshots().map(_list);

  /// A restaurant's orders from [days] ("20261221"), straight from the server: a saved copy could
  /// miss some and show wrong totals. Throws when the server can't be reached.
  static Future<List<OrderRequest>> getDays(String restaurantId, List<String> days) async {
    final out = <OrderRequest>[];
    for (var i = 0; i < days.length; i += 16) {
      final part = await Future.wait([
        for (final day in days.skip(i).take(16))
          _col
              .where('restaurantId', isEqualTo: restaurantId)
              .where('day', isEqualTo: day)
              .get(const GetOptions(source: Source.server))
              .timeout(const Duration(seconds: 20)),
      ]);
      for (final q in part) {
        out.addAll(_list(q));
      }
    }
    return out;
  }

  /// One check of a restaurant's waiting orders (background).
  static Future<List<OrderRequest>> getWaiting(String restaurantId) async => _list(await _waiting(restaurantId).get());

  /// Takes the customer's order back, unless the restaurant confirmed it already. Both are checked
  /// in one step on the server, so a restaurant never confirms an order that has just gone.
  ///
  /// With [keepRecord] the restaurant still sees that an order was cancelled (its dishes, total and
  /// time, for its sales report); the customer's name, phone, address and note are removed.
  static Future<CancelResult> cancel(String id, {bool keepRecord = false}) async {
    final again = _cancelling.contains(id);
    if (!Backend.isConfigured) return CancelResult.failed;
    try {
      return await Backend.db
          .runTransaction((t) async {
            final s = await t.get(_col.doc(id));
            final result = cancelResultFor(s.data()?['status'] as String?);
            if (s.exists && result == CancelResult.removed) {
              if (!keepRecord) {
                _cancelling.add(id);
                t.delete(s.reference);
              } else if (s.data()?['status'] == statusSent) {
                t.update(s.reference, {
                  'status': statusCancelled,
                  'cancelledAt': FieldValue.serverTimestamp(),
                  for (final f in personalFields) f: FieldValue.delete(),
                });
              }
            }
            return result;
          }, maxAttempts: 3)
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Cancel order: $e');
      // The rules don't allow keeping a record: the order is removed, as before.
      if (keepRecord && e is FirebaseException && e.code == 'permission-denied') return cancel(id);
      // An earlier try got through although its answer never arrived: the order can't be read any more.
      if (again && e is FirebaseException && e.code == 'permission-denied') return CancelResult.removed;
      return CancelResult.failed;
    }
  }

  /// What a cancelled order loses.
  static const personalFields = ['customerName', 'customerPhone', 'deliveryAddress', 'note', 'deliveryLat', 'deliveryLng'];

  /// Orders this phone has asked the server to remove.
  static final _cancelling = <String>{};

  /// Whether an order at this step can still be taken back (null: it's gone already).
  static CancelResult cancelResultFor(String? status) =>
      status == null || status == statusSent || status == statusDeclined || status == statusCancelled
      ? CancelResult.removed
      : CancelResult.confirmed;

  /// Why a restaurant can't take an order (same ids as firestore.rules and the Android app).
  static const declineReasons = ['finished', 'busy', 'far', 'closing', 'other'];

  /// As the restaurant picks it and the customer reads it; null when it didn't say.
  static String? declineLabel(String? id) => switch (id) {
    'finished' => tr('A dish is finished'),
    'busy' => tr('Too busy right now'),
    'far' => tr('Too far to deliver'),
    'closing' => tr('Closing now'),
    _ => null,
  };

  /// What the customer reads on a declined order.
  static String declinedText(OrderRequest r, String restaurant) {
    final why = declineLabel(r.declineReason);
    return why == null
        ? trf('{restaurant} can’t take this order right now. Call them, or order from another restaurant.', {
            'restaurant': restaurant,
          })
        : trf('{restaurant} can’t take this order: {reason}. Call them, or order from another restaurant.', {
            'restaurant': restaurant,
            'reason': why,
          });
  }

  /// The owner's answer: confirmed with a ready time, or declined with the reason.
  static Future<void> respond(String id, {required bool confirm, int readyInMinutes = 0, String? reason}) async {
    try {
      await _col.doc(id).update({
        'status': confirm ? statusConfirmed : statusDeclined,
        if (confirm) 'readyInMinutes': readyInMinutes,
        if (!confirm) 'declineReason': ?reason,
        'respondedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      // The customer took it back while the owner was answering.
      if (e.code == 'not-found' || e.code == 'permission-denied') throw const OrderGoneException();
      rethrow;
    }
  }

  // ---- Problems with an order ----

  /// What a customer can report (same ids as firestore.rules and the Android app).
  static const problems = ['late', 'wrong_item', 'missing_item', 'other'];

  static String problemLabel(String? id) => switch (id) {
    'late' => tr('Order is late'),
    'wrong_item' => tr('Wrong item'),
    'missing_item' => tr('Missing item'),
    _ => tr('Something else'),
  };

  /// One report per order, once the restaurant has accepted it.
  static bool canReportProblem(OrderRequest o) =>
      o.problem == null && (o.isConfirmed || o.isReady || o.isDelivered);

  /// Tells the restaurant and the administrator. Needs the internet (a transaction), so the
  /// customer never sees a report as sent when it wasn't.
  static Future<void> reportProblem(String id, String problem, String note) =>
      Backend.db.runTransaction<void>((tx) async {
        final doc = await tx.get(_col.doc(id));
        final data = doc.data();
        if (data == null || !canReportProblem(OrderRequest.fromMap(id, data))) return;
        tx.update(doc.reference, {
          'problem': problem,
          'problemNote': ?_clip(note, maxNote),
          'problemAt': FieldValue.serverTimestamp(),
        });
      }, timeout: const Duration(seconds: 15));

  /// The restaurant or the administrator sorted it out.
  static Future<void> solveProblem(String id) =>
      _col.doc(id).update({'problemSolvedAt': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 15));

  /// Orders customers reported in the last 30 days, newest first (administrators only).
  static Future<List<OrderRequest>> reported(DateTime now) async => _list(
    await _col
        .where('problemAt', isGreaterThan: Timestamp.fromDate(now.subtract(const Duration(days: 30))))
        .orderBy('problemAt', descending: true)
        .limit(100)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20)),
  );

  /// Not solved yet first, each group in the order it came.
  static List<OrderRequest> openFirst(Iterable<OrderRequest> orders) => [
    ...orders.where((o) => o.hasOpenProblem),
    ...orders.where((o) => !o.hasOpenProblem),
  ];

  // ---- The customer didn't take it ----

  /// Same ids as firestore.rules and the Android app.
  static const notTakenReasons = ['fake', 'refused', 'no_answer'];

  static String notTakenLabel(String? id) => switch (id) {
    'fake' => tr('Fake order or wrong number'),
    'refused' => tr('Customer refused it'),
    'no_answer' => tr('No answer, nobody there'),
    _ => tr('Customer didn’t take it'),
  };

  /// Ends the order and tells the administrator, in one step.
  static Future<void> notTaken(OrderRequest o, String reason) async {
    final batch = Backend.db.batch()
      ..update(_col.doc(o.id), {
        'status': statusNotTaken,
        'notTakenReason': reason,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(CustomerReports.doc(o.id), CustomerReports.newReport(o, reason, FieldValue.serverTimestamp()));
    await batch.commit().timeout(const Duration(seconds: 15));
  }

  /// The rider hands the food over: true when [code] is the customer's. A reward stamp is added in
  /// the same step. Needs the internet.
  static Future<bool> deliverAsRider(OrderRequest o, Restaurant? r, String code) async {
    final done = await _deliverAsRider(o, r, code);
    if (done) unawaited(RiderHistory.add(o));
    return done;
  }

  static Future<bool> _deliverAsRider(OrderRequest o, Restaurant? r, String code) async {
    final order = {'status': statusDelivered, 'deliveryCode': code, 'updatedAt': FieldValue.serverTimestamp()};
    final uid = o.customerUid;
    Future<bool> save(void Function(WriteBatch b) more) async {
      final batch = Backend.db.batch()..update(_col.doc(o.id), order);
      more(batch);
      try {
        await batch.commit().timeout(const Duration(seconds: 15));
        return true;
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied' || e.code == 'not-found') return false;
        rethrow;
      }
    }

    if (uid != null && r != null && (o.rewardCost > 0 || RewardPlan.of(r) != null)) {
      final card = RewardCards.doc(o.restaurantId, uid);
      final data = {'lastOrderId': o.id, 'updatedAt': FieldValue.serverTimestamp()};
      // A rider can't read the card: one more on it, or else the first one.
      if (await save(
        (b) => b.update(card, {
          ...data,
          'stamps': FieldValue.increment(o.rewardCost > 0 ? -o.rewardCost : 1),
          if (o.rewardCost > 0) 'orderId': FieldValue.delete(),
        }),
      )) {
        return true;
      }
      if (o.rewardCost <= 0 &&
          await save((b) => b.set(card, {...data, 'stamps': 1, 'restaurantId': o.restaurantId, 'uid': uid}))) {
        return true;
      }
    }
    return save((_) {});
  }

  /// Delivered by the restaurant; [code] when the customer told theirs. With a reward card, the stamp
  /// is added (or the used ones taken off) in the same step.
  static Future<void> deliver(OrderRequest o, Restaurant r, {String? code}) async {
    await _deliver(o, r, code: code);
    unawaited(RiderHistory.add(o));
  }

  static Future<void> _deliver(OrderRequest o, Restaurant r, {String? code}) async {
    final done = {'status': statusDelivered, 'deliveryCode': ?code, 'updatedAt': FieldValue.serverTimestamp()};
    final uid = o.customerUid;
    if (uid == null || (o.rewardCost <= 0 && RewardPlan.of(r) == null)) return _finish(o.id, done, code);
    final card = RewardCards.doc(o.restaurantId, uid);
    try {
      await Backend.db.runTransaction<void>((tx) async {
        final now = await tx.get(card);
        final stamps = RewardCards.stampsAfter((now.data()?['stamps'] as num?)?.toInt(), o.rewardCost);
        tx.update(_col.doc(o.id), done);
        if (stamps == null) return;
        final data = {'stamps': stamps, 'lastOrderId': o.id, 'updatedAt': FieldValue.serverTimestamp()};
        if (now.exists) {
          tx.update(card, {...data, if (o.rewardCost > 0) 'orderId': FieldValue.delete()});
        } else {
          tx.set(card, {...data, 'restaurantId': o.restaurantId, 'uid': uid});
        }
      }, timeout: const Duration(seconds: 15));
    } on FirebaseException catch (e) {
      // A card the rules refuse never stops a delivery.
      if (e.code != 'permission-denied') rethrow;
      await _finish(o.id, done, code);
    }
  }

  static Future<void> _finish(String id, Map<String, dynamic> done, String? code) async {
    try {
      await _col.doc(id).update(done);
    } on FirebaseException catch (e) {
      if (code != null && e.code == 'permission-denied') throw const WrongCodeException();
      rethrow;
    }
  }

  /// The next step: ready, then delivered.
  static Future<void> setStatus(String id, String status) =>
      _col.doc(id).update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});

  /// The rider who brings the order (name, phone and plate are copied so the customer sees them).
  static Future<void> assignRider(String id, DeliveryRider rider) => _col.doc(id).update({
    'riderId': rider.riderId,
    'riderName': rider.riderName,
    'riderPhone': rider.phoneNumber,
    'riderPlate': (rider.vehicleNumber ?? '').trim(),
    'updatedAt': FieldValue.serverTimestamp(),
    // A fresh question for this rider, even if they (or another one) answered before.
    'riderAcceptedId': FieldValue.delete(),
    'riderDeclinedId': FieldValue.delete(),
    'riderAnsweredAt': FieldValue.delete(),
    'riderPickedUpId': FieldValue.delete(),
    'riderPickedUpAt': FieldValue.delete(),
  });

  /// Follows the orders with [status] (preparing or ready) a rider was picked for. The rules let a
  /// rider see only those.
  static Stream<List<OrderRequest>> watchRider(String riderId, String status) =>
      _col.where('riderId', isEqualTo: riderId).where('status', isEqualTo: status).snapshots().map(_list);

  /// The orders still waiting for this rider's answer, oldest first (not ones forgotten since yesterday).
  static List<OrderRequest> forRider(Iterable<OrderRequest> orders, String riderId, DateTime now) => [
    for (final o in orders)
      if (o.riderId == riderId &&
          canAssignRider(o.status) &&
          !o.riderAccepted &&
          !o.riderDeclined &&
          isRecent(o.createdAt, now))
        o,
  ]..sort((a, b) => (a.createdAt ?? now).compareTo(b.createdAt ?? now));

  /// The orders this rider said yes to and hasn't delivered yet: the ones with the food in hand
  /// first, then oldest first.
  static List<OrderRequest> deliveriesOf(Iterable<OrderRequest> orders, String riderId, DateTime now) =>
      [
        for (final o in orders)
          if (o.riderId == riderId && canAssignRider(o.status) && o.riderAccepted && isRecent(o.createdAt, now)) o,
      ]..sort((a, b) {
        if (a.riderPickedUp != b.riderPickedUp) return a.riderPickedUp ? -1 : 1;
        return (a.createdAt ?? now).compareTo(b.createdAt ?? now);
      });

  /// "I have the food". Needs the internet, like the answer. False when the order is no longer theirs.
  static Future<bool> pickUpAsRider(String id, String riderId) async {
    var mine = false;
    await Backend.db.runTransaction<void>((tx) async {
      final doc = await tx.get(_col.doc(id));
      final data = doc.data();
      final o = data == null ? null : OrderRequest.fromMap(doc.id, data);
      mine = o != null && o.riderId == riderId && canAssignRider(o.status) && o.riderAccepted;
      if (o == null || !mine || o.riderPickedUp) return;
      tx.update(doc.reference, {'riderPickedUpId': riderId, 'riderPickedUpAt': FieldValue.serverTimestamp()});
    }, timeout: const Duration(seconds: 15));
    return mine;
  }

  /// The rider's answer. Needs the internet (a transaction), so the rider never sees an answer as
  /// sent when it wasn't. False when the order is no longer theirs to answer.
  static Future<bool> answerAsRider(String id, String riderId, {required bool accept}) async {
    var mine = false;
    await Backend.db.runTransaction<void>((tx) async {
      final doc = await tx.get(_col.doc(id));
      final data = doc.data();
      final o = data == null ? null : OrderRequest.fromMap(doc.id, data);
      mine = o != null && o.riderId == riderId && canAssignRider(o.status);
      if (o == null || !mine || o.riderAccepted || o.riderDeclined) return;
      tx.update(doc.reference, {
        accept ? 'riderAcceptedId' : 'riderDeclinedId': riderId,
        'riderAnsweredAt': FieldValue.serverTimestamp(),
      });
    }, timeout: const Duration(seconds: 15));
    return mine;
  }
}

/// The account can't be deleted yet: this restaurant is still preparing or sending an order.
class OrderInProgressException implements Exception {
  const OrderInProgressException(this.restaurantName);
  final String restaurantName;
}

/// The delivery code the restaurant typed isn't the customer's.
class WrongCodeException implements Exception {
  const WrongCodeException();
}
