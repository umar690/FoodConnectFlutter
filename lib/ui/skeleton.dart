import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'theme.dart';

/// What is being loaded, so the grey shapes match the real content that replaces them.
/// The Android app's SkeletonView draws the same shapes.
enum SkeletonKind {
  /// Full-width restaurant cards with a cover photo.
  restaurants,

  /// Cards with a round icon and two lines (orders, favourites, admin lists).
  rows,

  /// Dishes: a square photo, name, description and price.
  menu,

  /// A restaurant page: cover, title, buttons, then dishes.
  details,

  /// A person's page: round photo, name, then boxes.
  profile,

  /// Labels with text boxes.
  form,

  /// Cards with a round photo, lines and two buttons.
  riders,

  /// Cards with a title and a few lines of text.
  news,

  /// Home: restaurant cards side by side.
  strip,

  /// Home: dish cards side by side.
  dishes,

  /// Three square photos in a row.
  grid,
}

/// Grey shapes with a soft moving shine, shown while something loads for the first time.
/// Fills the screen when its height is limited; inside a list it is [count] items high.
class Skeleton extends StatefulWidget {
  const Skeleton(this.kind, {super.key, this.count = 3});

  final SkeletonKind kind;
  final int count;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Animations turned off on the phone: the shapes stay, without the shine.
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _shine.stop();
      _shine.value = 0;
    } else if (!_shine.isAnimating) {
      _shine.repeat();
    }
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: tr('Loading…'),
      // Fades in, so a very quick load doesn't flash.
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: _still ? 0 : 220),
        builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
        child: RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, box) {
              final fill = box.hasBoundedHeight;
              return CustomPaint(
                size: Size(
                  box.maxWidth,
                  fill ? box.maxHeight : SkeletonShapes.heightOf(widget.kind, box.maxWidth, widget.count),
                ),
                painter: _SkeletonPainter(
                  kind: widget.kind,
                  shine: _shine,
                  fill: fill,
                  rtl: rtl,
                  card: AppColors.surface,
                  bone: AppColors.outline,
                  light: Color.lerp(AppColors.outline, Colors.white, AppColors.isDark ? .14 : .6)!,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Where the shapes go. Kept apart from the painting so it can be tested.
class SkeletonShapes {
  SkeletonShapes(this.w);

  final double w;
  final cards = <RRect>[];
  final bones = <RRect>[];

  void _card(double x, double y, double width, double height) =>
      cards.add(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), const Radius.circular(16)));

  void _bone(double x, double y, double width, double height, [double r = 6]) =>
      bones.add(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), Radius.circular(r)));

  static const _long = [.58, .44, .66, .5];
  static const _short = [.36, .5, .3, .42];

  static double _header(SkeletonKind kind, bool fill) => switch (kind) {
    SkeletonKind.details => 420,
    SkeletonKind.profile => 200,
    SkeletonKind.menu => fill ? 52 : 0,
    SkeletonKind.form => fill ? 12 : 0,
    SkeletonKind.restaurants || SkeletonKind.rows || SkeletonKind.riders || SkeletonKind.news => fill ? 6 : 0,
    _ => 0,
  };

  static double _itemHeight(SkeletonKind kind, double w) => switch (kind) {
    SkeletonKind.restaurants => 360,
    SkeletonKind.rows => 82,
    SkeletonKind.menu || SkeletonKind.details => 84,
    SkeletonKind.profile => 108,
    SkeletonKind.form => 88,
    SkeletonKind.riders => 172,
    SkeletonKind.news => 124,
    SkeletonKind.strip => 240,
    SkeletonKind.dishes => 146,
    SkeletonKind.grid => (w - 8) / 3 + 4,
  };

  static bool _oneLine(SkeletonKind kind) => kind == SkeletonKind.strip || kind == SkeletonKind.dishes;

  /// Height of [count] items inside a scrolling page. The side-by-side kinds are one line high.
  static double heightOf(SkeletonKind kind, double w, int count) =>
      _header(kind, false) + _itemHeight(kind, w) * (_oneLine(kind) ? 1 : count);

  /// Shapes for [height]; items that start below it are left out.
  static SkeletonShapes of(SkeletonKind kind, double w, double height, {required bool fill}) {
    final s = SkeletonShapes(w);
    if (w <= 0) return s;
    s._top(kind, fill);
    final item = _itemHeight(kind, w);
    var i = 0;
    for (var y = _header(kind, fill); y < height - 1; y += item) {
      s._item(kind, i++, y);
      if (_oneLine(kind)) break;
    }
    return s;
  }

  void _top(SkeletonKind kind, bool fill) {
    switch (kind) {
      case SkeletonKind.details:
        _bone(0, 0, w, 220, 0);
        _bone(16, 238, w * .6, 22);
        _bone(16, 270, w * .35, 13);
        _bone(16, 294, w * .75, 12);
        final half = (w - 44) / 2;
        _bone(16, 324, half, 46, 23);
        _bone(28 + half, 324, half, 46, 23);
        _bone(16, 392, w * .3, 16);
      case SkeletonKind.profile:
        _bone(w / 2 - 48, 24, 96, 96, 48);
        _bone(w * .3, 136, w * .4, 18);
        _bone(w * .36, 164, w * .28, 12);
      case SkeletonKind.menu when fill:
        _bone(16, 18, w * .5, 20);
      default:
        break;
    }
  }

  void _item(SkeletonKind kind, int i, double y) {
    final long = _long[i % 4], short = _short[i % 4];
    switch (kind) {
      case SkeletonKind.restaurants:
        _card(16, y + 6, w - 32, 348);
        bones.add(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(16, y + 6, w - 32, 140),
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
          ),
        );
        final inner = w - 60;
        _bone(30, y + 160, inner * long, 16);
        _bone(30, y + 184, inner * .3, 12);
        _bone(30, y + 210, inner * .8, 10);
        _bone(30, y + 229, inner * .55, 10);
        _bone(30, y + 248, inner * .45, 10);
        _bone(30, y + 270, 72, 22, 11);
        _bone(108, y + 270, 92, 22, 11);
        _bone(30, y + 304, inner, 38, 19);
      case SkeletonKind.rows:
        _card(12, y + 5, w - 24, 72);
        _bone(24, y + 19, 44, 44, 22);
        _bone(80, y + 24, (w - 104) * long, 14);
        _bone(80, y + 47, (w - 104) * short, 11);
      case SkeletonKind.menu || SkeletonKind.details:
        _bone(16, y + 10, 64, 64, 12);
        _bone(92, y + 14, (w - 108) * long, 14);
        _bone(92, y + 37, (w - 108) * .8, 10);
        _bone(92, y + 58, (w - 108) * .22, 13);
      case SkeletonKind.profile:
        _card(16, y + 6, w - 32, 96);
        _bone(32, y + 22, (w - 64) * short, 13);
        _bone(32, y + 47, (w - 64) * .9, 11);
        _bone(32, y + 70, (w - 64) * long, 11);
      case SkeletonKind.form:
        _bone(16, y + 4, w * short, 11);
        _bone(16, y + 24, w - 32, 50, 12);
      case SkeletonKind.riders:
        _card(16, y + 6, w - 32, 160);
        _bone(30, y + 20, 56, 56, 28);
        _bone(98, y + 24, (w - 128) * long, 15);
        _bone(98, y + 47, (w - 128) * short, 11);
        _bone(30, y + 88, (w - 60) * .7, 11);
        final half = (w - 70) / 2;
        _bone(30, y + 114, half, 38, 19);
        _bone(40 + half, y + 114, half, 38, 19);
      case SkeletonKind.news:
        _card(12, y + 6, w - 24, 112);
        _bone(26, y + 22, (w - 52) * long, 15);
        _bone(26, y + 48, (w - 52) * .95, 10);
        _bone(26, y + 67, (w - 52) * .85, 10);
        _bone(26, y + 90, (w - 52) * .25, 10);
      case SkeletonKind.strip:
        for (var x = 16.0; x < w; x += 220) {
          _card(x, y + 4, 208, 196);
          bones.add(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(x, y + 4, 208, 100),
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
            ),
          );
          _bone(x + 10, y + 116, 130, 13);
          _bone(x + 10, y + 137, 84, 10);
          _bone(x + 10, y + 160, 62, 22, 11);
          _bone(x + 78, y + 160, 76, 22, 11);
        }
      case SkeletonKind.dishes:
        for (var x = 16.0; x < w; x += 170) {
          _card(x, y + 4, 158, 134);
          _bone(x + 12, y + 18, 32, 32, 10);
          _bone(x + 12, y + 62, 104, 13);
          _bone(x + 12, y + 84, 78, 10);
          _bone(x + 12, y + 104, 90, 11);
        }
      case SkeletonKind.grid:
        final cell = (w - 8) / 3;
        for (var c = 0; c < 3; c++) {
          _bone(c * (cell + 4), y, cell, cell, 4);
        }
    }
  }
}

