import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/ui/admin_widgets.dart';
import 'package:foodconnect_pakistan/ui/form_widgets.dart';
import 'package:foodconnect_pakistan/ui/restaurant_registration_screen.dart';
import 'package:foodconnect_pakistan/ui/rider_registration_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

/// A tall screen so whole forms fit without scrolling.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('gradient app bar paints its gradient over the whole bar', (tester) async {
    await tester.pumpWidget(app(Scaffold(appBar: GradientAppBar(title: const Text('Title')))));
    final box = find.descendant(of: find.byType(GradientAppBar), matching: find.byType(DecoratedBox)).first;
    final decoration = tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
    expect(decoration.gradient, AppGradients.header);
    final size = tester.getSize(box);
    expect(size.height, greaterThanOrEqualTo(kToolbarHeight)); // regression: it was 0 high
    expect(size.width, tester.getSize(find.byType(GradientAppBar)).width);
  });

  testWidgets('restaurant form: submitting empty shows every required error', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(app(const RestaurantRegistrationScreen()));
    expect(find.text('Photos (optional)'), findsOneWidget);
    await tester.tap(find.text('Submit for approval'));
    await tester.pump();
    expect(find.text(fixFieldsMessage), findsOneWidget);
    expect(find.text('Enter the restaurant name'), findsOneWidget);
    expect(find.text('Choose a category'), findsOneWidget);
    expect(find.text('Choose whether you deliver'), findsOneWidget);
    expect(find.text('Choose a time'), findsNWidgets(2));
  });

  testWidgets('restaurant form in admin mode: no photos or menu, delivery may be unknown', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(app(const RestaurantRegistrationScreen(admin: true)));
    expect(find.text('Add restaurant'), findsOneWidget);
    expect(find.text('Photos (optional)'), findsNothing);
    expect(find.text('Add dish'), findsNothing);
    expect(find.text('Not known'), findsOneWidget);
    await tester.tap(find.text('Save restaurant'));
    await tester.pump();
    // Only the basics are required for an administrator.
    expect(find.text('Enter the restaurant name'), findsOneWidget);
    expect(find.text('Choose whether you deliver'), findsNothing);
    expect(find.text('Choose a time'), findsNothing);
    expect(find.text('Enter the owner’s name'), findsNothing);
  });

  testWidgets('rider form: consent is required', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(app(const RiderRegistrationScreen()));
    await tester.tap(find.text('Submit for verification'));
    await tester.pump();
    expect(find.text('Please agree to show your details publicly'), findsOneWidget);
    expect(find.text('Enter your full name'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
    expect(find.text('Please agree to show your details publicly'), findsNothing);
  });

  testWidgets('admin row: switch, tap and delete call back', (tester) async {
    bool? toggled;
    var taps = 0, deletes = 0;
    await tester.pumpWidget(app(Scaffold(
      body: AdminRowCard(
        icon: 'M',
        title: 'Multan',
        subtitle: 'Punjab',
        badge: 'Hidden',
        switchOn: false,
        onToggle: (v) => toggled = v,
        onTap: () => taps++,
        onDelete: () => deletes++,
      ),
    )));
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Hidden'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.tap(find.byTooltip('Delete Multan'));
    await tester.tap(find.text('Multan'));
    expect(toggled, isTrue);
    expect(deletes, 1);
    expect(taps, 1);
  });

  testWidgets('delete confirmation returns the choice', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(app(Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    })));
    final cancelled = confirmDelete(ctx, 'Delete?', 'Gone for good.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    expect(await cancelled, isFalse);

    final confirmed = confirmDelete(ctx, 'Delete?', 'Gone for good.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    expect(await confirmed, isTrue);
  });
}
