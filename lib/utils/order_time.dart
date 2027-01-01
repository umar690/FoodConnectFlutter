import '../l10n/app_language.dart';
import 'opening_hours.dart';

/// "Order for later": the times a customer can choose, and how they are written.
class OrderTime {
  OrderTime._();

  /// The restaurant needs at least this long.
  static const notice = Duration(minutes: 45);

  /// An order is only followed for a day, so it can't be for later than this (the security rules
  /// allow 24 hours, which leaves room for a phone with a wrong clock).
  static const longest = Duration(hours: 20);

  static const _step = 30;

  /// How long before the chosen time the restaurant is reminded to start.
  static const startBefore = Duration(minutes: 45);

  /// Every half hour the restaurant is open, or every half hour when its timings aren't known.
  static List<DateTime> slots(
    DateTime now,
    String? opening,
    String? closing, {
    bool Function(DateTime t)? closed,
  }) {
    final first = now.add(notice);
    final last = now.add(longest);
    var t = DateTime(first.year, first.month, first.day, first.hour);
    final out = <DateTime>[];
    while (!t.isAfter(last)) {
      if (!t.isBefore(first) && OpeningHours.isOpenAt(opening, closing, t) != false && closed?.call(t) != true) out.add(t);
      t = t.add(const Duration(minutes: _step));
    }
    return out;
  }

  /// Still far enough away when the order is sent.
  static bool isStillPossible(DateTime t, DateTime now) => t.difference(now) >= const Duration(minutes: 30);

  /// "8:30 PM".
  static String clock(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  /// "Today, 8:30 PM", "Tomorrow, 1:00 PM" or "28/12, 1:00 PM".
  static String label(DateTime t, DateTime now) {
    final at = t.toLocal(), n = now.toLocal();
    final days = DateTime.utc(at.year, at.month, at.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
    final time = clock(at);
    return switch (days) {
      0 => trf('Today, {time}', {'time': time}),
      1 => trf('Tomorrow, {time}', {'time': time}),
      _ => '${at.day}/${at.month}, $time',
    };
  }

  /// For the WhatsApp message, which may be read later: with the date.
  static String written(DateTime t, DateTime now) {
    final at = t.toLocal();
    return '${label(t, now)} (${at.day}/${at.month}/${at.year})';
  }

  /// The minutes sent with the restaurant's yes: until the chosen time, within what the rules allow.
  static int minutesUntil(DateTime t, DateTime now) => t.difference(now).inMinutes.clamp(5, 180);

  /// Time to start cooking an order that was made for later.
  static bool isDue(DateTime t, DateTime now) => t.difference(now) <= startBefore && now.difference(t) < const Duration(hours: 2);
}
