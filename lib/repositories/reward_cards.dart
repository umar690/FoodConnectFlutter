import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import 'backend.dart';
import 'order_requests.dart';

/// A restaurant's reward card: after [orders] delivered orders, [percent] off one order, at most
/// [most] rupees. It lowers the price of the dishes, never the delivery charges.
class RewardPlan {
  const RewardPlan({required this.orders, required this.percent, this.most});

  static const minOrders = 2, maxOrders = 50, maxPercent = 90;
  static const maxMost = 5000.0;

  final int orders;
  final int percent;
  final double? most;

  /// The restaurant's card, or null when it has none.
  static RewardPlan? of(Restaurant r) {
    final n = r.rewardOrders ?? 0, p = r.rewardPercent ?? 0;
    // Orders for restaurants without an owner login aren't followed, so nothing can be counted.
    if (n < 1 || p < 1 || !OrderRequests.canConfirmInApp(r)) return null;
    return RewardPlan(orders: n, percent: p, most: r.rewardMax);
  }

  /// Whole rupees off [subtotal]; always something left to pay.
  double discountFor(double subtotal) {
    var d = (subtotal * percent / 100).floorToDouble();
    if (most != null) d = math.min(d, most!);
    return d >= subtotal ? 0 : d;
  }

  /// "20% off (up to Rs. 300)".
  String get label {
    final off = trf('{n}% off', {'n': percent});
    return most == null ? off : '$off (${trf('up to {amount}', {'amount': Formatters.pkr(most!)})})';
  }

  /// Which boxes of the owner's form are wrong.
  static Set<RewardField> validate(String orders, String percent, String most) {
    final n = int.tryParse(orders.trim()), p = int.tryParse(percent.trim());
    final m = most.trim().isEmpty ? null : double.tryParse(most.trim());
    return {
      if (n == null || n < minOrders || n > maxOrders) RewardField.orders,
      if (p == null || p < 1 || p > maxPercent) RewardField.percent,
      if (most.trim().isNotEmpty && (m == null || m < 1 || m > maxMost)) RewardField.most,
    };
  }
}

enum RewardField { orders, percent, most }

/// A customer's card at one restaurant.
class RewardStatus {
  const RewardStatus(this.plan, this.stamps, {this.inUse = false});

  final RewardPlan plan;
  final int stamps;

  /// The full card is already on an order that isn't delivered yet.
  final bool inUse;

  bool get isFull => stamps >= plan.orders;
  bool get canUse => isFull && !inUse;
}

/// Reward cards (`RewardCards/{restaurantId}_{uid}`, shared with the Android app). The restaurant's
/// phone adds a stamp in the same step that marks an order delivered; the security rules check both.
class RewardCards {
  RewardCards._();

  static const collection = 'RewardCards';

  static String docId(String restaurantId, String uid) => '${restaurantId}_$uid';

  static DocumentReference<Map<String, dynamic>> doc(String restaurantId, String uid) =>
      Backend.db.collection(collection).doc(docId(restaurantId, uid));

  /// This login's card, or null when the restaurant has none. Throws without internet.
  /// [freshPlan]: ask the server what the restaurant gives now (before sending an order with it).
  static Future<RewardStatus?> status(Restaurant r, {bool freshPlan = false}) async {
    if (!Backend.isConfigured) return null;
    const server = GetOptions(source: Source.server);
    var now = r;
    if (freshPlan) {
      final d = await Backend.db.collection(Backend.restaurants).doc(r.restaurantId).get(server);
      if (d.data() == null) return null;
      now = Restaurant.fromMap(d.id, d.data()!);
    }
    final plan = RewardPlan.of(now);
    if (plan == null) return null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return RewardStatus(plan, 0);
    final data = (await doc(r.restaurantId, uid).get(server).timeout(const Duration(seconds: 10))).data();
    final stamps = (data?['stamps'] as num?)?.toInt() ?? 0;
    final orderId = data?['orderId'] as String?;
    final inUse = stamps >= plan.orders && orderId != null && !await OrderRequests.isOff(orderId);
    return RewardStatus(plan, stamps, inUse: inUse);
  }

  /// The owner switches the card on, changes it, or switches it off (null).
  static Future<void> savePlan(String restaurantId, RewardPlan? p) =>
      Backend.db.collection(Backend.restaurants).doc(restaurantId).update({
        'rewardOrders': p == null ? FieldValue.delete() : p.orders,
        'rewardPercent': p == null ? FieldValue.delete() : p.percent,
        'rewardMax': p?.most ?? FieldValue.delete(),
      });

  /// What a card holds after an order: one more stamp, or fewer after an order that used the
  /// reward. Null when there is nothing to save (no card for the used stamps).
  static int? stampsAfter(int? before, int rewardCost) {
    if (rewardCost <= 0) return (before ?? 0) + 1;
    final left = (before ?? 0) - rewardCost;
    return before == null || left < 0 ? null : left;
  }
}
