import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/ui/form_widgets.dart';
import 'package:foodconnect_pakistan/ui/home_tab.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/ui/welcome_popup.dart';
import 'package:foodconnect_pakistan/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(theme: buildTheme(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  testWidgets('restaurant card shows only facts it has', (tester) async {
    var menuTaps = 0;
    final r = Restaurant(
      restaurantId: 'r1',
      restaurantName: 'Yadgar Restaurant',
      category: 'Pakistani Food / BBQ',
      area: 'Main Bazaar',
      cityName: 'Hasilpur',
      whatsappNumber: '0300-2448334',
      deliveryAvailable: null, // hasn't said
    );
    await tester.pumpWidget(host(RestaurantCard(r, onTap: () {}, onMenu: () => menuTaps++)));

    expect(find.text('Yadgar Restaurant'), findsOneWidget);
    expect(find.text('Main Bazaar, Hasilpur'), findsOneWidget);
    expect(find.text('Ask about delivery'), findsOneWidget); // not "Delivery available"
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Open now'), findsNothing); // no timings -> no open/closed badge
    expect(find.text('Closed'), findsNothing);
    expect(find.text('🍛'), findsOneWidget); // no photo -> category emoji

    await tester.tap(find.text('View menu'));
    expect(menuTaps, 1);
  });

  testWidgets('confirmed delivery and no WhatsApp', (tester) async {
    final r = Restaurant(restaurantId: 'r2', restaurantName: 'Pizza 62', deliveryAvailable: true);
    await tester.pumpWidget(host(RestaurantCard(r, onTap: () {})));
    expect(find.text('Delivery available'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('View menu'), findsNothing);
  });

  testWidgets('menu row: price, availability only for confirmed menus, ask button', (tester) async {
    var asked = 0;
    final item = MenuItem(itemId: 'i1', itemName: 'Zinger Burger', category: 'Burgers', price: 450);
    await tester.pumpWidget(host(Column(children: [
      MenuItemTile(item, onAsk: () => asked++),
      MenuItemTile(item, showAvailability: false),
    ])));
    expect(find.text('Rs. 450'), findsNWidgets(2));
    expect(find.text('Available'), findsOneWidget);
    await tester.tap(find.byTooltip('Ask about Zinger Burger on WhatsApp'));
    expect(asked, 1);
  });

  test('email endings are suggested while typing', () {
    expect(EmailSuggest.suggestions('ali'), ['ali@gmail.com', 'ali@yahoo.com', 'ali@hotmail.com', 'ali@outlook.com']);
    expect(EmailSuggest.suggestions('ali@ya'), ['ali@yahoo.com']);
    expect(EmailSuggest.suggestions('ali@gmail.com'), isEmpty);
    expect(EmailSuggest.suggestions('@gm'), isEmpty);
    expect(EmailSuggest.suggestions(''), isEmpty);
  });

  test('the welcome greets by the time of day in Pakistan', () {
    expect(WelcomePopup.greeting(DateTime.utc(2026, 12, 23, 4)), 'Good morning'); // 9 am
    expect(WelcomePopup.greeting(DateTime.utc(2026, 12, 23, 9)), 'Good afternoon'); // 2 pm
    expect(WelcomePopup.greeting(DateTime.utc(2026, 12, 23, 15)), 'Good evening'); // 8 pm
  });

  testWidgets('the eye button shows and hides the password', (tester) async {
    final c = TextEditingController(text: 'secret1');
    await tester.pumpWidget(host(PasswordField(controller: c)));
    bool hidden() => tester.widget<TextField>(find.byType(TextField)).obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(hidden(), isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pumpAndSettle();
    expect(hidden(), isTrue);
  });

  testWidgets('order tracker shows the four steps', (tester) async {
    await tester.pumpWidget(host(const OrderTracker(step: 3)));
    await tester.pumpAndSettle();
    for (final s in ['Sent', 'Preparing', 'Ready', 'Delivered']) {
      expect(find.text(s), findsOneWidget);
    }
  });
}
