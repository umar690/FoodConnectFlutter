import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/ui/admin_dashboard_screen.dart';
import 'package:foodconnect_pakistan/ui/cart_refresh.dart';
import 'package:foodconnect_pakistan/ui/owner_home.dart';
import 'package:foodconnect_pakistan/ui/shell.dart';
import 'package:foodconnect_pakistan/ui/tap_guide.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/guide_steps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final all = {
    'customer': GuideSteps.customer(),
    'rider': GuideSteps.rider(),
    'registered rider': GuideSteps.rider(registered: true),
    'rider profile': GuideSteps.rider(onProfile: true),
    'restaurant': GuideSteps.restaurant(),
    'owner': GuideSteps.owner(),
    'admin': GuideSteps.admin(),
  };

  setUp(() => SharedPreferences.setMockInitialValues({'welcome_seen': true}));
  tearDown(() => AppLanguage.instance.setForTest('en'));

  group('Steps', () {
    test('every step has Urdu text, and every button it points at exists', () {
      final code = [
        for (final f in Directory('lib/ui').listSync().whereType<File>())
          if (f.path.endsWith('.dart')) f.readAsStringSync(),
      ].join();
      final urdu = RegExp('[\u0600-\u06FF]');
      all.forEach((name, steps) {
        expect(steps.length, greaterThan(5), reason: name);
        for (final s in steps) {
          expect(urdu.hasMatch(s.title) && urdu.hasMatch(s.body), isTrue, reason: '$name: ${s.title}');
          if (s.target != null) {
            expect(RegExp("GuideTarget\\(\\s*'${s.target}'").hasMatch(code), isTrue, reason: '$name: ${s.target}');
          }
        }
      });
    });

    test('every tab exists', () {
      void check(String name, Iterable<String> tabs) {
        for (final s in all[name]!) {
          if (s.tab != null) expect(tabs, contains(s.tab), reason: '$name: ${s.title}');
        }
      }

      for (final n in ['customer', 'rider', 'registered rider', 'restaurant']) {
        check(n, ShellTab.values.map((t) => t.name));
      }
      check('rider profile', const []);
      check('owner', OwnerTab.values.map((t) => t.name));
      check('admin', AdminTab.values.map((t) => t.name));
    });

    test('button names follow the app language, the guide stays in Urdu', () {
      String body() => GuideSteps.customer().firstWhere((s) => s.sample?.button != null).body;
      expect(body(), contains('«Add to cart»'));
      AppLanguage.instance.setForTest('ur');
      expect(body(), contains('«کارٹ میں شامل کریں»'));
    });
  });

  void phone(WidgetTester t, Size size) {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  /// The ring keeps pulsing, so pumpAndSettle would never end.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  const steps = [
    GuideStep('1', 'شروع', 'متن'),
    GuideStep('2', 'بٹن', 'متن', target: 'a', tab: 'x'),
    GuideStep(
      '3',
      'نمونہ',
      'متن',
      sample: GuideSample(['سطر'], button: 'Try me', code: '4827'),
    ),
    GuideStep('4', 'دور', 'متن', target: 'far', tab: 'x'),
  ];

  Widget page(void Function(BuildContext) go, {VoidCallback? onA}) => MaterialApp(
    theme: buildTheme(),
    home: Scaffold(
      body: GuideTarget(
        'list_x',
        child: ListView(
          children: [
            Builder(
              builder: (c) => TextButton(onPressed: () => go(c), child: const Text('open')),
            ),
            GuideTarget(
              'a',
              child: FilledButton(onPressed: onA, child: const Text('real button')),
            ),
            for (var i = 0; i < 40; i++) SizedBox(height: 90, child: Text('row $i')),
            const GuideTarget('far', child: SizedBox(height: 60, child: Text('far row'))),
          ],
        ),
      ),
    ),
  );

  group('Guide', () {
    testWidgets('tapping the lit button goes on; the button itself does nothing', (t) async {
      phone(t, const Size(360, 640));
      var pressed = 0;
      final tabs = <String>[];
      await t.pumpWidget(page((c) => TapGuide.show(c, steps, goTab: tabs.add), onA: () => pressed++));
      await t.tap(find.text('open'));
      await settle(t);
      expect(find.text('شروع کریں'), findsOneWidget);
      expect(TapGuide.light, isNull);

      await t.tap(find.text('شروع کریں'));
      await settle(t);
      expect(find.text('بٹن'), findsOneWidget);
      expect(tabs, ['x']);
      expect(TapGuide.light!.contains(t.getCenter(find.text('real button'))), isTrue);

      // Outside the light: nothing happens.
      await t.tapAt(const Offset(180, 630));
      await settle(t);
      expect(find.text('بٹن'), findsOneWidget);

      await t.tapAt(TapGuide.light!.center);
      await settle(t);
      expect(find.text('نمونہ'), findsOneWidget);
      expect(pressed, 0);

      // The sample's button goes on too, and a row far down the list is found.
      await t.tap(find.text('Try me'));
      await settle(t);
      await settle(t);
      expect(find.text('دور'), findsOneWidget);
      expect(find.text('far row'), findsOneWidget);
      expect(TapGuide.light!.contains(t.getCenter(find.text('far row'))), isTrue);

      // Back up again, then to the end.
      await t.tap(find.text('پیچھے'));
      await settle(t);
      await t.tap(find.text('پیچھے'));
      await settle(t);
      await settle(t);
      expect(TapGuide.light!.contains(t.getCenter(find.text('real button'))), isTrue);
      for (final label in ['اگلا', 'اگلا', 'ختم']) {
        await t.tap(find.text(label));
        await settle(t);
        await settle(t);
      }
      expect(find.text('دور'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('it can be left at any step, and opened again', (t) async {
      phone(t, const Size(360, 640));
      await t.pumpWidget(page((c) => TapGuide.show(c, steps, role: GuideRole.customer)));
      for (final leave in ['ابھی نہیں', 'ابھی نہیں']) {
        await t.tap(find.text('open'));
        await settle(t);
        await t.tap(find.text(leave));
        await settle(t);
        expect(find.text('شروع'), findsNothing);
      }
      expect((await SharedPreferences.getInstance()).getBool('guide_seen_customer'), isTrue);
    });

    for (final size in const [Size(320, 568), Size(411, 891), Size(891, 411)]) {
      testWidgets('all texts fit on ${size.width.toInt()}×${size.height.toInt()}, with large text', (t) async {
        phone(t, size);
        for (final list in all.values) {
          await t.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2), disableAnimations: true),
                child: child!,
              ),
              home: Builder(
                builder: (c) => TextButton(onPressed: () => TapGuide.show(c, list), child: const Text('open')),
              ),
            ),
          );
          await t.tap(find.text('open'));
          await settle(t);
          for (var i = 0; i < list.length; i++) {
            expect(find.text(list[i].title), findsOneWidget);
            expect(t.takeException(), isNull, reason: list[i].title);
            await t.tap(
              find.text(
                i == 0
                    ? 'شروع کریں'
                    : i == list.length - 1
                    ? 'ختم'
                    : 'اگلا',
              ),
            );
            // Not found here (no such button on this page): it stops looking.
            for (var n = 0; n < 22; n++) {
              await t.pump(const Duration(milliseconds: 110));
            }
          }
          expect(find.text(list.last.title), findsNothing);
        }
      });
    }
  });

  testWidgets('scrolling back up a page does not bring down the refresh icon', (t) async {
    phone(t, const Size(360, 640));
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: CartRefresh(
            onRefresh: () async {},
            child: ListView(children: [for (var i = 0; i < 40; i++) SizedBox(height: 90, child: Text('row '))]),
          ),
        ),
      ),
    );
    final page = t.state<ScrollableState>(find.byType(Scrollable)).position;
    page.jumpTo(1500);
    await t.pump();
    page.jumpTo(900);
    await t.pump();
    expect(find.byType(CartBadge), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, 300));
    await t.pump();
    expect(find.byType(CartBadge), findsNothing);
    await t.pumpAndSettle();
    // Pulling down at the top still does.
    page.jumpTo(0);
    await t.pump();
    final finger = await t.startGesture(const Offset(180, 200));
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 60));
    await t.pump();
    expect(find.byType(CartBadge), findsOneWidget);
    await finger.up();
    await t.pumpAndSettle();
  });

  testWidgets('customers, riders and restaurants: every button is found in the real app', (t) async {
    phone(t, const Size(390, 780));
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const MainShell()));
    // The phone has no location here: choose the city when asked.
    final city = find.descendant(
      of: find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog),
      matching: find.text('Hasilpur'),
    );
    for (var i = 0; i < 15 && city.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 500));
    }
    if (city.evaluate().isNotEmpty) await t.tap(city.last);
    await settle(t);
    final shell = t.state<MainShellState>(find.byType(MainShell));
    for (final (role, steps) in [(0, all['customer']!), (1, all['rider']!), (2, all['restaurant']!)]) {
      shell.openGuide();
      await settle(t);
      await t.tap(find.text(const ['گاہک', 'رائیڈر', 'ریسٹورنٹ'][role]));
      await settle(t);
      for (var i = 0; i < steps.length; i++) {
        await settle(t);
        await settle(t);
        final s = steps[i];
        expect(find.text(s.title), findsOneWidget, reason: '$role, step $i');
        expect(TapGuide.light, s.target == null ? isNull : isNotNull, reason: '$role: ${s.target}');
        await t.tap(
          find.text(
            i == 0
                ? 'شروع کریں'
                : i == steps.length - 1
                ? 'ختم'
                : 'اگلا',
          ),
        );
      }
      await settle(t);
      expect(find.text(steps.last.title), findsNothing);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('administrator: every button is found in the real app', (t) async {
    phone(t, const Size(390, 780));
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const AdminDashboardScreen()));
    await settle(t);
    await t.tap(find.text('More'));
    await settle(t);
    await t.tap(find.text('App guide in Urdu'));
    for (final (i, s) in all['admin']!.indexed) {
      await settle(t);
      await settle(t);
      expect(find.text(s.title), findsOneWidget, reason: 'step $i');
      // What is waiting shows once the numbers have loaded (not in this test).
      if (s.target != null && s.target != 'admin_waiting') expect(TapGuide.light, isNotNull, reason: s.target);
      await t.tap(
        find.text(
          i == 0
              ? 'شروع کریں'
              : i == all['admin']!.length - 1
              ? 'ختم'
              : 'اگلا',
        ),
      );
    }
    await settle(t);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
