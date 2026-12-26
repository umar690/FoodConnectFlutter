import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/repositories/owner_repository.dart';
import 'package:foodconnect_pakistan/repositories/promo_codes.dart';
import 'package:foodconnect_pakistan/ui/menu_screen.dart';
import 'package:foodconnect_pakistan/ui/order_sheet.dart';
import 'package:foodconnect_pakistan/ui/promo_box.dart';
import 'package:foodconnect_pakistan/ui/promo_codes_screen.dart';
import 'package:foodconnect_pakistan/ui/promo_popup.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/validators.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime.utc(2026, 12, 26, 10);

PromoCode percent({
  double value = 20,
  double minOrder = 0,
  double? most,
  DateTime? ends,
  bool active = true,
  String code = 'EID20',
}) => PromoCode(
  restaurantId: 'r1',
  code: code,
  isPercent: true,
  value: value,
  minOrder: minOrder,
  maxDiscount: most,
  endsAt: ends,
  isActive: active,
);

const rupees = PromoCode(restaurantId: 'r1', code: 'SAVE100', isPercent: false, value: 100, minOrder: 500);

Restaurant restaurant({double? minimum, bool login = true}) => Restaurant(
  restaurantId: 'r1',
  restaurantName: 'Savour Foods Hasilpur',
  phoneNumber: '0300 1234567',
  whatsappNumber: '0300 1234567',
  deliveryAvailable: true,
  deliveryCharges: 0,
  minOrderAmount: minimum,
  approvalStatus: Restaurant.statusApproved,
  hasOwnerLogin: login,
);

final burger = MenuItem(itemId: '1', itemName: 'Zinger Burger', category: 'Burgers', price: 450);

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

