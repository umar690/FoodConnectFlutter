import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/registration_repository.dart';
import 'admin_login_screen.dart';
import 'owner_screen.dart';
import 'restaurant_registration_screen.dart';
import 'rider_registration_screen.dart';
import 'settings_screen.dart';
import 'shell.dart';
import 'tap_guide.dart';
import 'theme.dart';

/// The "More" part of the Account tab: registration, the registrations made on this device, settings, administrator login and About.
class MoreOptions extends StatelessWidget {
  const MoreOptions({super.key});

  /// Shown under the list (see [SettingsScreen.version]).
  static const version = SettingsScreen.version;

  /// Shows whether the restaurant registered on this device is pending, approved or rejected.
  Future<void> _myRestaurantStatus(BuildContext context, String id) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    String message;
    try {
      final r = await RegistrationRepository.instance.myRestaurant(id);
      if (r == null) {
        message = tr('This registration no longer exists.');
        await MyRegistrations.instance.setRestaurantId(null);
      } else {
        final name = r.restaurantName ?? tr('Your restaurant');
        message = switch (r.approvalStatus) {
          Restaurant.statusApproved => trf('“{name}” is approved and visible in the app.', {'name': name}),
          Restaurant.statusRejected => trf('“{name}” was not approved. Please contact City Food Cart for details.', {'name': name}),
          _ => trf('“{name}” is waiting for approval.', {'name': name}),
        };
      }
    } catch (e) {
      message = trf('Couldn’t check the status: {error}', {'error': e});
    }
    if (!context.mounted) return;
    Navigator.pop(context); // the progress spinner
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('My Restaurant Registration')),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
          margin: const EdgeInsets.symmetric(vertical: 5),
          child: ListTile(
            leading: GradientIconCircle(icon),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );
    return ListenableBuilder(
      listenable: MyRegistrations.instance,
      builder: (context, _) {
        final mine = MyRegistrations.instance;
        final restaurantId = mine.restaurantId;
        return Column(children: [
          GuideTarget('more_guide', child: option(Icons.help_outline, tr('App guide in Urdu'), tr('Learn every button, step by step'),
              () => Shell.openGuide(context))),
          GuideTarget('more_restaurant', child: option(Icons.storefront, tr('Register Your Restaurant'), tr('Submit your restaurant for approval'),
              () => RestaurantRegistrationScreen.open(context))),
          if (restaurantId != null)
            option(Icons.fact_check_outlined, tr('My Restaurant Registration'), tr('Check your registration status'),
                () => _myRestaurantStatus(context, restaurantId)),
          GuideTarget('more_rider', child: option(Icons.two_wheeler, tr('Register as a rider'), tr('Offer delivery services in your city'),
              () => RiderRegistrationScreen.open(context))),
          GuideTarget('more_owner', child: option(Icons.restaurant_menu, tr('Restaurant owner login'), tr('Update your menu, prices and photos'),
              () => OwnerScreen.open(context))),
          option(Icons.settings_outlined, tr('Settings'), tr('Theme, your city, privacy and contact'),
              () => SettingsScreen.open(context)),
          option(Icons.lock_outline, tr('Administrator Login'), tr('For City Food Cart staff'),
              () => AdminLoginScreen.open(context)),
          option(Icons.info_outline, tr('About City Food Cart'), tr('How the app works'), () => SettingsScreen.showAbout(context)),
          Padding(
            padding: EdgeInsets.all(24),
            child: Text(trf('Version {version}', {'version': version}),
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        ]);
      },
    );
  }
}
