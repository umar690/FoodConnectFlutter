import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/registration_repository.dart';
import 'admin_login_screen.dart';
import 'restaurant_registration_screen.dart';
import 'rider_profile_screen.dart';
import 'rider_registration_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

/// Registration, the registrations made on this device, settings, administrator login and About.
class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  /// Shown under the list; keep in step with `version:` in pubspec.yaml.
  static const version = '1.0.0';

  void _about(BuildContext context) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('FoodConnect Pakistan'),
          content: const Text('FoodConnect Pakistan is a restaurant directory and delivery contact platform.\n\n'
              'Discover restaurants → view menus → contact the restaurant → arrange delivery directly.\n\n'
              'The app does not take orders, payments or bookings. Prices and availability are provided by '
              'restaurants; please confirm with the restaurant before ordering.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );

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
        message = 'This registration no longer exists.';
        await MyRegistrations.instance.setRestaurantId(null);
      } else {
        final name = r.restaurantName ?? 'Your restaurant';
        message = switch (r.approvalStatus) {
          Restaurant.statusApproved => '“$name” is approved and visible in the app.',
          Restaurant.statusRejected => '“$name” was not approved. Please contact FoodConnect Pakistan for details.',
          _ => '“$name” is waiting for approval.',
        };
      }
    } catch (e) {
      message = 'Couldn’t check the status: $e';
    }
    if (!context.mounted) return;
    Navigator.pop(context); // the progress spinner
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My Restaurant Registration'),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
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
        final riderId = mine.riderId;
        return ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
          option(Icons.storefront, 'Register Your Restaurant', 'Submit your restaurant for approval',
              () => RestaurantRegistrationScreen.open(context)),
          if (restaurantId != null)
            option(Icons.fact_check_outlined, 'My Restaurant Registration', 'Check your registration status',
                () => _myRestaurantStatus(context, restaurantId)),
          option(Icons.two_wheeler, 'Register as a Delivery Rider', 'Offer delivery services in your city',
              () => RiderRegistrationScreen.open(context)),
          if (riderId != null)
            option(Icons.manage_accounts_outlined, 'My Rider Profile', 'Hide, pause or delete your rider profile',
                () => RiderProfileScreen.open(context, riderId)),
          option(Icons.palette_outlined, 'Settings', 'Color theme and dark mode', () => SettingsScreen.open(context)),
          option(Icons.lock_outline, 'Administrator Login', 'For FoodConnect Pakistan staff',
              () => AdminLoginScreen.open(context)),
          option(Icons.info_outline, 'About FoodConnect Pakistan', 'How the app works', () => _about(context)),
          Padding(
            padding: EdgeInsets.all(24),
            child: Text('Version $version',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        ]);
      },
    );
  }
}
