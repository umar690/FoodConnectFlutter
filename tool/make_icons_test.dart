// Makes the app icon pictures from the logo drawing (lib/ui/cart_mascot.dart). Run it after changing the logo:
//   flutter test tool/make_icons_test.dart --dart-define=OUT=<folder>
// The iPhone icons must then be saved without transparency (24-bit), or App Store Connect refuses them.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/ui/cart_mascot.dart';
import 'package:foodconnect_pakistan/ui/splash.dart';
import 'package:material_ui/material_ui.dart';

const _out = String.fromEnvironment('OUT');

Future<void> _save(String name, int w, int h, void Function(Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$_out/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// The cart on red, filling the square like the design: 100 of 120 units.
void _icon(Canvas canvas, double s, {bool round = false, double scale = 1}) {
  final red = Paint()..color = CartMascot.red;
  round ? canvas.drawCircle(Offset(s / 2, s / 2), s / 2, red) : canvas.drawRect(Rect.fromLTWH(0, 0, s, s), red);
  final m = s * 100 / 120 * scale;
  canvas.translate(s / 2 - m * .515, s / 2 - m * .54);
  const CartMascotPainter().paint(canvas, Size.square(m));
}

void main() {
  testWidgets('make icons', (tester) async {
    await tester.runAsync(() async {
      Directory(_out).createSync(recursive: true);
      for (final px in [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 512, 1024]) {
        await _save('icon_$px.png', px, px, (c) => _icon(c, px.toDouble()));
      }
      for (final MapEntry(key: d, value: px) in {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      }.entries) {
        final s = px.toDouble();
        await _save('sq_$d.png', px, px, (c) {
          c.clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s, s), Radius.circular(s * .2)));
          _icon(c, s);
        });
        await _save('round_$d.png', px, px, (c) => _icon(c, s, round: true, scale: .84));
      }
      for (final n in [1, 2, 3]) {
        await _save('launch_$n.png', 120 * n, 120 * n, (c) {});
      }
      // Real letters instead of the test font's boxes.
      final root = Platform.environment['FLUTTER_ROOT'];
      final roboto = FontLoader('Roboto');
      for (final f in ['regular', 'bold', 'black']) {
        final bytes = File('$root/bin/cache/artifacts/material_fonts/roboto-$f.ttf').readAsBytesSync();
        roboto.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await roboto.load();
      void text(Canvas c, String s, double x, double y, double size, FontWeight w, {double spacing = 0}) {
        (TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: size,
              fontWeight: w,
              letterSpacing: spacing,
              color: Colors.white,
            ),
          ),
        )..layout()).paint(c, Offset(x, y));
      }

      await _save('feature.png', 1024, 500, (c) {
        c.drawRect(const Rect.fromLTWH(0, 0, 1024, 500), Paint()..color = CartMascot.red);
        c.save();
        c.translate(60, 72);
        const CartMascotPainter().paint(c, const Size.square(350));
        c.restore();
        text(c, 'city food cart', 450, 140, 84, FontWeight.w900, spacing: -2);
        text(c, 'Discover restaurants. Fill your cart.', 454, 258, 31, FontWeight.w400);
        text(c, 'Send your order on WhatsApp.', 454, 302, 31, FontWeight.w400);
      });
    });

    // The splash at a few moments, to look at.
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto'),
        home: RepaintBoundary(key: key, child: const SplashView()),
      ),
    );
    var at = 0;
    for (final ms in [350, 750, 1330, 1900]) {
      await tester.pump(Duration(milliseconds: ms - at));
      at = ms;
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as dynamic).toImage() as ui.Image;
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/splash_$ms.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
  }, skip: _out.isEmpty);
}
