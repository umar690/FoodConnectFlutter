import '../l10n/app_language.dart';
import '../models/models.dart';

/// "Online today": a rider taps Go online, and stays online until midnight Pakistan time, so a
/// rider who forgets to go offline doesn't show as online the next day. (Same rule as the
/// Android app's RiderOnline.)
class RiderOnline {
  RiderOnline._();

  /// Pakistan Standard Time is UTC+5 all year (no daylight saving).
  static const pakistanOffset = Duration(hours: 5);

  /// Went online earlier today (Pakistan date) and hasn't gone offline. A time more than ten
  /// minutes in the future (a wrong phone clock) doesn't count.
  static bool isOnlineToday(DateTime? onlineSince, DateTime now) {
    if (onlineSince == null || onlineSince.isAfter(now.add(const Duration(minutes: 10)))) return false;
    return _dayOf(onlineSince) == _dayOf(now);
  }

  static bool riderIsOnline(DeliveryRider r, DateTime now) => isOnlineToday(r.onlineSince, now);

  /// Online riders first; otherwise the list keeps its order.
  static List<DeliveryRider> onlineFirst(List<DeliveryRider> riders, DateTime now) => [
        ...riders.where((r) => riderIsOnline(r, now)),
        ...riders.where((r) => !riderIsOnline(r, now)),
      ];

  static List<DeliveryRider> onlineOnly(List<DeliveryRider> riders, DateTime now) =>
      riders.where((r) => riderIsOnline(r, now)).toList();

  /// The calendar day in Pakistan time.
  static DateTime _dayOf(DateTime t) {
    final pk = t.toUtc().add(pakistanOffset);
    return DateTime.utc(pk.year, pk.month, pk.day);
  }
}

/// What the customer needs delivered: the choice shown before WhatsApp, and the phrase that goes
/// into the message.
class RiderDeliveryKind {
  const RiderDeliveryKind(this._label, this._phrase);

  final String _label;
  final String _phrase;

  /// The choice, in the app's language.
  String get label => tr(_label);

  /// The phrase for the message, in the app's language.
  String get phrase => tr(_phrase);

  static const food = RiderDeliveryKind('🍔 Food from a restaurant', 'food from a restaurant');

  static const all = [
    food,
    RiderDeliveryKind('🛒 Items from a store or shop', 'items from a store'),
    RiderDeliveryKind('💊 Medicine from a pharmacy', 'medicine from a pharmacy'),
    RiderDeliveryKind('📦 A parcel or something else', 'a parcel'),
  ];

  /// The WhatsApp message to a rider: what is to be delivered and where.
  static String message(String what, String area) => trf(
      'Assalam-o-Alaikum, I found your contact on City Food Cart. I need delivery of {what} in {area}. '
      'Please let me know your availability and charges.', {'what': what, 'area': area});
}

/// Riders registered within [newDays] days get a "New" badge.
class RiderNew {
  RiderNew._();

  static const newDays = 14;

  static bool isNew(DateTime? createdAt, DateTime now) {
    if (createdAt == null) return false;
    final age = now.difference(createdAt);
    return age >= const Duration(days: -1) && age < const Duration(days: newDays);
  }
}
