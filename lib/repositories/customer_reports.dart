import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../utils/phone_utils.dart';
import 'backend.dart';
import 'order_requests.dart';

/// An order a customer didn't take, reported by the restaurant.
class CustomerReport {
  const CustomerReport({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.uid,
    this.phone,
    this.name,
    this.code,
    this.total = 0,
    this.reason,
    this.createdAt,
  });

  /// The order's id.
  final String id;
  final String restaurantId;
  final String restaurantName;
  final String uid;
  final String? phone;
  final String? name;
  final String? code;
  final double total;
  final String? reason;
  final DateTime? createdAt;

  factory CustomerReport.fromMap(String id, Map<String, dynamic> m) => CustomerReport(
    id: id,
    restaurantId: m['restaurantId'] as String? ?? '',
    restaurantName: m['restaurantName'] as String? ?? '',
    uid: m['uid'] as String? ?? '',
    phone: m['phone'] as String?,
    name: m['name'] as String?,
    code: m['code'] as String?,
    total: (m['total'] as num?)?.toDouble() ?? 0,
    reason: m['reason'] as String?,
    createdAt: m['createdAt'] is Timestamp ? (m['createdAt'] as Timestamp).toDate() : null,
  );
}

/// One customer with everything restaurants reported about them, newest first.
class ReportedCustomer {
  ReportedCustomer(this.reports);

  final List<CustomerReport> reports;

  String? get phone => reports.map((r) => r.phone).nonNulls.firstOrNull;
  String? get name => reports.map((r) => r.name).nonNulls.firstOrNull;
  int get restaurants => reports.map((r) => r.restaurantId).toSet().length;

  /// What is blocked: every login the reports came from, and the phone number.
  Set<String> get keys => {
    for (final r in reports) ...[if (r.uid.isNotEmpty) r.uid, ?r.phone],
  };
}

/// Orders that weren't taken (`CustomerReports/{orderId}`) and blocked customers
/// (`BlockedCustomers/{login id or phone}`), shared with the Android app. A restaurant reports; only
/// an administrator blocks. The security rules refuse a blocked customer's orders from any phone.
class CustomerReports {
  CustomerReports._();

  static const collection = 'CustomerReports';
  static const blocked = 'BlockedCustomers';

  static CollectionReference<Map<String, dynamic>> get _col => Backend.db.collection(collection);
  static CollectionReference<Map<String, dynamic>> get _blocked => Backend.db.collection(blocked);

  static DocumentReference<Map<String, dynamic>> doc(String orderId) => _col.doc(orderId);

  static Map<String, dynamic> newReport(OrderRequest o, String reason, Object createdAt) => {
    'restaurantId': o.restaurantId,
    'restaurantName': o.restaurantName,
    'uid': o.customerUid,
    'phone': ?o.customerPhone,
    'name': ?o.customerName,
    'code': o.pickupCode,
    'total': o.total,
    'reason': reason,
    'createdAt': createdAt,
  };

  static List<CustomerReport> _list(QuerySnapshot<Map<String, dynamic>> q) => [
    for (final d in q.docs) CustomerReport.fromMap(d.id, d.data()),
  ];

  /// What this restaurant reported itself, to warn it when the same customer orders again.
  static Future<List<CustomerReport>> ofRestaurant(String restaurantId) async =>
      _list(await _col.where('restaurantId', isEqualTo: restaurantId).get());

  /// How many of [reports] are about the customer of [o].
  static int about(OrderRequest o, Iterable<CustomerReport> reports) => reports
      .where((r) => r.id != o.id && (r.uid == o.customerUid || (r.phone != null && r.phone == o.customerPhone)))
      .length;

  /// The last 90 days, newest first (administrators only).
  static Future<List<CustomerReport>> recent(DateTime now) async => _list(
    await _col
        .where('createdAt', isGreaterThan: Timestamp.fromDate(now.subtract(const Duration(days: 90))))
        .orderBy('createdAt', descending: true)
        .limit(200)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20)),
  );

  /// The same phone number or the same login is one customer. Most reports first.
  static List<ReportedCustomer> byCustomer(Iterable<CustomerReport> reports) {
    final groups = <List<CustomerReport>>[];
    for (final r in reports) {
      bool same(CustomerReport o) =>
          (r.uid.isNotEmpty && o.uid == r.uid) || (r.phone != null && o.phone == r.phone);
      final mine = groups.where((g) => g.any(same)).toList();
      groups.removeWhere(mine.contains);
      groups.add([for (final g in mine) ...g, r]);
    }
    final out = [for (final g in groups) ReportedCustomer(g)];
    // Equal counts keep the order they came in (newest first).
    final at = {for (final (i, c) in out.indexed) c: i};
    return out..sort((a, b) {
      final n = b.reports.length.compareTo(a.reports.length);
      return n != 0 ? n : at[a]!.compareTo(at[b]!);
    });
  }

  /// Everything that is blocked now: login ids and phone numbers (administrators only).
  static Future<Set<String>> blockedKeys() async => {
    for (final d in (await _blocked
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 20)))
        .docs)
      d.id,
  };

  static Future<void> setBlocked(Iterable<String> keys, bool block) {
    final batch = Backend.db.batch();
    for (final k in keys) {
      block
          ? batch.set(_blocked.doc(k), {'blockedAt': FieldValue.serverTimestamp()})
          : batch.delete(_blocked.doc(k));
    }
    return batch.commit().timeout(const Duration(seconds: 15));
  }

  /// A mistake: the reports about this customer are removed.
  static Future<void> dismiss(ReportedCustomer c) {
    final batch = Backend.db.batch();
    for (final r in c.reports) {
      batch.delete(_col.doc(r.id));
    }
    return batch.commit().timeout(const Duration(seconds: 15));
  }

  /// Whether this login or [phone] can't order. False when it can't be asked (no internet): the
  /// server checks again with the order.
  static Future<bool> isBlocked(String? phone) async {
    if (!Backend.isConfigured) return false;
    try {
      await Backend.withUser();
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final keys = {?uid, ?PhoneUtils.toE164(phone)};
      final found = await Future.wait([for (final k in keys) _blocked.doc(k).get()]);
      return found.any((d) => d.exists);
    } catch (e) {
      debugPrint('Blocked check: $e');
      return false;
    }
  }
}
