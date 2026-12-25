import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'food_art.dart';
import 'theme.dart';

/// Explains why the app needs the location, just before the phone asks for it.
class LocationIntroScreen extends StatelessWidget {
  const LocationIntroScreen({super.key});

  static Future<void> show(BuildContext context) => Navigator.push<void>(
    context,
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => const LocationIntroScreen()),
  );

  @override
  Widget build(BuildContext context) {
    Widget reason(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceVariant),
            child: Icon(icon, size: 24, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Expanded(child: Center(child: FoodArt(FoodArt.map, size: 240))),
                          const SizedBox(height: 20),
                          Text(
                            tr('Allow location access on the next screen for:'),
                            style: TextStyle(
                              fontSize: 23,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          reason(Icons.search, tr('Finding the restaurants in your city')),
                          reason(
                            Icons.delivery_dining_outlined,
                            tr('Helping the rider reach you, when you add your location to an order'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.outline),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: FilledButton(
                style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(50)),
                onPressed: () => Navigator.pop(context),
                child: OneLineText(tr('Continue')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
