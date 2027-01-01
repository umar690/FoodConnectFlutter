import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../utils/sales_report.dart';
import 'backend.dart';
import 'order_requests.dart';

/// One finished delivery in the rider's own list.
class RiderDelivery {
  const RiderDelivery({required this.id, this.restaurantName = '', this.code, this.fee, this.at});

  final String id;
  final String restaurantName;
  final String? code;

  /// The delivery charges of the order; null when the restaurant hadn't said.
  final double? fee;
  final DateTime? at;

  factory RiderDelivery.fromMap(String id, Map<String, dynamic> m) => RiderDelivery(
    id: id,
    restaurantName: m['restaurantName'] is String ? m['restaurantName'] as String : '',
    code: m['pickupCode'] is String ? m['pickupCode'] as String : null,
    fee: m['fee'] is num ? (m['fee'] as num).toDouble() : null,
    at: m['deliveredAt'] is Timestamp ? (m['deliveredAt'] as Timestamp).toDate() : null,
  );
}

/// How many deliveries, and the delivery charges of them together.
class DeliveryTotal {
  DeliveryTotal(Iterable<RiderDelivery> list) : count = list.length, fees = list.fold(0, (t, d) => t + (d.fee ?? 0));

  final int count;
  final double fees;
}

/// The rider's finished deliveries (DeliveryRiders/{id}/Deliveries): only the restaurant, the order
/// code, the charges and the time. The customer's details are not kept.
class RiderHistory {
  RiderHistory._();

  static const collection = 'Deliveries';

  static CollectionReference<Map<String, dynamic>> _of(String riderId) =>
      Backend.db.collection(Backend.riders).doc(riderId).collection(collection);

  /// What is saved for [o], or null when no rider brought it.
  static Map<String, dynamic>? entry(OrderRequest o) => !o.riderAccepted
      ? null
      : {
          'restaurantName': o.restaurantName,
          'pickupCode': ?o.pickupCode,
          'fee': ?o.deliveryFee,
        };

  /// Adds an order that was just marked delivered. Only an extra: it never stops a delivery.
  static Future<void> add(OrderRequest o) async {
    final data = entry(o);
    if (data == null || !Backend.isConfigured) return;
    try {
      await _of(o.riderId!).doc(o.id).set({...data, 'deliveredAt': FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('Rider history: $e');
    }
  }

  /// The first day the screen needs: this month's first, or a week ago when that is earlier.
  static DateTime since(DateTime now) {
    final today = SalesReport.dateOf(now);
    final month = DateTime.utc(today.year, today.month);
    final week = today.subtract(const Duration(days: 6));
    return month.isBefore(week) ? month : week;
  }

  /// Newest first.
  static Future<List<RiderDelivery>> load(String riderId, DateTime now) async {
    // Days are Pakistan's: midnight there is 5 hours before midnight UTC.
    final from = since(now).subtract(const Duration(hours: 5));
    final snap = await _of(riderId)
        .where('deliveredAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .orderBy('deliveredAt', descending: true)
        .get()
        .timeout(const Duration(seconds: 20));
    return [for (final d in snap.docs) RiderDelivery.fromMap(d.id, d.data())];
  }

  static DeliveryTotal _from(List<RiderDelivery> all, DateTime first) =>
      DeliveryTotal(all.where((d) => d.at != null && !SalesReport.dateOf(d.at!).isBefore(first)));

  static DeliveryTotal today(List<RiderDelivery> all, DateTime now) => _from(all, SalesReport.dateOf(now));

  static DeliveryTotal week(List<RiderDelivery> all, DateTime now) =>
      _from(all, SalesReport.dateOf(now).subtract(const Duration(days: 6)));

  static DeliveryTotal month(List<RiderDelivery> all, DateTime now) {
    final d = SalesReport.dateOf(now);
    return _from(all, DateTime.utc(d.year, d.month));
  }

  /// Everything, when the rider profile is deleted.
  static Future<void> clear(String riderId) async {
    for (final d in (await _of(riderId).get()).docs) {
      await d.reference.delete();
    }
  }
}
