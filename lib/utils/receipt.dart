import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/order_requests.dart';
import 'formatters.dart';

/// What a bill shows, made from the order the restaurant got. Orders from older versions of the app
/// have no price per line: then only the dishes and the total are shown.
class Receipt {
  const Receipt({
    required this.restaurant,
    this.address,
    this.phone,
    this.code,
    this.date,
    this.customer,
    required this.lines,
    required this.subtotal,
    this.discount = 0,
    this.discountName,
    this.deliveryFee,
    this.isDelivery = false,
    required this.total,
    this.payment,
    this.delivered = false,
  });

  final String restaurant;
  final String? address;
  final String? phone;
  final String? code;
  final DateTime? date;
  final String? customer;

  /// (dish and how many, what they cost together).
  final List<(String, double?)> lines;
  final double subtotal;
  final double discount;
  final String? discountName;

  /// Null when the restaurant said it on WhatsApp.
  final double? deliveryFee;
  final bool isDelivery;
  final double total;
  final String? payment;
  final bool delivered;

  /// Only for orders the restaurant took.
  static bool canShow(OrderRequest o) => o.isConfirmed || o.isReady || o.isDelivered;

  factory Receipt.of(OrderRequest o, {String? phone, Restaurant? restaurant}) {
    String? text(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
    final priced = o.linePrices.length == o.lines.length && o.linePrices.isNotEmpty;
    return Receipt(
      restaurant: o.restaurantName,
      address: restaurant == null
          ? null
          : text(
              {
                for (final s in [restaurant.address, restaurant.area, restaurant.cityName]) ?text(s),
              }.join(', '),
            ),
      phone: text(restaurant?.phoneNumber) ?? text(phone),
      code: text(o.pickupCode),
      date: o.createdAt,
      customer: text(o.customerName),
      lines: [for (final (i, l) in o.lines.indexed) (l, priced && o.linePrices[i] > 0 ? o.linePrices[i] : null)],
      subtotal: o.subtotal,
      discount: o.discount,
      discountName: o.usesReward ? tr('Reward card') : text(o.promoCode),
      deliveryFee: o.isDelivery ? o.deliveryFee : null,
      isDelivery: o.isDelivery,
      total: o.toPay,
      payment: o.payment,
      delivered: o.isDelivered,
    );
  }

  /// "City-Food-Cart-HFC-4821.png".
  String get fileName {
    final name = restaurant.replaceAll(RegExp('[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    return '${['City-Food-Cart', if (name.isNotEmpty) name, ?code].join('-')}.png';
  }

  /// "Total: Rs. 950 (with delivery Rs. 50)" for the restaurant and the rider.
  static String totalLine(OrderRequest o) {
    final total = trf('Total: {amount}', {'amount': Formatters.pkr(o.toPay)});
    final fee = o.deliveryFee ?? 0;
    return fee <= 0 ? total : '$total ${trf('(with delivery {amount})', {'amount': Formatters.pkr(fee)})}';
  }
}
