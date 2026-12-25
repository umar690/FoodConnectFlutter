import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'cart_mascot.dart';

/// City Food Cart splash: the smiling cart rolls in on red and blinks, then the name appears.
/// The phone's own start-up screen before it is the same plain red, so the two run together.
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run.isAnimating || _run.isCompleted) return;
    // "Reduce motion" on the phone: show the finished picture straight away.
    if (MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
    } else {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// 0 to 1 between two moments of the animation.
  double _part(double from, double to, Curve curve) => curve.transform(((_run.value - from) / (to - from)).clamp(0, 1));

  /// Two quick blinks once the cart has stopped.
  double get _eyes {
    for (final at in const [0.70, 0.84]) {
      final d = (_run.value - at).abs();
      if (d < 0.045) return d / 0.045;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    // Material gives the text its style (without it Flutter draws yellow debug underlines).
    return Material(
      color: CartMascot.red,
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, _) {
          final width = MediaQuery.sizeOf(context).width;
          return Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.translate(
                      offset: Offset(-(width / 2 + 100) * (1 - _part(0, 0.55, Curves.easeOutBack)), 0),
                      child: CartMascot(size: 180, eyes: _eyes),
                    ),
                    const SizedBox(height: 20),
                    _rise(
                      _part(0.38, 0.62, Curves.easeOut),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'city food cart',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _rise(
                      _part(0.46, 0.70, Curves.easeOut),
                      Text(
                        tr('PAKISTAN'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          letterSpacing: AppLanguage.instance.isUrdu ? 0 : 6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // A slow connection can keep this screen up for longer: show that it is working.
              Positioned(
                left: 0,
                right: 0,
                bottom: 64,
                child: Center(
                  child: Opacity(
                    opacity: _part(0.85, 1, Curves.easeOut),
                    child: const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static Widget _rise(double t, Widget child) => Opacity(
    opacity: t,
    child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
  );
}
