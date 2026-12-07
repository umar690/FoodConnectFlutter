import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// Registration, administrator login and About.
class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  /// Shown under the list; keep in step with `version:` in pubspec.yaml.
  static const version = '1.0.0';

  void _comingIn(BuildContext context, int phase) =>
      toast(context, 'This feature is being built in Phase $phase.');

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

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: ListTile(
            leading: CircleAvatar(
                backgroundColor: AppColors.primaryContainer, child: Icon(icon, color: AppColors.primary)),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );
    return ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
      option(Icons.storefront, 'Register Your Restaurant', 'Submit your restaurant for approval',
          () => _comingIn(context, 3)),
      option(Icons.two_wheeler, 'Register as a Delivery Rider', 'Offer delivery services in your city',
          () => _comingIn(context, 3)),
      option(Icons.lock_outline, 'Administrator Login', 'For FoodConnect Pakistan staff',
          () => _comingIn(context, 4)),
      option(Icons.info_outline, 'About FoodConnect Pakistan', 'How the app works', () => _about(context)),
      const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Version $version',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
      ),
    ]);
  }
}
