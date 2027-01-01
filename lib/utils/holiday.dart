import '../l10n/app_language.dart';
import '../models/models.dart';

/// Holiday closing: the days a restaurant is closed, and how they are written. Saved as the start of
/// the first closed day and the start of the day it opens again.
class Holiday {
  Holiday._();

  /// The security rules allow about three months.
  static const maxDays = 90;

  /// How long before a holiday customers are told about it.
  static const tellBefore = 7;

  static DateTime dayOf(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  /// What to save for closed days from [first] to [last], both included.
  static (DateTime, DateTime) span(DateTime first, DateTime last) =>
      (dayOf(first), DateTime(last.year, last.month, last.day + 1));

  /// The last closed day of a closing that ends at [until].
  static DateTime lastDay(DateTime until) {
    final d = dayOf(until);
    return DateTime(d.year, d.month, d.day - 1);
  }

  static int daysBetween(DateTime a, DateTime b) {
    final x = a.toLocal(), y = b.toLocal();
    return DateTime.utc(y.year, y.month, y.day).difference(DateTime.utc(x.year, x.month, x.day)).inDays;
  }

  /// Still going on, or still to come.
  static bool isSet(Restaurant r, DateTime now) =>
      r.closedFrom != null && r.closedUntil != null && now.isBefore(r.closedUntil!);

  static String _weekday(int day) => switch (day) {
    DateTime.monday => tr('Monday'),
    DateTime.tuesday => tr('Tuesday'),
    DateTime.wednesday => tr('Wednesday'),
    DateTime.thursday => tr('Thursday'),
    DateTime.friday => tr('Friday'),
    DateTime.saturday => tr('Saturday'),
    _ => tr('Sunday'),
  };

  static String _month(int month) => switch (month) {
    1 => tr('January'),
    2 => tr('February'),
    3 => tr('March'),
    4 => tr('April'),
    5 => tr('May'),
    6 => tr('June'),
    7 => tr('July'),
    8 => tr('August'),
    9 => tr('September'),
    10 => tr('October'),
    11 => tr('November'),
    _ => tr('December'),
  };

  /// "3 January".
  static String date(DateTime t) => '${t.toLocal().day} ${_month(t.toLocal().month)}';

  /// "3 January", or "3 January – 5 January".
  static String days(DateTime from, DateTime until) {
    final last = lastDay(until);
    return daysBetween(from, last) <= 0 ? date(from) : '${date(from)} – ${date(last)}';
  }

  /// "Closed until tomorrow", "Closed until Monday" (this week) or "Closed until 12 January".
  static String closedText(DateTime until, DateTime now) {
    final days = daysBetween(now, until);
    return days <= 1
        ? tr('Closed until tomorrow')
        : trf('Closed until {day}', {'day': days < 7 ? _weekday(until.toLocal().weekday) : date(until)});
  }

  /// What the restaurant's page says: closed now, closed soon, or null.
  static String? notice(Restaurant r, DateTime now) {
    if (!isSet(r, now)) return null;
    final from = r.closedFrom!, until = r.closedUntil!;
    if (r.closedAt(now)) {
      return trf('🌙 {closed}. You can order again when it opens.', {'closed': closedText(until, now)});
    }
    if (daysBetween(now, from) > tellBefore) return null;
    return trf('🌙 Closed for a holiday: {days}', {'days': days(from, until)});
  }
}