Future<void> openCart(
  WidgetTester tester,
  Restaurant r, {
  TextDirection dir = TextDirection.ltr,
  double text = 1,
}) async {
  await tester.pumpWidget(
    app(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(onPressed: () => showOrderSheet(context, r), child: const Text('open')),
        ),
      ),
      dir: dir,
      text: text,
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderCarts.instance.clearAll();
    PromoLookup.find = (_, code) async => code == 'EID20' ? percent() : null;
    PromoLookup.public = (_) async => [percent()];
  });

  group('discount', () {
    test('a percentage is whole rupees, with a limit', () {
      expect(percent().discountFor(2360, now), 472);
      expect(percent(value: 15).discountFor(333, now), 49); // 49.95 rounds down
      expect(percent(most: 200).discountFor(2360, now), 200);
    });

    test('an amount needs its smallest order', () {
      expect(rupees.discountFor(499, now), 0);
      expect(rupees.stateFor(499, now), PromoState.belowMinimum);
      expect(rupees.discountFor(500, now), 100);
    });

    test('never the whole order, never when off', () {
      const wrong = PromoCode(restaurantId: 'r1', code: 'ALL', isPercent: false, value: 100);
      expect(wrong.discountFor(100, now), 0);
      expect(percent(active: false).discountFor(1000, now), 0);
      expect(percent().discountFor(0, now), 0);
    });

    test('works until the end of its last day in Pakistan', () {
      final p = percent(ends: PromoCode.endOfDay(DateTime(2026, 12, 31)));
      expect(p.endsAt, DateTime.utc(2026, 12, 31, 19));
      expect(p.lastDay, DateTime(2026, 12, 31));
      expect(p.stateFor(500, DateTime.utc(2026, 12, 31, 18, 59)), PromoState.ok);
      expect(p.stateFor(500, DateTime.utc(2026, 12, 31, 19)), PromoState.ended);
    });
  });

  test('typed codes are tidied; only 3 to 12 letters and numbers are codes', () {
    expect(PromoCode.normalize(' eid-20 '), 'EID20');
    expect(PromoCode.isValidCode('EID20'), isTrue);
    expect(PromoCode.isValidCode('AB'), isFalse);
    expect(PromoCode.isValidCode('ABCDEFGHIJKLM'), isFalse);
    expect(PromoCode.docId('r1', 'EID20'), 'r1_EID20');
  });

  test('saved and read back the same, with only the fields the rules allow', () {
    final p = percent(minOrder: 500, most: 200, ends: PromoCode.endOfDay(DateTime(2027, 1, 31)));
    final m = p.toMap();
    expect(m.keys, [
      'restaurantId', 'code', 'kind', 'value', 'minOrder', 'maxDiscount', 'endsAt', 'isActive', 'isPublic', //
    ]);
    final back = PromoCode.fromMap(m);
    expect((back.code, back.isPercent, back.value, back.minOrder, back.maxDiscount), ('EID20', true, 20, 500, 200));
    expect(back.lastDay, DateTime(2027, 1, 31));
    expect(rupees.toMap().containsKey('maxDiscount'), isFalse);
    expect(percent(most: 200).terms, 'Up to Rs. 200');
    expect(percent().terms, isEmpty);
  });

  test('form checks', () {
    Set<PromoField> check({
      String code = 'EID20',
      bool percent = true,
      String value = '20',
      String min = '',
      String most = '',
    }) => validatePromo(code: code, isPercent: percent, value: value, minOrder: min, maxDiscount: most);
    expect(check(), isEmpty);
    expect(check(code: 'E'), {PromoField.code});
    expect(check(value: '95'), {PromoField.value});
    expect(check(value: ''), {PromoField.value});
    expect(check(percent: false, value: '100', min: '500'), isEmpty);
    expect(check(percent: false, value: '100'), {PromoField.minOrder}); // free food otherwise
    expect(check(percent: false, value: '100', min: '100'), {PromoField.minOrder});
    expect(check(most: '0'), {PromoField.maxDiscount});
  });

  test('the cart keeps the code; the message shows subtotal, code and total', () {
    final cart = OrderCarts().forRestaurant('r1')..change(burger, 2);
    expect(cart.message(), contains('Total: Rs. 900'));
    expect(cart.message(), isNot(contains('Subtotal')));
    cart.promo = percent();
    expect((cart.total, cart.discount, cart.payable), (900, 180, 720));
    expect(cart.message(), contains('Subtotal: Rs. 900\nPromo code EID20: Rs. 180 off\nTotal: Rs. 720'));
    cart.promo = percent(minOrder: 1000);
    expect(cart.payable, 900);
    expect(cart.message(), isNot(contains('Promo')));
    cart.clear();
    expect(cart.promo, isNull);
  });

  test('the order keeps the code, the discount and what is left to pay', () {
    Map<String, dynamic> order({String? code, double discount = 0}) => OrderRequests.newRequest(
      customerUid: 'u',
      restaurantId: 'r1',
      lines: ['Zinger Burger × 2'],
      itemCount: 2,
      total: 720,
      pickupCode: '1234',
      createdAt: now,
      promoCode: code,
      discount: discount,
    );
    expect(order().containsKey('promoCode'), isFalse);
    expect(order().containsKey('discount'), isFalse);
    final o = OrderRequest.fromMap('o', order(code: 'EID20', discount: 180));
    expect((o.promoCode, o.discount, o.total, o.subtotal, o.hasDiscount), ('EID20', 180, 720, 900, true));
  });

  test('minimum order: deliveries only; saved only when there is or was one', () {
    expect(restaurant(minimum: 500).missingForDelivery(450), 50);
    expect(restaurant(minimum: 500).missingForDelivery(500), 0);
    expect(restaurant().missingForDelivery(1), 0);
    expect(Restaurant(minOrderAmount: 500, deliveryAvailable: false).missingForDelivery(1), 0);
    expect(OwnerAccess.ownerUpdate(restaurant()).containsKey('minOrderAmount'), isFalse);
    expect(OwnerAccess.ownerUpdate(restaurant(), clearMinimum: true), containsPair('minOrderAmount', null));
    expect(OwnerAccess.ownerUpdate(restaurant(minimum: 500)), containsPair('minOrderAmount', 500));
    expect(OwnerAccess.ownerFields, contains('minOrderAmount'));
    expect(Restaurant.fromMap('r1', restaurant(minimum: 500).toMap()).minOrderAmount, 500);
    expect(RestaurantValidator.parseMinimum('0'), isNull);
    expect(RestaurantValidator.parseMinimum('500'), 500);
    expect(
      RestaurantValidator.validateAdmin(
        name: 'Abc',
        cityId: 'c',
        area: 'Area',
        address: 'Address',
        category: 'Fast',
        delivery: 'yes',
        minimumText: '30000', //
      ),
      {RestaurantField.minimum},
    );
  });

  testWidgets('cart: a wrong code says so, a right one lowers the total, and it can be removed', (tester) async {
    phone(tester, const Size(390, 1600));
    OrderCarts.instance.forRestaurant('r1').change(burger, 2);
    await openCart(tester, restaurant());
    await tester.tap(find.text('Have a promo code?'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Promo code');
    await tester.enterText(field, 'nope');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('This restaurant has no such code. Check the spelling.'), findsOneWidget);
    await tester.enterText(field, 'eid20');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Discount (EID20)'), findsOneWidget);
    expect(find.text('- Rs. 180'), findsOneWidget);
    expect(find.text('Rs. 720'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Rs. 720'), findsNothing);
  });

  testWidgets('cart: no internet is not called a wrong code; a public code needs one tap', (tester) async {
    phone(tester, const Size(390, 1600));
    OrderCarts.instance.forRestaurant('r1').change(burger, 2);
    await openCart(tester, restaurant());
    await tester.tap(find.text('Have a promo code?'));
    await tester.pumpAndSettle();
    final find0 = PromoLookup.find;
    PromoLookup.find = (_, _) async => throw StateError('offline');
    await tester.tap(find.text('20% off with code EID20'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check your internet'), findsOneWidget);
    PromoLookup.find = find0;
    await tester.tap(find.text('20% off with code EID20'));
    await tester.pumpAndSettle();
    expect(find.text('Rs. 720'), findsOneWidget);
  });

  testWidgets('cart: a code that ended before sending is taken off and nothing is sent', (tester) async {
    phone(tester, const Size(390, 1600));
    final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 2);
    cart.promo = percent();
    await openCart(tester, restaurant());
    await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Ali Khan');
    await tester.enterText(find.widgetWithText(TextField, 'Phone number'), '0300 1234567');
    await tester.enterText(find.widgetWithText(TextField, 'Delivery address'), 'House 12, Model Town');
    PromoLookup.find = (_, _) async => percent(ends: DateTime.utc(2020));
    await tester.tap(find.text('Send order on WhatsApp'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('This code has ended.'), findsOneWidget);
    expect(cart.promo, isNull);
    expect(cart.isEmpty, isFalse);
    expect(find.text('Send order on WhatsApp'), findsOneWidget); // still on the cart page
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('cart: a small delivery order waits for the minimum, pick-up does not', (tester) async {
    phone(tester, const Size(390, 1600));
    OrderCarts.instance.forRestaurant('r1').change(burger, 1);
    await openCart(tester, restaurant(minimum: 600));
    bool canSend() =>
        tester
            .widget<ButtonStyleButton>(
              find.ancestor(of: find.text('Send order on WhatsApp'), matching: find.bySubtype<ButtonStyleButton>()),
            )
            .onPressed !=
        null;
    expect(find.text('Delivery starts from Rs. 600. Add Rs. 150 more, or choose pick-up.'), findsOneWidget);
    expect(canSend(), isFalse);
    await tester.tap(find.text('Pick-up'));
    await tester.pumpAndSettle();
    expect(canSend(), isTrue);
    await tester.tap(find.text('Delivery').first);
    await tester.tap(find.byTooltip('Add one more'));
    await tester.pumpAndSettle();
    expect(canSend(), isTrue);
  });

  testWidgets('a restaurant without an owner login has no code box', (tester) async {
    phone(tester, const Size(390, 1600));
    OrderCarts.instance.forRestaurant('r1').change(burger, 1);
    await openCart(tester, restaurant(login: false));
    expect(find.text('Have a promo code?'), findsNothing);
  });

  testWidgets('menu page: the minimum and public codes; a tap puts the code in the cart', (tester) async {
    phone(tester, const Size(390, 1400));
    await tester.pumpWidget(app(RestaurantMenuView(restaurant: restaurant(minimum: 500), items: [burger])));
    await tester.pumpAndSettle();
    expect(find.text('Special offer at ${restaurant().restaurantName}'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(OrderCarts.instance.forRestaurant('r1').promo, isNull);
    expect(find.text('Minimum order for delivery: Rs. 500'), findsOneWidget);
    await tester.tap(find.text('20% off with code EID20'));
    await tester.pump();
    expect(OrderCarts.instance.forRestaurant('r1').promo?.code, 'EID20');
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('offer popup: on every visit, puts the picked code in the cart, and not without a code', (tester) async {
    phone(tester, const Size(390, 1400));
    Future<void> visit() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(RestaurantMenuView(restaurant: restaurant(), items: [burger])));
      await tester.pumpAndSettle();
    }

    await visit();
    await tester.tap(find.text('Use this code'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('Use this code'), findsNothing);
    expect(OrderCarts.instance.forRestaurant('r1').promo?.code, 'EID20');

    PromoLookup.public = (_) async => [percent(), rupees];
    await visit(); // again, with a second offer
    expect(find.text('More offers here'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(PromoPopup), matching: find.byType(PromoTicket)));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(OrderCarts.instance.forRestaurant('r1').promo?.code, rupees.code);

    PromoLookup.public = (_) async => const [];
    await visit();
    expect(find.byType(PromoPopup), findsNothing);
  });

  testWidgets('owner form: checks the boxes, then saves the code', (tester) async {
    phone(tester, const Size(390, 1200));
    PromoCode? saved;
    await tester.pumpWidget(
      app(PromoForm(restaurant: restaurant(), taken: const {'OLD10'}, save: (p) async => saved = p)),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Code, for example EID20'), 'old10');
    await tester.enterText(find.widgetWithText(TextField, 'Discount in percent'), '20');
    await tester.tap(find.text('Save code'));
    await tester.pump();
    expect(find.text('You already have this code. Open it to change it.'), findsOneWidget);
    expect(saved, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Code, for example EID20'), 'eid20');
    await tester.enterText(find.widgetWithText(TextField, 'Smallest order (Rs., optional)'), '500');
    await tester.tap(find.text('Save code'));
    await tester.pumpAndSettle();
    expect(
      (saved?.code, saved?.value, saved?.minOrder, saved?.isPublic, saved?.isActive),
      ('EID20', 20, 500, true, true),
    );
  });

  testWidgets('every new part fits a small phone, in English and Urdu, large text and dark', (tester) async {
    phone(tester, const Size(320, 568));
    PromoLookup.public = (_) async => [
      percent(minOrder: 500, most: 200, ends: PromoCode.endOfDay(DateTime(2099, 1, 31))),
    ];
    for (final (lang, dir, text, dark) in [
      ('en', TextDirection.ltr, 1.0, false),
      ('en', TextDirection.ltr, 1.4, true),
      ('ur', TextDirection.rtl, 1.2, false),
    ]) {
      await AppLanguage.instance.set(lang);
      AppColors.use(AppPalette.saffron, dark: dark);
      OrderCarts.instance.clearAll();
      final cart = OrderCarts.instance.forRestaurant('r1')..change(burger, 1);
      for (final screen in [
        PromoCodesScreen(
          restaurant: restaurant(),
          codes: Stream.value([percent(minOrder: 500, most: 200, ends: PromoCode.endOfDay(DateTime(2099))), rupees]),
        ),
        PromoCodesScreen(restaurant: restaurant(), codes: Stream.value(const [])),
        PromoForm(restaurant: restaurant()),
        PromoForm(restaurant: restaurant(), existing: rupees),
        RestaurantMenuView(restaurant: restaurant(minimum: 500), items: [burger]),
        PromoPopup(restaurant: restaurant(), codes: [percent(minOrder: 500, most: 200), rupees, rupees]),
      ]) {
        await tester.pumpWidget(const SizedBox()); // a popup of the last screen goes too
        await tester.pumpWidget(app(screen, dir: dir, text: text));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '${screen.runtimeType} $lang $text');
      }
      await tester.pumpWidget(const SizedBox());
      for (final p in [null, percent(), percent(minOrder: 5000)]) {
        cart.promo = p;
        await openCart(tester, restaurant(minimum: 600), dir: dir, text: text);
        expect(tester.takeException(), isNull, reason: 'cart $lang $text ${p?.minOrder}');
        await tester.pumpWidget(const SizedBox());
      }
    }
    await AppLanguage.instance.set('en');
    AppColors.use(AppPalette.saffron);
  });
}
