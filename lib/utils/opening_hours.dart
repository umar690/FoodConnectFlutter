import '../l10n/app_language.dart';
import '../models/models.dart';
import 'holiday.dart';

/// Opening hours stored as 24-hour "HH:mm" strings. A closing time earlier than the opening
/// time means the restaurant closes after midnight.
class OpeningHours {
  OpeningHours._();

  /// Minutes since midnight, or -1 if not a valid "HH:mm" time.
  static int parseMinutes(String? hhmm) {
    if (hhmm == null) return -1;
    final parts = hhmm.trim().split(':');
    if (parts.length != 2) return -1;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return -1;
    return h * 60 + m;
  }

  /// Whether open at [now]; null when timings are missing or invalid.
  static bool? isOpenAt(String? opening, String? closing, DateTime now) {
    final open = parseMinutes(opening);
    final close = parseMinutes(closing);
    if (open < 0 || close < 0) return null;
    final current = now.hour * 60 + now.minute;
    if (open == close) return true; // open 24 hours
    if (open < close) return current >= open && current < close;
    return current >= open || current < close; // closes after midnight
  }

  static bool? isOpenNow(String? opening, String? closing) => isOpenAt(opening, closing, DateTime.now());

  /// Like [isOpenAt], and closed during a holiday closing too.
  static bool? isOpen(Restaurant r, DateTime t) => r.closedAt(t) ? false : isOpenAt(r.openingTime, r.closingTime, t);

  static const _day = 24 * 60;

  /// Minutes until an open restaurant closes, or -1 when it is closed, open 24 hours or its
  /// timings are unknown.
  static int minutesUntilClose(String? opening, String? closing, DateTime now) {
    final open = parseMinutes(opening);
    final close = parseMinutes(closing);
    if (open < 0 || close < 0 || open == close) return -1;
    if (isOpenAt(opening, closing, now) != true) return -1;
    final current = now.hour * 60 + now.minute;
    return (close - current + _day) % _day;
  }

  /// Minutes until a closed restaurant opens, or -1 when it is open or its timings are unknown.
  static int minutesUntilOpen(String? opening, String? closing, DateTime now) {
    final open = parseMinutes(opening);
    final close = parseMinutes(closing);
    if (open < 0 || close < 0 || open == close) return -1;
    if (isOpenAt(opening, closing, now) != false) return -1;
    final current = now.hour * 60 + now.minute;
    return (open - current + _day) % _day;
  }

  /// How soon "Closes in …" / "Opens in …" replaces the plain Open / Closed label.
  static const soonMinutes = 60;

  /// The status label: "Open now", "Closes in 25 min", "Opens in 40 min" or
  /// "Closed · opens 11:00 AM"; null when the timings are unknown. [soon] is set when an open
  /// restaurant closes within the hour.
  static ({String text, bool open, bool soon})? statusAt(String? opening, String? closing, DateTime now) {
    final open = isOpenAt(opening, closing, now);
    if (open == null) return null;
    if (open) {
      final left = minutesUntilClose(opening, closing, now);
      final soon = left >= 0 && left <= soonMinutes;
      return (text: soon ? trf('Closes in {min} min', {'min': left < 1 ? 1 : left}) : tr('Open now'), open: true, soon: soon);
    }
    final wait = minutesUntilOpen(opening, closing, now);
    return (
      text: wait >= 0 && wait <= soonMinutes
          ? trf('Opens in {min} min', {'min': wait < 1 ? 1 : wait})
          : trf('Closed · opens {time}', {'time': to12Hour(opening)}),
      open: false,
      soon: false,
    );
  }

  /// [statusAt] for a restaurant; "Closed until Monday" during a holiday closing.
  static ({String text, bool open, bool soon})? statusOf(Restaurant r, DateTime now) => r.closedAt(now)
      ? (text: Holiday.closedText(r.closedUntil!, now), open: false, soon: false)
      : statusAt(r.openingTime, r.closingTime, now);

  /// "23:30" → "11:30 PM"; the input unchanged if it can't be parsed.
  static String to12Hour(String? hhmm) {
    final minutes = parseMinutes(hhmm);
    if (minutes < 0) return hhmm ?? '';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final suffix = h < 12 ? 'AM' : 'PM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  /// "11:00 AM – 11:30 PM", "Open 24 hours", or null when timings are missing.
  static String? formatRange(String? opening, String? closing) {
    final open = parseMinutes(opening);
    final close = parseMinutes(closing);
    if (open < 0 || close < 0) return null;
    if (open == close) return tr('Open 24 hours');
    return '${to12Hour(opening)} – ${to12Hour(closing)}';
  }
}
