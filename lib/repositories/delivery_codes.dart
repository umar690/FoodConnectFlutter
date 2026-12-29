import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/rider_safety.dart';
import 'backend.dart';

/// Delivery codes (`DeliveryCodes/{orderId}`, shared with the Android app): four digits only the
/// customer can read. They tell the rider when they have the food, and the rider types them to mark
/// the order delivered. The security rules compare them, so no other phone ever sees the code first.
class DeliveryCodes {
  DeliveryCodes._();

  static const collection = 'DeliveryCodes';

  static DocumentReference<Map<String, dynamic>> doc(String orderId) => Backend.db.collection(collection).doc(orderId);

  /// Never the same as the pickup code: the restaurant and the rider know that one.
  static String newCode(String? pickupCode) {
    while (true) {
      final code = RiderSafety.newPickupCode();
      if (code != pickupCode) return code;
    }
  }

  static bool isValid(String code) => RiderSafety.isValidPickupCode(code);

  static final _mine = <String, Future<String?>>{};

  /// This customer's code for an order, or null (not theirs, or no internet yet: asked again later).
  static Future<String?> mine(String orderId) => _mine.putIfAbsent(orderId, () async {
    try {
      return (await doc(orderId).get()).data()?['code'] as String?;
    } catch (_) {
      _mine.remove(orderId);
      return null;
    }
  });
}
