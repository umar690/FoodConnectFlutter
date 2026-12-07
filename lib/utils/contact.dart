import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import 'phone_utils.dart';

/// Opens the phone dialer, WhatsApp and maps. Nothing is sent automatically: each action opens
/// another app where the user decides.
class Contact {
  Contact._();

  static const restaurantMessage = 'Assalam-o-Alaikum, I found your restaurant on FoodConnect Pakistan. '
      'I would like to inquire about your menu. Please share availability and delivery details.';

  static String itemMessage(String? itemName) =>
      'Assalam-o-Alaikum, I found your restaurant on FoodConnect Pakistan. I would like to inquire about '
      '${itemName ?? 'your menu'}. Please share availability and delivery details.';

  static String riderMessage(String area) =>
      'Assalam-o-Alaikum, I found your contact on FoodConnect Pakistan. I need food delivery service in $area. '
      'Please let me know your availability and charges.';

  static void _toast(BuildContext context, String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Opens the dialer with the number filled in.
  static Future<void> dial(BuildContext context, String? phone) async {
    final e164 = PhoneUtils.toE164(phone);
    if (e164 == null) return _toast(context, 'This phone number is not valid.');
    if (!await _open(Uri(scheme: 'tel', path: e164)) && context.mounted) {
      _toast(context, 'No phone app found on this device.');
    }
  }

  /// Opens a WhatsApp chat with a pre-filled message (the WhatsApp app, or WhatsApp Web).
  static Future<void> whatsApp(BuildContext context, String? phone, String message) async {
    final digits = PhoneUtils.toInternationalDigits(phone);
    if (digits == null) return _toast(context, 'This phone number is not valid.');
    final uri = Uri.https('wa.me', '/$digits', {'text': message});
    if (!await _open(uri) && context.mounted) _toast(context, 'WhatsApp is not available on this device.');
  }

  /// The restaurant on Google Maps (the app if installed, else the browser): its saved
  /// coordinates, or a search for its address.
  static Future<void> openMap(BuildContext context, Restaurant r) async {
    final query = r.hasLocation
        ? '${r.latitude.toStringAsFixed(6)},${r.longitude.toStringAsFixed(6)}'
        : [r.restaurantName, r.address, r.area, r.cityName, 'Pakistan']
            .where((p) => p != null && p.trim().isNotEmpty)
            .map((p) => p!.trim())
            .join(', ');
    await _openMapsSearch(context, query);
  }

  /// A Google Maps search such as "restaurants in Hasilpur, Pakistan".
  static Future<void> nearbySearch(BuildContext context, String query) => _openMapsSearch(context, query);

  static Future<void> _openMapsSearch(BuildContext context, String query) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
    if (!await _open(uri) && context.mounted) _toast(context, 'No maps app or browser found on this device.');
  }
}
