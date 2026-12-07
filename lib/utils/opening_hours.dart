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
    if (open == close) return 'Open 24 hours';
    return '${to12Hour(opening)} – ${to12Hour(closing)}';
  }
}
