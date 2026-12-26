import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/models/news_post.dart';
import 'package:foodconnect_pakistan/ui/food_picture.dart';
import 'package:foodconnect_pakistan/ui/form_widgets.dart';
import 'package:foodconnect_pakistan/ui/home_tab.dart';
import 'package:foodconnect_pakistan/ui/restaurant_card.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/ui/welcome_popup.dart';
import 'package:foodconnect_pakistan/ui/widgets.dart';
import 'package:foodconnect_pakistan/utils/food_pictures.dart';
import 'package:foodconnect_pakistan/utils/rider_ratings.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(theme: buildTheme(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  testWidgets('restaurant card shows only facts it has', (tester) async {
    var taps = 0;
    final r = Restaurant(
      restaurantId: 'r1',
      restaurantName: 'Yadgar Restaurant',
      category: 'Pakistani Food / BBQ',
      area: 'Main Bazaar',
      cityName: 'Hasilpur',
      whatsappNumber: '0300-2448334',
      deliveryAvailable: null, // hasn't said
    );
    await tester.pumpWidget(host(RestaurantCard(r, onTap: () => taps++)));

    expect(find.text('Yadgar Restaurant'), findsOneWidget);
    // No timings -> no open/closed words, only food type and area.
    expect(find.text('Pakistani Food / BBQ · Main Bazaar'), findsOneWidget);
    expect(find.text('Ask about delivery'), findsOneWidget); // not "Delivery available"
    expect(find.byIcon(Icons.star_rounded), findsNothing); // nobody rated it -> no stars
    expect(find.text('Featured'), findsNothing);
    // No photo -> the food type's 3D picture.
    expect(find.byWidgetPredicate((w) => w is FoodPicture && w.name == FoodPictures.forRestaurant(r.category)), findsOneWidget);

    await tester.tap(find.text('Yadgar Restaurant'));
    expect(taps, 1);
  });

  testWidgets('restaurant card: rating, delivery cost, deals and badges', (tester) async {
    Future<void> show(Restaurant r) => tester.pumpWidget(
      host(
        RestaurantCard(
          r,
          onTap: () {},
          rating: const RatingSummary(4.66, 1234),
          deals: [NewsPost(title: '20% off all burgers', restaurantId: 'r2')],
        ),
      ),
    );
    await show(Restaurant(restaurantId: 'r2', restaurantName: 'Pizza 62', deliveryAvailable: true));
    expect(find.text('Delivery available'), findsOneWidget);
    expect(find.text('4.7 (1K+)', findRichText: true), findsOneWidget);
    expect(find.text('20% off all burgers'), findsOneWidget);
    await show(Restaurant(restaurantId: 'r2', deliveryAvailable: true, deliveryCharges: 0, isFeatured: true));
    expect(find.text('Free delivery'), findsOneWidget);
    expect(find.text('Featured'), findsOneWidget);
    await show(Restaurant(restaurantId: 'r2', deliveryAvailable: true, deliveryCharges: 70, acceptingOrders: false));
    expect(find.text('Delivery charges: Rs. 70'), findsOneWidget);
    expect(find.text('Not taking orders now'), findsOneWidget);
  });

  testWidgets('restaurant card fits a small phone with large text, also in Urdu direction', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        MediaQuery(
          data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.6)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: RestaurantCard(
              Restaurant(
                restaurantName: 'A restaurant with a really very long name in Bahawalpur',
                category: 'Pakistani Food / BBQ / Fast Food',
                area: 'Model Town Extension',
                openingTime: '11:00 AM',
                closingTime: '11:00 PM',
                deliveryAvailable: true,
                deliveryCharges: 150,
                isFeatured: true,
              ),
              onTap: () {},
              rating: const RatingSummary(5, 560),
              deals: [
                NewsPost(title: 'Buy one large pizza and get one regular pizza free this whole week'),
                NewsPost(title: '15% off'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test('rating counts are short', () {
    expect([7, 99, 100, 560, 999, 1000, 15400].map(RestaurantCard.shortCount), ['7', '99', '100+', '500+', '900+', '1K+', '15K+']);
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
