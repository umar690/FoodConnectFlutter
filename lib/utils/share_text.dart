import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import 'formatters.dart';
import 'opening_hours.dart';

/// Share a restaurant or rider as a short text message (WhatsApp, SMS, …) through the phone's
/// share sheet. Only details already shown publicly in the app are shared.
class ShareText {
  ShareText._();

  static String get footer => tr('Found on City Food Cart');

  static Future<void> shareRestaurant(BuildContext context, Restaurant r) => _send(
        context,
        restaurantText(footer, r.restaurantName, r.category, Formatters.locationLine(r),
            OpeningHours.formatRange(r.openingTime, r.closingTime), r.phoneNumber, r.whatsappNumber),
        trf('Share {name}', {'name': r.restaurantName ?? ''}),
      );

  static Future<void> shareRider(BuildContext context, DeliveryRider r) => _send(
        context,
        riderText(footer, r.riderName, r.vehicleType, r.cityName, r.serviceAreas, r.phoneNumber, r.whatsappNumber),
        trf('Share rider {name}', {'name': r.riderName ?? ''}),
      );

  /// The message for a restaurant; empty details are left out.
  static String restaurantText(String footer, String? name, String? category, String? location, String? hours,
      String? phone, String? whatsapp) {
    final sb = StringBuffer();
    _line(sb, '🍽️ ', name);
    _line(sb, '', category);
    _line(sb, '📍 ', location);
    _line(sb, '🕒 ', hours);
    _line(sb, '📞 ', phone);
    if (whatsapp != null && whatsapp.trim() != (phone ?? '').trim()) _line(sb, '💬 WhatsApp: ', whatsapp);
    sb
      ..write('\n')
      ..write(footer);
    return sb.toString();
  }

  /// The message for a rider; empty details are left out.
  static String riderText(String footer, String? name, String? vehicle, String? city, List<String>? areas,
      String? phone, String? whatsapp) {
    final sb = StringBuffer();
    _line(sb, '🛵 ', name);
    final noCity = city == null || city.trim().isEmpty;
    final noVehicle = vehicle == null || vehicle.trim().isEmpty;
    _line(sb, '', noCity ? vehicle : noVehicle ? city : '$vehicle · $city');
    if (areas != null && areas.isNotEmpty) _line(sb, '📍 ', areas.join(', '));
    _line(sb, '📞 ', phone);
    if (whatsapp != null && whatsapp.trim() != (phone ?? '').trim()) _line(sb, '💬 WhatsApp: ', whatsapp);
    sb
      ..write('\n')
      ..write(footer);
    return sb.toString();
  }

  static void _line(StringBuffer sb, String prefix, String? value) {
    if (value == null || value.trim().isEmpty) return;
    sb
      ..write(prefix)
      ..write(value.trim())
      ..write('\n');
  }

  static Future<void> _send(BuildContext context, String text, String title) async {
    // iPad needs to know where to anchor the share popover.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await SharePlus.instance.share(ShareParams(text: text, title: title, sharePositionOrigin: origin));
    } catch (_) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('No app to share with')), duration: const Duration(seconds: 2)));
    }
  }
}
