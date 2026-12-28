import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import '../utils/phone_utils.dart';
import 'backend.dart';
import 'order_requests.dart';

/// Why a code does or doesn't lower an order right now.
enum PromoState { ok, off, ended, belowMinimum }

/// A restaurant's own discount code. It lowers the price of the dishes, never the delivery charges.
class PromoCode {
  const PromoCode({
    required this.restaurantId,
    required this.code,
    required this.isPercent,
    required this.value,
    this.minOrder = 0,
    this.maxDiscount,
    this.endsAt,
    this.isActive = true,
    this.isPublic = true,
    this.oncePerCustomer = false,
  });

  static const kindPercent = 'percent';
  static const kindAmount = 'amount';
  static const minCode = 3;
  static const maxCode = 12;
  static const maxPercent = 90;
  static const maxAmount = 5000.0;
  static const maxMinOrder = 100000.0;

  /// Pakistan time (UTC+5, no summer time).
  static const _pakistan = Duration(hours: 5);

  final String restaurantId;

  /// Capital letters and numbers, e.g. "EID20".
  final String code;

  /// [value] is a percentage of the dishes, or an amount in rupees.
  final bool isPercent;
  final double value;

  /// The dishes must cost at least this (0 = no minimum).
  final double minOrder;

  /// The most a percentage code takes off, or null for no limit.
  final double? maxDiscount;

  /// The moment it stops working, or null when it has no last day.
  final DateTime? endsAt;
  final bool isActive;

  /// Shown to every customer on the menu; otherwise it only works for people who were told it.
  final bool isPublic;

  /// Each phone number can use it for one order only.
  final bool oncePerCustomer;

  /// What someone typed, as codes are stored: " eid-20 " → "EID20".
  static String normalize(String? typed) => (typed ?? '').toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  static bool isValidCode(String code) => RegExp('^[A-Z0-9]{$minCode,$maxCode}\$').hasMatch(code);

  static String docId(String restaurantId, String code) => '${restaurantId}_$code';

  /// The end of [day] in Pakistan: a code still works on its last day.
  static DateTime endOfDay(DateTime day) => DateTime.utc(day.year, day.month, day.day + 1).subtract(_pakistan);

  /// The last day it works, or null.
  DateTime? get lastDay {
    final e = endsAt;
    if (e == null) return null;
    final p = e.toUtc().add(_pakistan).subtract(const Duration(seconds: 1));
    return DateTime(p.year, p.month, p.day);
  }

  PromoState stateFor(double subtotal, DateTime now) {
    if (!isActive) return PromoState.off;
    if (endsAt != null && !now.isBefore(endsAt!)) return PromoState.ended;
    if (subtotal < minOrder || _discount(subtotal) <= 0) return PromoState.belowMinimum;
    return PromoState.ok;
  }

  /// Whole rupees off [subtotal] now; 0 when the code can't be used. The security rules check it too.
  double discountFor(double subtotal, DateTime now) =>
      stateFor(subtotal, now) == PromoState.ok ? _discount(subtotal) : 0;

  double _discount(double subtotal) {
    var d = isPercent ? (subtotal * value / 100).floorToDouble() : value;
    if (isPercent && maxDiscount != null) d = math.min(d, maxDiscount!);
    // Always something left to pay.
    return d >= subtotal ? 0 : d;
  }

  /// "20% off" or "Rs. 100 off".
  String get label => isPercent
      ? trf('{n}% off', {'n': value.toStringAsFixed(0)})
      : trf('{amount} off', {'amount': Formatters.pkr(value)});

