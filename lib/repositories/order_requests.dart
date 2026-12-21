import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'backend.dart';
import 'order_cart.dart';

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

  bool get isWaiting => status == OrderRequests.statusSent;
  bool get isConfirmed => status == OrderRequests.statusConfirmed;
  bool get isDeclined => status == OrderRequests.statusDeclined;

  /// When the food should be ready (confirmed only), or null.
  DateTime? get readyAt => isConfirmed && respondedAt != null && readyInMinutes > 0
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
    );
  }
}

/// Order requests: when a customer sends a WhatsApp order to a restaurant that has an owner login,
/// the phone also saves what was ordered in `OrderRequests` (same collection and rules as the
/// Android app). The owner sees it in "New orders" and confirms it with a ready time, or declines
/// it, and the customer's order card follows. No name, phone or address is stored.
class OrderRequests {
  OrderRequests._();

  static const collection = 'OrderRequests';
  static const statusSent = 'sent';
  static const statusConfirmed = 'confirmed';
  static const statusDeclined = 'declined';

  /// "Ready in" choices for the owner, in minutes.
  static const readyChoices = [15, 30, 45, 60, 90];

  /// Owners see orders from the last day.
  static const recentFor = Duration(hours: 24);

  static CollectionReference<Map<String, dynamic>> get _col => Backend.db.collection(collection);

  /// Only approved restaurants with an owner login can confirm orders in the app.
  static bool canConfirmInApp(Restaurant r) =>
      r.hasOwnerLogin && r.approvalStatus == Restaurant.statusApproved && r.restaurantId.isNotEmpty;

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
  }) => {
    'restaurantId': restaurantId,
    'restaurantName': restaurantName ?? '',
    'customerUid': customerUid,
    'lines': lines.take(60).toList(),
    'itemCount': itemCount.clamp(1, 999),
    'total': total,
    'pickupCode': pickupCode,
    'status': statusSent,
    'createdAt': createdAt,
  };

  /// Sent in the last day (a missing time means just now: the server hasn't stamped it yet).
  static bool isRecent(DateTime? createdAt, DateTime now) => createdAt == null || now.difference(createdAt) < recentFor;

  /// Newest first; only the last day's.
  static List<OrderRequest> recentNewestFirst(Iterable<OrderRequest> list, DateTime now) {
    final out = [
      for (final r in list)
        if (isRecent(r.createdAt, now)) r,
    ];
    int key(OrderRequest r) => r.createdAt?.millisecondsSinceEpoch ?? 1 << 52;
    out.sort((a, b) => key(b).compareTo(key(a)));
    return out;
  }

  /// Saves the request for an order just sent on WhatsApp and returns its id, or null when the
  /// restaurant can't confirm in the app or saving failed (the order already went out on WhatsApp,
  /// so the app simply works as before).
  static Future<String?> create(Restaurant r, List<CartLine> cartLines, double total, String pickupCode) async {
    if (!Backend.isConfigured || !canConfirmInApp(r) || cartLines.isEmpty) return null;
    // Now: the cart may change while signing in.
    final lines = [for (final l in cartLines) '${l.item.itemName} × ${l.quantity}'];
    final count = cartLines.fold(0, (n, l) => n + l.quantity);
    try {
      final user = await Backend.withUser();
      final doc = _col.doc();
      await doc.set(
        newRequest(
          customerUid: user.uid,
          restaurantId: r.restaurantId,
          restaurantName: r.restaurantName,
          lines: lines,
          itemCount: count,
          total: total,
          pickupCode: pickupCode,
          createdAt: FieldValue.serverTimestamp(),
        ),
      );
      return doc.id;
    } catch (e) {
      debugPrint('Order request: $e');
      return null;
    }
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

  static Query<Map<String, dynamic>> _waiting(String restaurantId) =>
      _col.where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: statusSent);

  /// Follows a restaurant's orders waiting for an answer (the owner's "New orders").
  static Stream<List<OrderRequest>> watchWaiting(String restaurantId) =>
      _waiting(restaurantId).snapshots().map((q) => [for (final d in q.docs) OrderRequest.fromMap(d.id, d.data())]);

  /// One check of a restaurant's waiting orders (background).
  static Future<List<OrderRequest>> getWaiting(String restaurantId) async {
    final q = await _waiting(restaurantId).get();
    return [for (final d in q.docs) OrderRequest.fromMap(d.id, d.data())];
  }

  /// The owner's answer: confirmed with a ready time, or declined.
  static Future<void> respond(String id, {required bool confirm, int readyInMinutes = 0}) => _col.doc(id).update({
    'status': confirm ? statusConfirmed : statusDeclined,
    if (confirm) 'readyInMinutes': readyInMinutes,
    'respondedAt': FieldValue.serverTimestamp(),
  });
}
