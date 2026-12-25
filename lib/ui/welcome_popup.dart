import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'app_sounds.dart';
import 'mode_switch.dart';
import 'theme.dart';

/// The welcome popup: once each time the app opens, and after an owner's or administrator's login.
/// It springs in over a blurred backdrop with a drawn picture (steam rising from a bowl, or the
/// shop / shield with orbiting sparkles), the greeting typed out letter by letter, and three
/// feature rows sliding in one after another.
class WelcomePopup {
  WelcomePopup._();

  static final _shown = <AppMode>{};

  /// Widget tests and "already shown since the app opened" skip it.
  static bool get inTests => kIsWeb ? false : Platform.environment.containsKey('FLUTTER_TEST');

  /// Shows the welcome for [mode] once per app open; completes when it is closed.
  static Future<void> showOnce(BuildContext context, AppMode mode, {String name = ''}) async {
    if (inTests || !_shown.add(mode) || !context.mounted) return;
    AppSounds.welcome();
    await show(context, mode, name: name);
  }

  /// A fresh login always greets again.
  static void forget(AppMode mode) => _shown.remove(mode);

  static Future<void> show(BuildContext context, AppMode mode, {String name = ''}) => showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Close'),
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 520),
    pageBuilder: (_, _, _) => _WelcomeCard(mode: mode, name: name),
    transitionBuilder: (_, a, _, child) {
      final spring = CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween(begin: 0.82, end: 1.0).animate(spring),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(spring),
            child: child,
          ),
        ),
      );
    },
  );

  /// The greeting by the time of day in Pakistan.
  static String greeting(DateTime now) {
    final h = now.toUtc().add(const Duration(hours: 5)).hour;
    if (h >= 5 && h < 12) return tr('Good morning');
    if (h >= 12 && h < 17) return tr('Good afternoon');
    return tr('Good evening');
  }
}

class _Feature {
  const _Feature(this.icon, this.text);
  final IconData icon;
  final String text;
}

class _WelcomeCard extends StatefulWidget {
  const _WelcomeCard({required this.mode, required this.name});

  final AppMode mode;
  final String name;

  @override
  State<_WelcomeCard> createState() => _WelcomeCardState();
}

