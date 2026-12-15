import 'dart:math';

/// Rules that protect customers from rider fraud. Same numbers as the Android RiderSafety and
/// firestore.rules (both apps share one Firebase project).
class RiderSafety {
  RiderSafety._();

  /// Reports from this many different customers hide a rider until an administrator checks.
  static const hideAfterReports = 3;

  /// A rider counts as new (badge) until they have this many ratings.
  static const newUntilRatings = 5;

  static const collectionReports = 'RiderReports';

  /// Report reasons as saved in Firestore (labels: reportReasonLabels in rider_safety_dialogs.dart, same order).
  static const reasons = ['advance_payment', 'no_delivery', 'fake_profile', 'overcharged', 'rude', 'other'];

  static const maxNote = 300;
  static const maxComment = 200;
  static const maxPlate = 15;

  static final _random = Random.secure();

  /// One report per customer per rider: "riderId_uid".
  static String reportId(String riderId, String uid) => '${riderId}_$uid';

  static bool isValidReason(String? reason) => reason != null && reasons.contains(reason);

  /// True when this report (the count after it) hides the rider.
  static bool hidesRider(int reportCountAfter) => reportCountAfter >= hideAfterReports;

  /// "New rider" badge: fewer than [newUntilRatings] ratings.
  static bool isNewRider(int ratingCount) => ratingCount < newUntilRatings;

  /// A 4-digit pickup code (1000–9999) for an order.
  static String newPickupCode() => '${1000 + _random.nextInt(9000)}';

  static bool isValidPickupCode(String? code) => code != null && RegExp(r'^[1-9]\d{3}$').hasMatch(code);

  /// Number plate as written on the card: "leb 1234" → "LEB-1234", "LHR-12-345" kept.
  /// Null when empty or not a plausible plate (letters and digits, 3–15 characters).
  static String? normalizePlate(String? text) {
    if (text == null) return null;
    var t = text.trim().toUpperCase().replaceAll(RegExp(r'[\s_]+'), '-').replaceAll(RegExp(r'-{2,}'), '-');
    if (t.isEmpty || t.length > maxPlate || !RegExp(r'^[A-Z0-9-]+$').hasMatch(t)) return null;
    if (!RegExp('[A-Z]').hasMatch(t) && !RegExp(r'\d').hasMatch(t)) return null;
    final bare = t.replaceAll('-', '');
    if (bare.length < 3) return null;
    // "LEB1234" → "LEB-1234" (letters then digits, no dash)
    final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(t);
    if (bare == t && m != null) t = '${m.group(1)}-${m.group(2)}';
    return t;
  }

  /// A plate is needed for motorcycles (bicycles have none).
  static bool plateRequired(String? vehicleType) => vehicleType == 'Motorcycle';
}
