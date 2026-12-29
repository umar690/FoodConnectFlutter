import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/user_location.dart';
import 'formatters.dart';

/// What a restaurant asks for a delivery: one charge, or by distance ([Restaurant.deliveryTiers]).
/// The distance is a straight line from the restaurant to the customer's shared place.
class DeliveryFees {
  DeliveryFees._();

  static bool byDistance(Restaurant r) => r.isDeliveryConfirmed && r.hasLocation && r.deliveryTiers.isNotEmpty;

  /// Kilometres from the restaurant to [pin], or null when one of the places isn't known.
  static double? distance(Restaurant r, (double, double)? pin) =>
      pin == null || !r.hasLocation ? null : UserLocation.distanceKm(r.latitude, r.longitude, pin.$1, pin.$2);

  /// What this delivery costs, or null when it isn't known (no place shared, or the restaurant
  /// hasn't said, or it is [tooFar]).
  static double? feeFor(Restaurant r, (double, double)? pin) {
    if (!r.isDeliveryConfirmed) return null;
    if (!byDistance(r)) return r.deliveryCharges;
    final km = distance(r, pin);
    if (km == null) return null;
    for (final t in r.deliveryTiers) {
      if (km <= t.km) return t.fee;
    }
    return null;
  }

  /// Further than the restaurant delivers.
  static bool tooFar(Restaurant r, (double, double)? pin) {
    if (!byDistance(r)) return false;
    final km = distance(r, pin);
    return km != null && km > r.deliveryTiers.last.km;
  }

  /// "Rs. 50 – Rs. 150", "Rs. 100", "Free", or null when the restaurant hasn't said.
  static String? amount(Restaurant r) {
    if (!r.isDeliveryConfirmed) return null;
    if (!byDistance(r)) {
      final c = r.deliveryCharges;
      return c == null ? null : _money(c);
    }
    final fees = [for (final t in r.deliveryTiers) t.fee]..sort();
    return fees.first == fees.last ? _money(fees.first) : '${_money(fees.first)} – ${_money(fees.last)}';
  }

  /// The lowest charge, for sorting; null when it isn't known.
  static double? lowest(Restaurant r) => byDistance(r)
      ? r.deliveryTiers.map((t) => t.fee).reduce((a, b) => a < b ? a : b)
      : r.deliveryCharges;

  static bool isFree(Restaurant r) =>
      byDistance(r) ? r.deliveryTiers.every((t) => t.fee == 0) : r.isDeliveryConfirmed && r.deliveryCharges == 0;

  static String _money(double v) => v == 0 ? tr('Free') : Formatters.pkr(v);

  /// "3" or "2.4".
  static String plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// "2.4 km".
  static String kmText(double km) => trf('{n} km', {'n': plain(km)});

  /// The owner's table as typed: (kilometres, rupees) per line. Null for the list when a line is
  /// incomplete, a distance is there twice, or an amount is out of range.
  static List<DeliveryTier>? parse(Iterable<(String, String)> rows) {
    final out = <DeliveryTier>[];
    for (final (kmText, feeText) in rows) {
      if (kmText.trim().isEmpty && feeText.trim().isEmpty) continue;
      final km = double.tryParse(kmText.trim()), fee = double.tryParse(feeText.trim());
      if (km == null || km < 0.5 || km > 50 || fee == null || fee < 0 || fee > 5000) return null;
      if (out.any((t) => t.km == km)) return null;
      out.add(DeliveryTier(km, fee));
    }
    return out..sort((a, b) => a.km.compareTo(b.km));
  }
}