class _SkeletonPainter extends CustomPainter {
  _SkeletonPainter({
    required this.kind,
    required this.shine,
    required this.fill,
    required this.rtl,
    required this.card,
    required this.bone,
    required this.light,
  }) : super(repaint: shine);

  final SkeletonKind kind;
  final Animation<double> shine;
  final bool fill, rtl;
  final Color card, bone, light;

  SkeletonShapes? _shapes;
  Size? _for;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (_for != size) {
      _shapes = SkeletonShapes.of(kind, size.width, size.height, fill: fill);
      _for = size;
    }
    canvas.clipRect(Offset.zero & size);
    if (rtl) {
      // Urdu: everything mirrored, the shine too.
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final cardPaint = Paint()..color = card;
    for (final c in _shapes!.cards) {
      canvas.drawRRect(c, cardPaint);
    }
    // The band starts fully off one side and ends fully off the other.
    final w = size.width;
    final from = -1.1 * w, to = w + .3 * size.height;
    final band = Rect.fromLTWH(from + (to - from) * shine.value, 0, w, w * .3);
    final bonePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bone, light, bone],
      ).createShader(band);
    for (final b in _shapes!.bones) {
      canvas.drawRRect(b, bonePaint);
    }
  }

  @override
  bool shouldRepaint(_SkeletonPainter old) =>
      old.kind != kind ||
      old.fill != fill ||
      old.rtl != rtl ||
      old.card != card ||
      old.bone != bone ||
      old.light != light;
}
