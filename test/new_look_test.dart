import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/ui/account_screen.dart';
import 'package:foodconnect_pakistan/ui/cart_tab.dart';
import 'package:foodconnect_pakistan/ui/dish_sheet.dart';
import 'package:foodconnect_pakistan/ui/home_promo.dart';
import 'package:foodconnect_pakistan/ui/home_tab.dart';
import 'package:foodconnect_pakistan/ui/location_intro.dart';
import 'package:foodconnect_pakistan/ui/menu_screen.dart';
import 'package:foodconnect_pakistan/ui/order_sheet.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Restaurant restaurant({bool? delivers = true, double? charges = 0}) => Restaurant(
  restaurantId: 'r1',
  restaurantName: 'Savour Foods Hasilpur',
  category: 'Fast Food',
  phoneNumber: '0300 1234567',
  whatsappNumber: '0300 1234567',
  openingTime: '11:00',
  closingTime: '23:00',
  deliveryAvailable: delivers,
  deliveryCharges: charges,
);

MenuItem dish(String id, String name, String section, double price, {bool available = true}) =>
    MenuItem(itemId: id, itemName: name, category: section, price: price, isAvailable: available, description: 'Fresh.');

final menu = [
  dish('1', 'Zinger Burger', 'Burgers', 450),
  dish('2', 'Chicken Burger', 'Burgers', 350),
  dish('3', 'Beef Burger with extra cheese and jalapenos', 'Burgers', 550, available: false),
  dish('4', 'Fries', 'Sides', 200),
  dish('5', 'Cola', 'Drinks', 100),
  dish('6', 'Mineral Water', 'Drinks', 60),
];

Widget app(Widget home, {TextDirection dir = TextDirection.ltr, double text = 1}) => MaterialApp(
  theme: buildTheme(),
  home: home,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: Directionality(textDirection: dir, child: child!),
  ),
);

