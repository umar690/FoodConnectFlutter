import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/ui/skeleton.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {TextDirection dir = TextDirection.ltr, bool still = false}) => MediaQuery(
  data: MediaQueryData(size: const Size(360, 640), disableAnimations: still),
  child: Directionality(textDirection: dir, child: child),
);

void main() {
  test('shapes stay inside the width on small and large screens', () {
    for (final kind in SkeletonKind.values) {
      // Side-by-side cards run off the edge on purpose, like the real lists.
      if (kind == SkeletonKind.strip || kind == SkeletonKind.dishes) continue;
      for (final w in [320.0, 360.0, 430.0, 800.0]) {
        final s = SkeletonShapes.of(kind, w, 900, fill: true);
        expect(s.bones, isNotEmpty, reason: '$kind');
        for (final r in [...s.cards, ...s.bones]) {
          expect(r.left, greaterThanOrEqualTo(0), reason: '$kind at $w');
          expect(r.right, lessThanOrEqualTo(w + .01), reason: '$kind at $w');
          expect(r.width, greaterThan(0), reason: '$kind at $w');
        }
      }
    }
  });

  test('inside a list, every shape fits the height it asks for', () {
    for (final kind in SkeletonKind.values) {
      final h = SkeletonShapes.heightOf(kind, 360, 3);
      final s = SkeletonShapes.of(kind, 360, h, fill: false);
      for (final r in [...s.cards, ...s.bones]) {
        expect(r.bottom, lessThanOrEqualTo(h + .01), reason: '$kind');
      }
    }
  });

  testWidgets('every kind draws full screen and inside a list, in English and Urdu', (tester) async {
    for (final kind in SkeletonKind.values) {
      for (final dir in TextDirection.values) {
        await tester.pumpWidget(_app(Skeleton(kind), dir: dir));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpWidget(_app(ListView(children: [Skeleton(kind)]), dir: dir));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$kind $dir');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stays still when the phone has animations turned off', (tester) async {
    await tester.pumpWidget(_app(const Skeleton(SkeletonKind.rows), still: true));
    await tester.pumpAndSettle();
    expect(find.byType(Skeleton), findsOneWidget);
  });

  testWidgets('screen readers hear that it is loading', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const Skeleton(SkeletonKind.menu)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
  });
}
