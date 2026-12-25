import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// City Food Cart's own pictures, drawn in code (no image files, so they can arrive in an update):
/// a smiling food cart, the same cart on a map, and an empty basket. The Android app's FoodArtView
/// draws the same texts.
///
/// Each picture is a list of shapes on a 200 × 200 board, one after another, split by `;`:
/// `o cx cy rx ry color` oval · `r x y w h radius color` rounded box · `p color x y …` polygon ·
/// `q color x y (cx cy x y)…` closed curve · `s color width x y (cx cy x y)…` curved line.
/// Colors are #RRGGBB, #AARRGGBB, or P (theme), D (theme, dark), L (theme, light).
class FoodArt extends StatelessWidget {
  const FoodArt(this.picture, {super.key, this.size = 200});

  final String picture;
  final double size;

  static const cart =
      'o 100 188 66 7 #30000000;'
      // Food behind the awning: bread, carrot, burger.
      's #E9A44A 15 52 44 46 28 40 12;s #FFD08A 3 47 34 44 26 42 20;'
      'q #3FA34D 148 14 140 2 134 4 142 10 146 18 150 4 158 0 156 10 150 18;q #FF8A3D 138 18 150 12 160 20 152 44 142 52;'
      'q #F2A33C 72 30 74 6 100 6 126 6 128 30;o 88 17 2.5 1.5 #FFF1D0;o 101 13 2.5 1.5 #FFF1D0;o 113 18 2.5 1.5 #FFF1D0;'
      'r 70 29 60 6 3 #5DBB4C;r 72 34 56 9 4 #7A3E22;'
      // Arms.
      's #FFC83D 9 42 122 16 116 16 88;o 16 85 7 7 #FFC83D;s #FFC83D 9 158 122 182 128 178 146;o 178 148 7 7 #FFC83D;'
      // Wheels.
      'o 66 170 17 17 #2F2A33;o 66 170 7 7 #FFFFFF;o 134 170 17 17 #2F2A33;o 134 170 7 7 #FFFFFF;'
      // Body and face.
      'r 38 64 124 102 18 #FFF8EE;r 38 144 124 22 11 #FFC83D;'
      'o 78 108 7 9 #2F2A33;o 122 108 7 9 #2F2A33;o 80.5 104.5 2.5 3 #FFFFFF;o 124.5 104.5 2.5 3 #FFFFFF;'
      'o 62 122 8 5 #FFB3C1;o 138 122 8 5 #FFB3C1;q #8E1B3C 86 118 100 146 114 118 100 122 86 118;'
      // Awning.
      'r 28 42 144 22 9 #D81B4A;'
      'r 28 52 28.8 22 0 #D81B4A;o 42.4 74 14.4 10 #D81B4A;r 56.8 42 28.8 32 0 #FFFFFF;o 71.2 74 14.4 10 #FFFFFF;'
      'r 85.6 42 28.8 32 0 #D81B4A;o 100 74 14.4 10 #D81B4A;r 114.4 42 28.8 32 0 #FFFFFF;o 128.8 74 14.4 10 #FFFFFF;'
      'r 143.2 52 28.8 22 0 #D81B4A;o 157.6 74 14.4 10 #D81B4A;'
      // Sparkles.
      'q #FFD34D 14 44 14 54 24 54 14 54 14 64 14 54 4 54 14 54 14 44;q #FFD34D 184 62 184 74 196 74 184 74 184 86 184 74 172 74 184 74 184 62;'
      'q #FFE9A8 176 22 176 29 183 29 176 29 176 36 176 29 169 29 176 29 176 22';

  static const map =
      'o 104 184 84 8 #22000000;'
      // Folded map.
      'p #F4F1EC 14 138 70 118 128 136 188 112 196 158 132 184 72 164 10 182;'
      'p #E3DFD8 70 118 128 136 132 184 72 164;'
      'p #9BDC9F 22 142 48 133 46 160 20 168;p #8CCBEF 78 126 122 140 123 156 78 143;p #9BDC9F 142 137 180 122 184 146 148 160;'
      'p #8CCBEF 96 162 126 171 126 180 92 169;s #FFFFFF 4 14 176 70 150 130 162 160 168 192 142;'
      // The cart, small.
      'o 44 150 7 7 #2F2A33;o 72 150 7 7 #2F2A33;r 30 104 56 44 9 #FFF8EE;r 30 138 56 10 5 #FFC83D;'
      'o 48 122 3.2 4.2 #2F2A33;o 68 122 3.2 4.2 #2F2A33;q #8E1B3C 52 127 58 138 64 127 58 129 52 127;'
      'r 26 94 64 12 5 #D81B4A;r 26 98 12.8 10 0 #D81B4A;o 32.4 108 6.4 4.5 #D81B4A;r 38.8 94 12.8 14 0 #FFFFFF;o 45.2 108 6.4 4.5 #FFFFFF;'
      'r 51.6 94 12.8 14 0 #D81B4A;o 58 108 6.4 4.5 #D81B4A;r 64.4 94 12.8 14 0 #FFFFFF;o 70.8 108 6.4 4.5 #FFFFFF;r 77.2 98 12.8 10 0 #D81B4A;o 83.6 108 6.4 4.5 #D81B4A;'
      // Pin.
      'o 124 150 16 5 #40000000;q P 124 150 80 92 80 58 80 14 124 14 168 14 168 58 168 92 124 150;'
      's #55FFFFFF 7 92 56 93 32 112 25;o 124 58 19 19 #FFFFFF';