void phone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget cartButton(Restaurant r) => Scaffold(
  body: Builder(
    builder: (context) => TextButton(onPressed: () => showOrderSheet(context, r), child: const Text('open')),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderCarts.instance.clearAll();
  });
  tearDown(() => AppColors.use(AppPalette.saffron));

  test('other dishes: one from each other section first, only what can be ordered', () {
    expect([for (final d in otherDishes(menu[0], menu, restaurant())) d.itemName], [
      'Fries',
      'Cola',
      'Chicken Burger',
      'Mineral Water',
    ]);
    expect(otherDishes(menu[0], [menu[0]], restaurant()), isEmpty);
  });

  testWidgets('every new screen fits a small phone, in English and Urdu, large text and dark', (tester) async {
    phone(tester, const Size(320, 568));
    OrderCarts.instance.forRestaurant('r1')
      ..restaurantName = 'Savour Foods Hasilpur'
      ..change(menu[0], 2);
    for (final (lang, dir, text, dark) in [
      ('en', TextDirection.ltr, 1.0, false),
      ('en', TextDirection.ltr, 1.4, true),
      ('ur', TextDirection.rtl, 1.0, false),
    ]) {
      await AppLanguage.instance.set(lang);
      AppColors.use(AppPalette.saffron, dark: dark);
      for (final screen in [
        const Scaffold(body: HomeTab()),
        const Scaffold(body: CartTab()),
        const AccountScreen(welcome: true),
        const AccountScreen(),
        const LocationIntroScreen(),
        RestaurantMenuView(restaurant: restaurant(), items: menu),
        RestaurantMenuView(restaurant: restaurant(), items: const []),
      ]) {
        await tester.pumpWidget(app(screen, dir: dir, text: text));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '${screen.runtimeType} $lang $text');
      }
      await tester.pumpWidget(app(cartButton(restaurant()), dir: dir, text: text));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'cart page $lang $text');
      await tester.pumpWidget(const SizedBox());
    }
    await AppLanguage.instance.set('en');
  });

  testWidgets('restaurant page: add from the grid, search, and tabs for the sections', (tester) async {
    phone(tester, const Size(390, 1400));
    await tester.pumpWidget(app(RestaurantMenuView(restaurant: restaurant(), items: menu)));
    await tester.pump();
    expect(find.text('Free delivery'), findsOneWidget);
    expect(find.text('No ratings yet'), findsOneWidget);
    expect(find.text('Burgers'), findsNWidgets(2)); // the tab and the title
    expect(find.text('View your cart'), findsNothing);
    await tester.tap(find.byTooltip('Add Zinger Burger to your order'));
    await tester.pump();
    expect(find.text('View your cart'), findsOneWidget);
    // Not available: no + button.
    expect(find.byTooltip('Add Beef Burger with extra cheese and jalapenos to your order'), findsNothing);
    await tester.enterText(find.byType(TextField), 'cola');
    await tester.pump();
    expect(find.text('Cola'), findsOneWidget);
    expect(find.text('Fries'), findsNothing);
    await tester.enterText(find.byType(TextField), 'sushi');
    await tester.pump();
    expect(find.textContaining('No dish matches'), findsOneWidget);
  });

  testWidgets('dish sheet: quantity and extras go into the cart together', (tester) async {
    phone(tester, const Size(390, 1200));
    await tester.pumpWidget(app(RestaurantMenuView(restaurant: restaurant(), items: menu)));
    await tester.pump();
    await tester.tap(find.text('Zinger Burger'));
    await tester.pumpAndSettle();
    expect(find.text('Add to cart · Rs. 450'), findsOneWidget);
    await tester.tap(find.byTooltip('Add one more').last);
    await tester.pump();
    await tester.tap(find.text('+Rs. 200'));
    await tester.pump();
    await tester.tap(find.text('Add to cart · Rs. 1,100'));
    await tester.pumpAndSettle();
    final cart = OrderCarts.instance.forRestaurant('r1');
    expect(cart.quantity(menu[0]), 2);
    expect(cart.quantity(menu[3]), 1);
    // Opened again it can be taken out.
    await tester.tap(find.text('Zinger Burger'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove one').last);
    await tester.pump();
    await tester.tap(find.byTooltip('Remove one').last);
    await tester.pump();
    await tester.tap(find.text('Remove from cart'));
    await tester.pumpAndSettle();
    expect(cart.quantity(menu[0]), 0);
  });

  testWidgets('cart page: delivery needs an address, pick-up does not ask for one', (tester) async {
    phone(tester, const Size(390, 1700));
    OrderCarts.instance.forRestaurant('r1').change(menu[0], 1);
    await tester.pumpWidget(app(cartButton(restaurant(charges: 80))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Rs. 80'), findsOneWidget);
    // The charge is known, so it is in the total.
    expect(find.textContaining('with delivery'), findsOneWidget);
    expect(find.textContaining('without delivery'), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'Ali');
    await tester.enterText(find.byType(TextField).at(1), '0300 1234567');
    await tester.tap(find.text('Send order on WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.text('Type your address, or share your exact location'), findsOneWidget);
    await tester.tap(find.text('Pick-up'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery address'), findsNothing);
    expect(find.text('Share my exact location'), findsNothing);
    expect(find.text('Rs. 80'), findsNothing);
  });

  testWidgets('a restaurant that does not deliver starts on pick-up', (tester) async {
    phone(tester, const Size(390, 1500));
    OrderCarts.instance.forRestaurant('r1').change(menu[0], 1);
    await tester.pumpWidget(app(cartButton(restaurant(delivers: false, charges: null))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery address'), findsNothing);
  });

  testWidgets('empty cart, and the welcome page with its real ways to log in', (tester) async {
    await tester.pumpWidget(app(const Scaffold(body: CartTab())));
    expect(find.text('Hungry?'), findsOneWidget);
    await tester.pumpWidget(app(const AccountScreen(key: Key('w'), welcome: true)));
    await tester.pump();
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Continue with phone'), findsOneWidget);
    expect(find.text('Log in'), findsNothing);
    await tester.ensureVisible(find.text('Continue with email'));
    await tester.tap(find.text('Continue with email'));
    await tester.pump();
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('banners slide by themselves, and stop when paused', (tester) async {
    PromoSlide slide(String t) => PromoSlide(title: t, action: 'Go', picture: const SizedBox(), onTap: () {});
    await tester.pumpWidget(app(Scaffold(body: PromoSlider([slide('One'), slide('Two')]))));
    expect(find.text('One'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
