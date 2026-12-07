import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Brand splash: orange gradient with soft circles, logo, name and tagline.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    // Material gives the text its style (without it Flutter draws yellow debug underlines).
    return Material(child: _content());
  }

  Widget _content() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [AppColors.primaryLight, AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(top: -100, right: -120, child: _circle(320, 0x1F)),
          Positioned(bottom: -90, left: -90, child: _ring(260)),
          Positioned(bottom: 120, right: -40, child: _circle(140, 0x14)),
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: SizedBox(
                    width: 110,
                    height: 110,
                    child: Icon(Icons.restaurant_menu, size: 60, color: AppColors.primary),
                  ),
                ),
                SizedBox(height: 24),
                Text('FoodConnect',
                    style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                Text('PAKISTAN', style: TextStyle(color: Colors.white, fontSize: 16, letterSpacing: 6)),
                SizedBox(height: 20),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text('Discover Restaurants. Explore Menus. Connect Directly.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 15)),
                ),
                SizedBox(height: 40),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _circle(double size, int alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Color.fromARGB(alpha, 255, 255, 255), shape: BoxShape.circle),
      );

  static Widget _ring(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x1AFFFFFF), width: 24),
        ),
      );
}