  static const basket =
      'o 100 184 70 7 #22000000;'
      // Handle, bread and carrot.
      's #3B3640 7 48 92 50 32 100 32 150 32 152 92;'
      's #E9A44A 17 66 92 62 66 54 46;s #FFD08A 3 60 74 57 62 54 54;'
      'q #3FA34D 146 48 136 32 130 38 140 46 144 54 148 34 158 32 154 44 148 54;q #FF8A3D 136 52 148 46 160 54 152 84 142 98 134 80 136 52;'
      // The cart peeks out.
      'r 78 58 48 44 10 #FFF8EE;o 92 78 4 5 #2F2A33;o 112 78 4 5 #2F2A33;o 93.5 76 1.4 1.7 #FFFFFF;o 113.5 76 1.4 1.7 #FFFFFF;o 102 88 3 3.6 #8E1B3C;'
      'r 72 46 60 12 5 #D81B4A;r 72 50 12 10 0 #D81B4A;o 78 60 6 4.5 #D81B4A;r 84 46 12 14 0 #FFFFFF;o 90 60 6 4.5 #FFFFFF;r 96 46 12 14 0 #D81B4A;o 102 60 6 4.5 #D81B4A;'
      'r 108 46 12 14 0 #FFFFFF;o 114 60 6 4.5 #FFFFFF;r 120 50 12 10 0 #D81B4A;o 126 60 6 4.5 #D81B4A;'
      // Basket.
      'p L 34 100 166 100 152 180 48 180;'
      's #66FFFFFF 5 52 114 55 140 58 168;s #66FFFFFF 5 71 114 73 140 75 168;s #66FFFFFF 5 90 114 91 140 92 168;'
      's #66FFFFFF 5 110 114 109 140 108 168;s #66FFFFFF 5 129 114 127 140 125 168;s #66FFFFFF 5 148 114 145 140 142 168;'
      'r 58 130 84 18 6 L;r 26 92 148 15 7.5 P';

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _ArtPainter(picture, AppColors.primary, AppColors.palette.deep, AppColors.palette.button.first),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.picture, this.primary, this.deep, this.light);

  final String picture;
  final Color primary, deep, light;

  Color _color(String c) => switch (c) {
    'P' => primary,
    'D' => deep,
    'L' => Color.lerp(light, Colors.white, .28)!,
    _ => Color(int.parse(c.length == 7 ? 'FF${c.substring(1)}' : c.substring(1), radix: 16)),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    for (final shape in picture.split(';')) {
      final w = shape.trim().split(' ');
      List<double> numbers(int from, [int cut = 0]) => [
        for (final s in w.sublist(from, w.length - cut)) double.parse(s),
      ];
      Path curve(List<double> n) {
        final path = Path()..moveTo(n[0], n[1]);
        for (var i = 2; i + 3 < n.length; i += 4) {
          path.quadraticBezierTo(n[i], n[i + 1], n[i + 2], n[i + 3]);
        }
        return path;
      }

      switch (w[0]) {
        case 'o':
          final n = numbers(1, 1);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(n[0], n[1]), width: n[2] * 2, height: n[3] * 2),
            Paint()..color = _color(w.last),
          );
        case 'r':
          final n = numbers(1, 1);
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(n[0], n[1], n[2], n[3]), Radius.circular(n[4])),
            Paint()..color = _color(w.last),
          );
        case 'p':
          final n = numbers(2);
          canvas.drawPath(
            Path()..addPolygon([for (var i = 0; i < n.length; i += 2) Offset(n[i], n[i + 1])], true),
            Paint()..color = _color(w[1]),
          );
        case 'q':
          canvas.drawPath(curve(numbers(2))..close(), Paint()..color = _color(w[1]));
        case 's':
          canvas.drawPath(
            curve(numbers(3)),
            Paint()
              ..color = _color(w[1])
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = double.parse(w[2]),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.picture != picture || old.primary != primary || old.deep != deep || old.light != light;
}
