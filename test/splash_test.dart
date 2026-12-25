import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/ui/cart_mascot.dart';
import 'package:foodconnect_pakistan/ui/splash.dart';
import 'package:material_ui/material_ui.dart';

double _x(WidgetTester t) => t.getCenter(find.byType(CartMascot)).dx;

void main() {
  testWidgets('the cart rolls in and stops in the middle', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashView()));
    expect(_x(tester), lessThan(0));
    await tester.pump(const Duration(milliseconds: 1900));
    expect(_x(tester), closeTo(400, 1));
    expect(find.text('city food cart'), findsOneWidget);
    expect(tester.widget<CartMascot>(find.byType(CartMascot)).eyes, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it blinks', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashView()));
    await tester.pump(const Duration(milliseconds: 1330));
    expect(tester.widget<CartMascot>(find.byType(CartMascot)).eyes, lessThan(0.2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"reduce motion" shows the finished splash at once, and a small phone fits it', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(320, 480), disableAnimations: true, textScaler: TextScaler.linear(2)),
        child: Directionality(textDirection: TextDirection.rtl, child: SplashView()),
      ),
    );
    expect(_x(tester), closeTo(160, 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
