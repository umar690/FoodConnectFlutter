import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'app_sounds.dart';
import 'theme.dart';

/// Which app the phone shows: the customer app, a restaurant owner's app or the administrator's.
enum AppMode { customer, owner, admin }

/// The animated switch between the customer app and the owner's or administrator's app: the screen
/// fills with colour from the middle, the icon flips round (person, shop, shield), the title rises
/// in, and then the other app fades in as the only screen (Back doesn't return to the old one).
class ModeSwitch extends StatefulWidget {
  const ModeSwitch({super.key, required this.to, this.from = AppMode.customer, required this.name, required this.next});

  /// The app being opened, and the one being left.
  final AppMode to;
  final AppMode from;

  /// The restaurant's name (to the owner app), shown under the title.
  final String name;
  final WidgetBuilder next;

  /// The administrator's colours: deep navy into the theme colour.
  static LinearGradient get adminGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [const Color(0xFF141B33), const Color(0xFF2B3A67), AppColors.primaryDark],
  );

  static IconData iconOf(AppMode m) => switch (m) {
    AppMode.customer => Icons.person,
    AppMode.owner => Icons.storefront,
    AppMode.admin => Icons.admin_panel_settings_outlined,
  };

  static void go(
    BuildContext context, {
    required AppMode to,
    AppMode from = AppMode.customer,
    String name = '',
    required WidgetBuilder next,
  }) {
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => ModeSwitch(to: to, from: from, name: name, next: next),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
      (_) => false,
    );
  }

  @override
  State<ModeSwitch> createState() => _ModeSwitchState();
}

class _ModeSwitchState extends State<ModeSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // "Reduce motion": a short fade only.
      if (MediaQuery.of(context).disableAnimations) _c.duration = const Duration(milliseconds: 400);
      AppSounds.modeSwitch();
      _c.forward().whenComplete(_done);
    });
  }

  void _done() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (ctx, _, _) => widget.next(ctx),
        transitionsBuilder: (_, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(curved), child: child),
          );
        },
      ),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _part(double t, double from, double to) => ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final cover = math.sqrt(size.width * size.width + size.height * size.height);
    final title = switch (widget.to) {
      AppMode.owner => tr('Switching to your restaurant'),
      AppMode.admin => tr('Switching to Administrator'),
      AppMode.customer => tr('Back to City Food Cart'),
    };
    final sub = switch (widget.to) {
      AppMode.owner => widget.name,
      AppMode.admin => tr('Restaurants, riders, cities and news'),
      AppMode.customer => tr('Find food near you'),
    };
    final gradient = switch (widget.to) {
      AppMode.owner => AppGradients.header,
      AppMode.admin => ModeSwitch.adminGradient,
      AppMode.customer => AppGradients.splash,
    };
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // 1) colour fills from the middle, 2) the icon flips, 3) the title rises in.
          final fill = Curves.easeInOutCubic.transform(_part(t, 0, 0.45));
          final flip = Curves.easeInOut.transform(_part(t, 0.25, 0.7));
          final pop = Curves.elasticOut.transform(_part(t, 0.05, 0.6));
          final text = Curves.easeOut.transform(_part(t, 0.5, 0.85));
          final showNew = flip >= 0.5;
          final angle = showNew ? (1 - flip) * math.pi : flip * math.pi;
          final icon = ModeSwitch.iconOf(showNew ? widget.to : widget.from);
          return Stack(
            alignment: Alignment.center,
            children: [
              // The new app's colour, growing from the middle.
              Container(
                width: cover * fill,
                height: cover * fill,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
              ),
              // Soft rings behind the icon.
              for (final ring in [1.0, 0.6])
                Opacity(
                  opacity: (1 - _part(t, 0.3, 1)) * 0.35 * ring,
                  child: Container(
                    width: 120 + 160 * _part(t, 0.3, 1) * ring,
                    height: 120 + 160 * _part(t, 0.3, 1) * ring,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 0.6 + 0.4 * pop,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..rotateY(angle),
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(
                          icon,
                          size: 56,
                          // The shield in the administrator's navy, the others in the theme colour.
                          color: (showNew ? widget.to : widget.from) == AppMode.admin
                              ? const Color(0xFF2B3A67)
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: text,
                    child: Transform.translate(
                      offset: Offset(0, 24 * (1 - text)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                            if (sub.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                sub,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16),
                              ),
                            ],
                            const SizedBox(height: 22),
                            SizedBox(
                              width: 120,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: t,
                                  minHeight: 4,
                                  color: Colors.white,
                                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
