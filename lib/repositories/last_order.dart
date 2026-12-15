import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../utils/formatters.dart';
import '../utils/rider_safety.dart';
import 'order_cart.dart';

/// What was sent.
class LastOrderRecord {
  const LastOrderRecord({
    required this.restaurantId,
    required this.restaurantName,
    this.phone,
    this.whatsapp,
    required this.lines,
    required this.itemCount,
    required this.total,
    required this.sentAt,
    this.pickupCode,
  });

  final String restaurantId;
  final String restaurantName;
  final String? phone;
  final String? whatsapp;

  /// "Chicken Karahi × 2" per dish.
  final List<String> lines;
  final int itemCount;
  final double total;
  final DateTime sentAt;

  /// 4-digit code the restaurant asks the rider for before handing over the food.
  final String? pickupCode;
}

/// The last order sent on WhatsApp from this phone, for the order card on Home. Orders are
/// confirmed by the restaurant on WhatsApp, so the card shows what was sent and when, with quick
/// ways to follow up. It stays for [showFor] or until dismissed.
class LastOrder extends ChangeNotifier {
  LastOrder._();

  static final instance = LastOrder._();

  /// The card shows for a day after sending.
  static const showFor = Duration(hours: 24);

  static const _kId = 'last_order.restaurantId';
  static const _kName = 'last_order.restaurantName';
  static const _kPhone = 'last_order.phone';
  static const _kWhatsapp = 'last_order.whatsapp';
  static const _kLines = 'last_order.lines';
  static const _kCount = 'last_order.itemCount';
  static const _kTotal = 'last_order.total';
  static const _kSent = 'last_order.sentAt';
  static const _kDismissed = 'last_order.dismissed';
  static const _kCode = 'last_order.pickupCode';

  LastOrderRecord? _record;
  bool _dismissed = false;
  bool _loaded = false;

  /// Reads the saved order once.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    final id = p.getString(_kId);
    final sent = p.getInt(_kSent) ?? 0;
    if (id == null || sent <= 0) return;
    final lines = p.getString(_kLines) ?? '';
    final list = lines.isEmpty ? <String>[] : lines.split('\n');
    _record = LastOrderRecord(
      restaurantId: id,
      restaurantName: p.getString(_kName) ?? '',
      phone: p.getString(_kPhone),
      whatsapp: p.getString(_kWhatsapp),
      lines: list,
      itemCount: p.getInt(_kCount) ?? list.length,
      total: p.getDouble(_kTotal) ?? 0,
      sentAt: DateTime.fromMillisecondsSinceEpoch(sent),
      pickupCode: p.getString(_kCode),
    );
    _dismissed = p.getBool(_kDismissed) ?? false;
    notifyListeners();
  }

  /// The order to show on Home now, or null (none, dismissed, or more than a day old).
  LastOrderRecord? current(DateTime now) {
    final r = _record;
    if (r == null || !isShowable(r.sentAt, _dismissed, now)) return null;
    return r;
  }

  /// Saves the order and returns when it was sent.
  Future<DateTime> save({
    required String restaurantId,
    String? restaurantName,
    String? phone,
    String? whatsapp,
    required List<CartLine> cartLines,
    required double total,
    String? pickupCode,
    DateTime? now,
  }) async {
    final sentAt = now ?? DateTime.now();
    final lines = [for (final l in cartLines) '${l.item.itemName} × ${l.quantity}'];
    final count = cartLines.fold(0, (n, l) => n + l.quantity);
    _record = LastOrderRecord(
      restaurantId: restaurantId,
      restaurantName: restaurantName ?? '',
      phone: phone,
      whatsapp: whatsapp,
      lines: lines,
      itemCount: count,
      total: total,
      sentAt: sentAt,
      pickupCode: pickupCode,
    );
    _dismissed = false;
    _loaded = true;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kId, restaurantId);
    await p.setString(_kName, restaurantName ?? '');
    await _setOrRemove(p, _kPhone, phone);
    await _setOrRemove(p, _kWhatsapp, whatsapp);
    await p.setString(_kLines, lines.join('\n'));
    await p.setInt(_kCount, count);
    await p.setDouble(_kTotal, total);
    await p.setInt(_kSent, sentAt.millisecondsSinceEpoch);
    await p.setBool(_kDismissed, false);
    await _setOrRemove(p, _kCode, pickupCode);
    return sentAt;
  }

  /// For the WhatsApp message to a rider: the pickup code of an order sent in the last day (even
  /// if its card was dismissed), or '' when there is none. Call after [load].
  String pickupLine(DateTime now) {
    final r = _record;
    if (r == null || !RiderSafety.isValidPickupCode(r.pickupCode) || !isShowable(r.sentAt, false, now)) return '';
    return pickupLineFor(r.restaurantName, r.pickupCode!);
  }

  /// "\n\nMy order from Tandoori House: pickup code 4821 (…)".
  static String pickupLineFor(String restaurantName, String code) => trf(
      '\n\nMy order from {restaurant}: pickup code {code} '
      '(the restaurant gives the food only to the rider who tells this code).',
      {'restaurant': restaurantName.isEmpty ? tr('the restaurant') : restaurantName, 'code': code});

  Future<void> dismiss() async {
    _dismissed = true;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDismissed, true);
  }

  static Future<void> _setOrRemove(SharedPreferences p, String key, String? value) =>
      value == null ? p.remove(key) : p.setString(key, value);

  /// Sent within the last day (a minute of clock skew allowed) and not dismissed.
  static bool isShowable(DateTime sentAt, bool dismissed, DateTime now) {
    if (dismissed || sentAt.millisecondsSinceEpoch <= 0) return false;
    final age = now.difference(sentAt);
    return age >= const Duration(minutes: -1) && age < showFor;
  }

  /// Whole minutes since sending, never negative.
  static int minutesAgo(DateTime sentAt, DateTime now) {
    final m = now.difference(sentAt).inMinutes;
    return m < 0 ? 0 : m;
  }

  /// "sent just now", "sent 5 min ago", or "sent at [time]" after an hour.
  static String whenText(DateTime sentAt, DateTime now, String time) {
    final minutes = minutesAgo(sentAt, now);
    if (minutes < 1) return tr('sent just now');
    if (minutes < 60) return trf('sent {n} min ago', {'n': minutes});
    return trf('sent at {time}', {'time': time});
  }

  /// "3 items · Rs. 2,360 · sent 5 min ago".
  static String metaText(LastOrderRecord r, DateTime now, String time) =>
      '${trn(r.itemCount, '1 item', '{n} items')} · ${Formatters.pkr(r.total)} · ${whenText(r.sentAt, now, time)}';

  /// The "Ask for update" WhatsApp message.
  static String askMessage(String time) => trf(
      'Assalam-o-Alaikum, I sent an order on City Food Cart at {time}. '
      'Could you please confirm it and tell me the delivery time?', {'time': time});
}