class _WelcomeCardState extends State<_WelcomeCard> with TickerProviderStateMixin {
  /// The text and rows (plays once).
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  /// The picture's steam and sparkles (loops while open).
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations) {
        _intro.value = 1;
      } else {
        _intro.forward();
        _loop.repeat();
      }
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _part(double from, double to) => ((_intro.value - from) / (to - from)).clamp(0.0, 1.0);

  String get _title => switch (widget.mode) {
    AppMode.customer => '${WelcomePopup.greeting(DateTime.now())}! 👋',
    AppMode.owner => trf('Welcome back, {name}!', {'name': widget.name.isEmpty ? tr('chef') : widget.name}),
    AppMode.admin => tr('Welcome, Administrator'),
  };

  String get _subtitle => switch (widget.mode) {
    AppMode.customer => tr('Hungry? The best food in your city is a few taps away.'),
    AppMode.owner => tr('Your kitchen is open for business. Let’s get cooking!'),
    AppMode.admin => tr('Everything in City Food Cart, in your hands.'),
  };

  List<_Feature> get _features => switch (widget.mode) {
    AppMode.customer => [
      _Feature(Icons.restaurant_menu, tr('Menus and prices from restaurants near you')),
      _Feature(Icons.delivery_dining, tr('Order and follow it live, step by step')),
      _Feature(Icons.star_rounded, tr('Rate your favourites after delivery')),
    ],
    AppMode.owner => [
      _Feature(Icons.receipt_long_outlined, tr('New orders arrive with a sound')),
      _Feature(Icons.two_wheeler, tr('Pick a rider and send details in one tap')),
      _Feature(Icons.local_offer_outlined, tr('See your sales and best sellers')),
    ],
    AppMode.admin => [
      _Feature(Icons.storefront_outlined, tr('Approve restaurants and riders')),
      _Feature(Icons.location_city_outlined, tr('Manage cities and categories')),
      _Feature(Icons.newspaper, tr('Post news for everyone')),
    ],
  };

  LinearGradient get _gradient => switch (widget.mode) {
    AppMode.admin => ModeSwitch.adminGradient,
    AppMode.owner => AppGradients.header,
    AppMode.customer => AppGradients.splash,
  };

  String get _button => switch (widget.mode) {
    AppMode.customer => tr('Let’s eat!'),
    AppMode.owner => tr('Open my kitchen'),
    AppMode.admin => tr('Let’s go'),
  };

  @override
  Widget build(BuildContext context) {
    final width = math.min(MediaQuery.sizeOf(context).width - 40, 400.0);
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: width,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: AnimatedBuilder(
            animation: Listenable.merge([_intro, _loop]),
            builder: (context, _) {
              final typed = _part(0.12, 0.55);
              final title = _title;
              final shown = title.characters.take((title.characters.length * typed).ceil()).toString();
              final sub = Curves.easeOut.transform(_part(0.45, 0.7));
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The picture on the gradient.
                  Container(
                    height: 170,
                    decoration: BoxDecoration(gradient: _gradient),
                    child: CustomPaint(
                      painter: _WelcomeArt(
                        mode: widget.mode,
                        loop: _loop.value,
                        pop: Curves.elasticOut.transform(_part(0, 0.5)),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Typed out, with a blinking caret while typing.
                        Text.rich(
                          TextSpan(
                            text: shown,
                            children: [
                              if (typed < 1)
                                TextSpan(
                                  text: '|',
                                  style: TextStyle(
                                    color: AppColors.primary.withValues(alpha: (_loop.value * 4 % 1) < 0.5 ? 1 : 0),
                                  ),
                                ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Opacity(
                          opacity: sub,
                          child: Transform.translate(
                            offset: Offset(0, 10 * (1 - sub)),
                            child: Text(
                              _subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15, height: 1.4, color: AppColors.textSecondary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        for (final (i, f) in _features.indexed) _row(f, _part(0.6 + i * 0.1, 0.8 + i * 0.1)),
                        const SizedBox(height: 18),
                        Opacity(
                          opacity: _part(0.85, 1),
                          child: Transform.scale(
                            scale: 0.9 + 0.1 * Curves.easeOutBack.transform(_part(0.85, 1)),
                            child: FilledButton(
                              style: gradientButtonStyle(_gradient, minimumSize: const Size.fromHeight(50)),
                              onPressed: () => Navigator.of(context).pop(),
                              child: OneLineText(
                                _button,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(_Feature f, double t) {
    final v = Curves.easeOutCubic.transform(t);
    return Opacity(
      opacity: v,
      child: Transform.translate(
        offset: Offset(40 * (1 - v), 0),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Icon(f.icon, size: 20, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(f.text, style: TextStyle(fontSize: 14, color: AppColors.textPrimary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The popup's picture, drawn in code (no image files): a steaming bowl for customers, the shop or
/// the shield in a glowing circle for owners and administrators, with sparkles circling round.
class _WelcomeArt extends CustomPainter {
  _WelcomeArt({required this.mode, required this.loop, required this.pop});

  final AppMode mode;

  /// 0..1, repeating.
  final double loop;

  /// The spring-in of the picture, 0..1 (can overshoot).
  final double pop;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 6);
    final white = Paint()..color = Colors.white;

    // Soft circles in the background.
    final soft = Paint()..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(Offset(size.width * 0.12, size.height * 0.2), 46, soft);
    canvas.drawCircle(Offset(size.width * 0.9, size.height * 0.85), 60, soft);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.12), 18, soft);

    // Sparkles circling round.
    for (var i = 0; i < 6; i++) {
      final a = (loop + i / 6) * 2 * math.pi;
      final r = 72.0 + 6 * math.sin(a * 2);
      final p = c + Offset(math.cos(a) * r * 1.5, math.sin(a) * r * 0.55);
      _sparkle(canvas, p, 3.5 + 2 * (0.5 + 0.5 * math.sin(a * 3)), Colors.white.withValues(alpha: 0.85));
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(pop.clamp(0.0, 1.3));
    if (mode == AppMode.customer) {
      _bowl(canvas, white);
    } else {
      // Glow and disc.
      canvas.drawCircle(Offset.zero, 54, Paint()..color = Colors.white.withValues(alpha: 0.18));
      canvas.drawCircle(Offset.zero, 42, white);
      final icon = mode == AppMode.owner ? Icons.storefront : Icons.admin_panel_settings_outlined;
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontSize: 46,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            color: AppColors.primary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }
    canvas.restore();
  }

  void _bowl(Canvas canvas, Paint white) {
    // Steam: three wavy lines rising and fading.
    for (var i = 0; i < 3; i++) {
      final t = (loop + i / 3) % 1;
      final x = -22.0 + i * 22;
      final path = Path()..moveTo(x, -8 - 30 * t);
      for (var k = 1; k <= 4; k++) {
        final y = -8 - 30 * t - k * 9;
        path.quadraticBezierTo(x + (k.isOdd ? 7 : -7), y + 4.5, x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9 * (1 - t))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    // Bowl.
    final bowl = Path()
      ..moveTo(-60, 0)
      ..lineTo(60, 0)
      ..quadraticBezierTo(56, 44, 0, 48)
      ..quadraticBezierTo(-56, 44, -60, 0)
      ..close();
    canvas.drawPath(bowl, white);
    // Rice on top and a stripe on the bowl.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 0), width: 120, height: 18),
      Paint()..color = const Color(0xFFFFE9B8),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-52, 16)
        ..quadraticBezierTo(0, 24, 52, 16),
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    // Base.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 52), width: 50, height: 9),
        const Radius.circular(5),
      ),
      white,
    );
  }

  void _sparkle(Canvas canvas, Offset p, double r, Color color) {
    final path = Path()
      ..moveTo(p.dx, p.dy - r * 2)
      ..quadraticBezierTo(p.dx, p.dy, p.dx + r * 2, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r * 2)
      ..quadraticBezierTo(p.dx, p.dy, p.dx - r * 2, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r * 2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WelcomeArt old) => old.loop != loop || old.pop != pop || old.mode != mode;
}
