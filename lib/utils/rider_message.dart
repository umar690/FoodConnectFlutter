import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/order_requests.dart';
import 'contact.dart';
import 'formatters.dart';
import 'payment.dart';

/// The WhatsApp message a restaurant sends the rider: where to collect the food, where to take it
/// (both with a directions link) and what's in the order.
class RiderMessage {
  RiderMessage._();

  /// [ready]: the food can be collected now. Otherwise [readyBy] is when it should be ready, if known.
  static String build(OrderRequest o, Restaurant r, {required bool ready, String? readyBy}) {
    String? text(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
    final name = text(r.restaurantName) ?? o.restaurantName;
    final place = [text(r.address), text(r.area), text(r.cityName)].nonNulls.toSet().join(', ');
    final address = text(o.deliveryAddress);
    return [
      trf('🛵 Delivery for order {code} from {restaurant}', {'code': o.pickupCode ?? '', 'restaurant': name}),
      if (ready)
        tr('✅ The food is ready. Please collect it now.')
      else if (readyBy != null)
        trf('⏳ The food will be ready by {time}.', {'time': readyBy})
      else
        tr('⏳ The food is being prepared.'),
      '',
      '*${tr('COLLECT FROM')}*',
      '🏪 $name',
      if (place.isNotEmpty) place,
      Contact.directionsLink(
        r.hasLocation ? Contact.latLng(r.latitude, r.longitude) : Contact.addressQuery([name, place].join(', ')),
      ),
      if (text(r.phoneNumber) != null) '📞 ${text(r.phoneNumber)}',
      '',
      '*${tr('DELIVER TO')}*',
      if (text(o.customerName) != null) '👤 ${text(o.customerName)}',
      if (text(o.customerPhone) != null) '📞 ${text(o.customerPhone)}',
      if (address != null) '📍 $address',
      if (o.pin != null) ...[
        tr('📌 Exact location shared by the customer:'),
        Contact.directionsLink(o.pin!),
      ] else if (address != null)
        Contact.directionsLink(Contact.addressQuery(address, city: r.cityName))
      else
        tr('📍 No address given. Ask the restaurant or call the customer.'),
      if (text(o.note) != null) '📝 ${text(o.note)}',
      '',
      '*${tr('ORDER')}*',
      ...o.lines.map((l) => '• $l'),
      trf('Total: {amount}', {'amount': Formatters.pkr(o.total)}),
      ?Payment.line(o.payment),
    ].join('\n').trim();
  }
}
