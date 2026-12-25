import 'package:material_ui/material_ui.dart';

/// The City Food Cart logo: a food cart with a happy face. Drawn in code, so it is sharp at any
/// size; the app icons are made from this same drawing (tool/make_icons_test.dart).
class CartMascot extends StatelessWidget {
  final double size;

  /// 1 = eyes open, 0 = closed.
  final double eyes;

  const CartMascot({super.key, required this.size, this.eyes = 1});

  /// The logo's red. It stays the same whatever app colour the user picks.
  static const Color red = Color(0xFFDE1F33);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: CartMascotPainter(eyes: eyes),
  );
}

/// Draws the cart on a 100 × 100 grid, scaled to the given size. The background is left empty.
class CartMascotPainter extends CustomPainter {
  final double eyes;

  const CartMascotPainter({this.eyes = 1});

  static const _yellow = Color(0xFFFFC21A);
  static const _cream = Color(0xFFFFF0C2);
  static const _dark = Color(0xFF4A0E17);
  static const _cheek = Color(0xFFFFC9C2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    Paint fill(Color c) => Paint()..color = c;
    final white = fill(Colors.white);

    // Handle
    canvas.drawPath(
      Path()
        ..moveTo(83, 60)
        ..lineTo(89, 60)
        ..cubicTo(93, 60, 95, 57, 95, 53),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    // Wheels
    for (final x in const [33.0, 67.0]) {
      canvas.drawCircle(Offset(x, 86), 10, white);
      canvas.drawCircle(Offset(x, 86), 4.2, fill(CartMascot.red));
    }
    // Cart
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        16,
        30,
        84,
        79,
        bottomLeft: const Radius.circular(13),
        bottomRight: const Radius.circular(13),
      ),
      white,
    );
    // Awning: yellow with two cream stripes, scallops below
    canvas.drawPath(
      Path()..addPolygon(const [Offset(17, 12), Offset(83, 12), Offset(91, 32), Offset(9, 32)], true),
      fill(_yellow),
    );
    canvas.drawPath(
      Path()
        ..addPolygon(const [Offset(30.2, 12), Offset(43.4, 12), Offset(41.8, 32), Offset(25.4, 32)], true)
        ..addPolygon(const [Offset(56.6, 12), Offset(69.8, 12), Offset(74.6, 32), Offset(58.2, 32)], true),
      fill(_cream),
    );
    for (var i = 0; i < 5; i++) {
      final x = 9 + i * 16.4;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          x,
          31,
          x + 16.4,
          43.2,
          bottomLeft: const Radius.circular(8.2),
          bottomRight: const Radius.circular(8.2),
        ),
        fill(i.isEven ? _yellow : _cream),
      );
    }
    // Eyes
    canvas.save();
    canvas.translate(0, 54);
    canvas.scale(1, eyes.clamp(0.1, 1));
    for (final x in const [37.0, 63.0]) {
      canvas.drawCircle(Offset(x, 0), 5, fill(_dark));
      canvas.drawCircle(Offset(x + 1.7, -1.7), 1.6, white);
    }
    canvas.restore();
    // Smile
    canvas.drawPath(
      Path()
        ..moveTo(42, 60)
        ..lineTo(58, 60)
        ..cubicTo(58, 66, 55, 70, 50, 70)
        ..cubicTo(45, 70, 42, 66, 42, 60)
        ..close(),
      fill(_dark),
    );
    canvas.drawPath(
      Path()
        ..moveTo(45, 67.5)
        ..cubicTo(47.5, 64.5, 52.5, 64.5, 55, 67.5)
        ..cubicTo(53.7, 69.2, 52, 70, 50, 70)
        ..cubicTo(48, 70, 46.3, 69.2, 45, 67.5)
        ..close(),
      fill(const Color(0xFFFF6B6B)),
    );
    // Cheeks
    canvas.drawCircle(const Offset(28, 62), 3.5, fill(_cheek));
    canvas.drawCircle(const Offset(72, 62), 3.5, fill(_cheek));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CartMascotPainter old) => old.eyes != eyes;
}
