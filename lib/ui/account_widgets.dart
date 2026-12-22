import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../repositories/backend.dart';
import '../repositories/last_order.dart';
import '../utils/contact.dart';
import 'account_screen.dart';
import 'rider_safety_dialogs.dart';
import 'theme.dart';

/// Small pieces shared by the account screens and the Profile tab.

void showAccountSnack(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// "Log in first" with a button that opens the account screen.
Future<void> askToLogIn(BuildContext context, String message) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.account_circle_outlined),
        title: Text(tr('Log in first')),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              AccountScreen.open(context);
            },
            child: OneLineText(tr('Log in / Sign up')),
          ),
        ],
      ),
    );

/// The profile photo (base64 JPEG) in a circle, else the name's initials, else a person icon.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.photo, this.name, this.size = 86});

  final String? photo;
  final String? name;
  final double size;

  static Uint8List? decode(String? base64) {
    if (base64 == null || base64.isEmpty) return null;
    try {
      return base64Decode(base64);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = decode(photo);
    final initials = UserProfile.initials(name);
    Widget inner;
    if (bytes != null) {
      inner = Image.memory(bytes, fit: BoxFit.cover, width: size, height: size, gaplessPlayback: true,
          errorBuilder: (_, _, _) => Icon(Icons.person, size: size * 0.5, color: Colors.white));
    } else if (initials.isNotEmpty) {
      inner = Center(
        child: Text(initials,
            style: TextStyle(color: Colors.white, fontSize: size * 0.36, fontWeight: FontWeight.bold)),
      );
    } else {
      inner = Icon(Icons.person, size: size * 0.5, color: Colors.white);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.button,
        border: Border.all(color: AppColors.surface, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );
  }
}

/// A saved rider: their contact buttons, or "not available" when the profile is hidden or gone.
Future<void> showRiderContact(BuildContext context, String riderId) async {
  DeliveryRider? rider;
  if (Backend.isConfigured) {
    try {
      final doc = await Backend.db.collection(Backend.riders).doc(riderId).get();
      final data = doc.data();
      if (data != null) {
        final r = DeliveryRider.fromMap(doc.id, data);
        if (r.isVerified && r.isAvailable && r.publicContactConsent && !r.deactivatedByAdmin) rider = r;
      }
    } catch (_) {
      // hidden profiles can't be read
    }
  }
  if (!context.mounted) return;
  final r = rider;
  if (r == null) {
    showAccountSnack(context, tr('This rider isn’t available right now.'));
    return;
  }
  final areas = r.serviceAreas.isEmpty ? (r.cityName ?? '') : r.serviceAreas.join(', ');
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(r.riderName ?? tr('Rider')),
      content: Text([
        if (areas.isNotEmpty) trf('Delivers in: {areas}', {'areas': areas}),
        if (r.workingHours != null && r.workingHours!.isNotEmpty) trf('Hours: {hours}', {'hours': r.workingHours}),
      ].join('\n')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Close'))),
        if (r.phoneNumber != null && r.phoneNumber!.isNotEmpty)
          TextButton.icon(
            onPressed: () => RiderSafetyDialogs.beforeContact(context, () => Contact.dial(context, r.phoneNumber)),
            icon: const Icon(Icons.call),
            label: OneLineText(tr('Call')),
          ),
        if (r.whatsappNumber != null && r.whatsappNumber!.isNotEmpty)
          FilledButton.icon(
            onPressed: () => RiderSafetyDialogs.beforeContact(context, () async {
              await LastOrder.instance.load();
              if (!context.mounted) return;
              await Contact.whatsApp(
                  context,
                  r.whatsappNumber,
                  Contact.riderMessage(r.serviceAreas.isNotEmpty ? r.serviceAreas.first : (r.cityName ?? '')) +
                      LastOrder.instance.pickupLine(DateTime.now()));
            }),
            icon: const Icon(Icons.chat),
            label: const OneLineText('WhatsApp'),
          ),
      ],
    ),
  );
}