  /// "On orders from Rs. 500 · up to Rs. 200 · until 31/1/2027", or empty.
  String get terms {
    final text = [
      if (minOrder > 0) trf('On orders from {amount}', {'amount': Formatters.pkr(minOrder)}),
      if (isPercent && maxDiscount != null) trf('up to {amount}', {'amount': Formatters.pkr(maxDiscount!)}),
      if (lastDay case final d?) trf('until {date}', {'date': '${d.day}/${d.month}/${d.year}'}),
      if (oncePerCustomer) tr('once per customer'),
    ].join(' · ');
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  factory PromoCode.fromMap(Map<String, dynamic> m) => PromoCode(
    restaurantId: m['restaurantId'] as String? ?? '',
    code: m['code'] as String? ?? '',
    isPercent: m['kind'] != kindAmount,
    value: (m['value'] as num?)?.toDouble() ?? 0,
    minOrder: (m['minOrder'] as num?)?.toDouble() ?? 0,
    maxDiscount: (m['maxDiscount'] as num?)?.toDouble(),
    endsAt: m['endsAt'] is Timestamp ? (m['endsAt'] as Timestamp).toDate() : null,
    isActive: m['isActive'] == true,
    isPublic: m['isPublic'] == true,
    oncePerCustomer: m['oncePerCustomer'] == true,
  );

  Map<String, dynamic> toMap() => {
    'restaurantId': restaurantId,
    'code': code,
    'kind': isPercent ? kindPercent : kindAmount,
    'value': value,
    'minOrder': minOrder,
    if (isPercent) 'maxDiscount': ?maxDiscount,
    if (endsAt != null) 'endsAt': Timestamp.fromDate(endsAt!),
    'isActive': isActive,
    'isPublic': isPublic,
    // Left out otherwise: codes made before this stay as they are.
    if (oncePerCustomer) 'oncePerCustomer': true,
  };
}

/// Which box of the promo form is wrong.
enum PromoField { code, value, minOrder, maxDiscount }

/// Checks for the owner's promo form (same as the Android app's PromoCodes.validate).
Set<PromoField> validatePromo({
  required String code,
  required bool isPercent,
  required String value,
  required String minOrder,
  required String maxDiscount,
}) {
  double? number(String s) => double.tryParse(s.trim().replaceAll(',', ''));
  final v = number(value);
  final least = minOrder.trim().isEmpty ? 0.0 : number(minOrder);
  final most = maxDiscount.trim().isEmpty ? null : number(maxDiscount);
  return {
    if (!PromoCode.isValidCode(code)) PromoField.code,
    if (v == null || v < 1 || v != v.roundToDouble() || v > (isPercent ? PromoCode.maxPercent : PromoCode.maxAmount))
      PromoField.value,
    // A fixed amount needs a bigger order, or the food could be free.
    if (least == null || least < 0 || least > PromoCode.maxMinOrder || (!isPercent && v != null && least <= v))
      PromoField.minOrder,
    if (isPercent && maxDiscount.trim().isNotEmpty && (most == null || most < 1 || most > PromoCode.maxAmount))
      PromoField.maxDiscount,
  };
}

/// Restaurants' promo codes (`PromoCodes/{restaurantId}_{CODE}`, shared with the Android app).
/// Anyone can look up one code they know; only public ones can be listed. The owner manages theirs.
class PromoCodes {
  PromoCodes._();

  static const collection = 'PromoCodes';

  /// The most codes one restaurant can keep.
  static const maxCodes = 10;

  /// Who used a "once per customer" code, and for which order.
  static const uses = 'PromoUses';

  /// [phone] as saved on the order: +923001234567.
  static DocumentReference<Map<String, dynamic>> useDoc(String restaurantId, String code, String phone) =>
      Backend.db.collection(uses).doc('${PromoCode.docId(restaurantId, code)}_$phone');

  static CollectionReference<Map<String, dynamic>> get _col => Backend.db.collection(collection);

  /// Codes are made by restaurants with an owner login, so others don't ask for one.
  static bool available(Restaurant r) => OrderRequests.canConfirmInApp(r);

  static List<PromoCode> _list(QuerySnapshot<Map<String, dynamic>> q) =>
      [for (final d in q.docs) PromoCode.fromMap(d.data())]..sort((a, b) => a.code.compareTo(b.code));

  /// One code as the server has it now, or null when the restaurant has no such code. Throws
  /// without internet, so "wrong code" is never said by mistake.
  static Future<PromoCode?> find(String restaurantId, String code) async {
    final d = await _col
        .doc(PromoCode.docId(restaurantId, code))
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    final data = d.data();
    return data == null ? null : PromoCode.fromMap(data);
  }

  /// Whether this phone number has used a "once per customer" code already (a cancelled or declined
  /// order doesn't count). Throws without internet.
  static Future<bool> used(String restaurantId, String code, String? phone) async {
    final number = PhoneUtils.toE164(phone);
    if (number == null) return false;
    await Backend.withUser();
    try {
      final d = await useDoc(restaurantId, code, number)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 10));
      final orderId = d.data()?['orderId'];
      return orderId is String && !await OrderRequests.isOff(orderId);
    } on FirebaseException catch (e) {
      // Used with this number on another login: only that login can read it.
      if (e.code == 'permission-denied') return true;
      rethrow;
    }
  }

  /// The codes every customer may see that work today; empty when they can't be loaded.
  static Future<List<PromoCode>> public(Restaurant r) async {
    if (!Backend.isConfigured || !available(r)) return const [];
    try {
      final q = await _col
          .where('restaurantId', isEqualTo: r.restaurantId)
          .where('isPublic', isEqualTo: true)
          .where('isActive', isEqualTo: true)
          .get()
          .timeout(const Duration(seconds: 10));
      final now = DateTime.now();
      return [
        for (final p in _list(q))
          if (p.endsAt == null || now.isBefore(p.endsAt!)) p,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// All of the owner's codes, followed live.
  static Stream<List<PromoCode>> watch(String restaurantId) =>
      _col.where('restaurantId', isEqualTo: restaurantId).snapshots().map(_list);

  static Future<void> save(PromoCode p) =>
      _col.doc(PromoCode.docId(p.restaurantId, p.code)).set({...p.toMap(), 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> setActive(PromoCode p, bool active) => _col.doc(PromoCode.docId(p.restaurantId, p.code)).update({
    'isActive': active,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  static Future<void> delete(PromoCode p) => _col.doc(PromoCode.docId(p.restaurantId, p.code)).delete();
}
