import '../l10n/app_language.dart';
import '../models/models.dart';

/// Average stars and how many ratings.
class RatingSummary {
  const RatingSummary(this.average, this.count);

  final double average;
  final int count;
}

/// Rider star ratings (1–5). Each phone/login rates a rider once; rating again replaces it.
/// Stored in Firestore "RiderRatings" as `<riderId>_<uid>`; see firestore.rules.
class RiderRatings {
  RiderRatings._();

  static const collection = 'RiderRatings';
  static const minStars = 1;
  static const maxStars = 5;

  static List<String> get words =>
      [tr('1 star: Poor'), tr('2 stars: Not good'), tr('3 stars: OK'), tr('4 stars: Good'), tr('5 stars: Excellent')];

  /// One rating per rider per user.
  static String docId(String riderId, String uid) => '${riderId}_$uid';

  static bool isValidStars(int? stars) => stars != null && stars >= minStars && stars <= maxStars;

  /// Average of the valid ratings, or null when there are none.
  static RatingSummary? summarize(Iterable<int?>? stars) {
    if (stars == null) return null;
    var count = 0, total = 0;
    for (final s in stars) {
      if (!isValidStars(s)) continue;
      count++;
      total += s!;
    }
    return count == 0 ? null : RatingSummary(total / count, count);
  }

  /// "4.6": one decimal, rounded half up.
  static String formatAverage(double average) => ((average * 10).round() / 10).toStringAsFixed(1);

  /// "★ 4.6 (12 ratings)".
  static String line(RatingSummary s) =>
      trn(s.count, '★ {avg} ({n} rating)', '★ {avg} ({n} ratings)', {'avg': formatAverage(s.average)});

  static String get noRatings => tr('☆ No ratings yet · tap to rate');
}

/// "Rate the rider you contacted": asked once, back on the Riders tab a minute or more after a
/// call or WhatsApp, but not about a contact more than a week old.
class RiderRatingReminder {
  RiderRatingReminder._();

  static const remindAfter = Duration(minutes: 1);

  static bool shouldRemind(DateTime? contactedAt, DateTime now) {
    if (contactedAt == null) return false;
    final age = now.difference(contactedAt);
    return age >= remindAfter && age < const Duration(days: 7);
  }

  static String message(String? riderName) => trf('Did {name} deliver for you? Rate them', {'name': riderName ?? ''});
}

/// A rider editing their own profile. They can change their details, but never verify
/// themselves: changing the name, phone or WhatsApp number sends the profile back for
/// verification. The Firestore rules enforce the same (see DeliveryRiders in firestore.rules).
class RiderEdits {
  RiderEdits._();

  /// Fields a rider may change. Keep in sync with the rules (and the Android RiderEdits).
  static const riderFields = [
    'riderName', 'phoneNumber', 'whatsappNumber', 'cityId', 'cityName', 'serviceAreas',
    'vehicleType', 'workingHours', 'deliveryCharges', 'vehicleNumber',
  ];

  /// True when the change needs the administrator to verify the rider again.
  static bool needsReverify(DeliveryRider before, DeliveryRider after) =>
      !_same(before.riderName, after.riderName) ||
      !_same(before.phoneNumber, after.phoneNumber) ||
      !_same(before.whatsappNumber, after.whatsappNumber) ||
      // A changed number plate needs checking again; adding the first one doesn't (older
      // profiles have none, and motorcycle riders now have to add it).
      (!_same(before.vehicleNumber, '') && !_same(before.vehicleNumber, after.vehicleNumber));

  /// The Firestore update for the rider's own edit.
  static Map<String, dynamic> selfUpdate(DeliveryRider before, DeliveryRider after) => {
        'riderName': after.riderName,
        'phoneNumber': after.phoneNumber,
        'whatsappNumber': after.whatsappNumber,
        'cityId': after.cityId,
        'cityName': after.cityName,
        'serviceAreas': after.serviceAreas,
        'vehicleType': after.vehicleType,
        'workingHours': after.workingHours,
        'deliveryCharges': after.deliveryCharges,
        // Don't add an empty field to older profiles that never had one.
        if (after.vehicleNumber != null || before.vehicleNumber != null) 'vehicleNumber': after.vehicleNumber,
        if (before.isVerified && needsReverify(before, after)) 'isVerified': false,
      };

  static bool _same(String? a, String? b) => (a ?? '').trim() == (b ?? '').trim();
}
