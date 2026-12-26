import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import 'phone_utils.dart';

/// Opens the phone dialer, WhatsApp and maps. Nothing is sent automatically: each action opens
/// another app where the user decides.
class Contact {
  Contact._();

  static String get restaurantMessage => tr('Assalam-o-Alaikum, I found your restaurant on City Food Cart. '
      'I would like to inquire about your menu. Please share availability and delivery details.');

  static String itemMessage(String? itemName) => itemName == null
      ? restaurantMessage
      : trf('Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to inquire about '
          '{item}. Please share availability and delivery details.', {'item': itemName});

  static String riderMessage(String area) => trf(
      'Assalam-o-Alaikum, I found your contact on City Food Cart. I need food delivery service in {area}. '
      'Please let me know your availability and charges.', {'area': area});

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
    if (e164 == null) return _toast(context, tr('This phone number is not valid.'));
    if (!await _open(Uri(scheme: 'tel', path: e164)) && context.mounted) {
      _toast(context, tr('No phone app found on this device.'));
    }
  }

  /// Opens a WhatsApp chat with a pre-filled message (the WhatsApp app, or WhatsApp Web).
  /// Returns whether WhatsApp (or its web page) opened.
  static Future<bool> whatsApp(BuildContext context, String? phone, String message) async {
    final digits = PhoneUtils.toInternationalDigits(phone);
    if (digits == null) {
      _toast(context, tr('This phone number is not valid.'));
      return false;
    }
    final uri = Uri.https('wa.me', '/$digits', {'text': message});
    if (await _open(uri)) return true;
    if (context.mounted) _toast(context, tr('WhatsApp is not available on this device.'));
    return false;
  }

  static bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String latLng(double lat, double lon) => '${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';

  /// The restaurant in a maps app: a labelled pin at its saved coordinates, or a search for its
  /// address. On Android any maps app can answer (geo: link); otherwise Google Maps (app or browser).
  static Future<void> openMap(BuildContext context, Restaurant r) async {
    final address = [r.restaurantName, r.address, r.area, r.cityName, 'Pakistan']
        .where((p) => p != null && p.trim().isNotEmpty)
        .map((p) => p!.trim())
        .join(', ');
    if (r.hasLocation) {
      final ll = latLng(r.latitude, r.longitude);
      final label = (r.restaurantName ?? '').replaceAll(RegExp(r'[()]'), '').trim();
      final geo = Uri.parse('geo:$ll?q=${Uri.encodeComponent(label.isEmpty ? ll : '$ll($label)')}');
      if (_isAndroid && await _open(geo)) return;
      if (!context.mounted) return;
      return _openMapsSearch(context, ll);
    }
    final geo = Uri.parse('geo:0,0?q=${Uri.encodeComponent(address)}');
    if (_isAndroid && await _open(geo)) return;
    if (!context.mounted) return;
    await _openMapsSearch(context, address);
  }

  /// A maps search such as "restaurants" around a city centre, or "restaurants in Hasilpur, Pakistan".
  static Future<void> nearbySearch(BuildContext context, String query, {double? lat, double? lon}) async {
    if (_isAndroid && lat != null && lon != null && (lat != 0 || lon != 0)) {
      final geo = Uri.parse('geo:${latLng(lat, lon)}?q=${Uri.encodeComponent(query)}');
      if (await _open(geo)) return;
    }
    if (!context.mounted) return;
    await _openMapsSearch(context, query);
  }

  /// A Google Maps link that shows the way to [destination]: an [addressQuery] or a [latLng].
  static String directionsLink(String destination) =>
      Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': destination}).toString();

  /// An address typed by a customer with the city and country added, so the search lands in the
  /// right place ("House 5, Model Town" → "..., Lahore, Pakistan").
  static String addressQuery(String address, {String? city}) {
    final a = address.trim();
    final c = (city ?? '').trim();
    final parts = [a, if (c.isNotEmpty && !a.toLowerCase().contains(c.toLowerCase())) c];
    if (!a.toLowerCase().contains('pakistan')) parts.add('Pakistan');
    return parts.join(', ');
  }

  /// A Google Maps link that opens at a [latLng].
  static String pinLink(String latLng) =>
      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': latLng}).toString();

  /// Where an order goes in a maps app: the exact [pin] (a [latLng]) if shared, else the address.
  static Future<void> openDelivery(BuildContext context, {String? pin, String? address, String? city}) async {
    if (pin == null) return openAddress(context, address ?? '', city: city);
    if (_isAndroid && await _open(Uri.parse('geo:$pin?q=$pin'))) return;
    if (!context.mounted) return;
    await _openMapsSearch(context, pin);
  }

  /// A customer's delivery address in a maps app.
  static Future<void> openAddress(BuildContext context, String address, {String? city}) async {
    final query = addressQuery(address, city: city);
    if (_isAndroid && await _open(Uri.parse('geo:0,0?q=${Uri.encodeComponent(query)}'))) return;
    if (!context.mounted) return;
    await _openMapsSearch(context, query);
  }

  static Future<void> _openMapsSearch(BuildContext context, String query) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
    if (!await _open(uri) && context.mounted) _toast(context, tr('No maps app or browser found on this device.'));
  }
}
