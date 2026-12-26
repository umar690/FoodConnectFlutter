import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/customer_contact.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/saved_addresses.dart';
import 'package:foodconnect_pakistan/ui/order_sheet.dart';
import 'package:foodconnect_pakistan/ui/saved_addresses_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const home = SavedAddress(kind: AddressKind.home, address: 'House 12, Model Town', pin: (29.69, 72.55));
const work = SavedAddress(kind: AddressKind.work, address: 'Shop 4, Main Bazaar');
const ammi = SavedAddress(kind: AddressKind.other, name: 'Ammi', address: 'Street 3, Satellite Town');

Widget app(Widget child, {TextDirection dir = TextDirection.ltr, double text = 1}) => MaterialApp(
  theme: buildTheme(),
  home: child,
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: Directionality(textDirection: dir, child: c!),
  ),
);

void phone(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Future<void> openCart(WidgetTester t, {TextDirection dir = TextDirection.ltr, double text = 1}) async {
  final r = Restaurant(
    restaurantId: 'r1',
    restaurantName: 'Savour Foods',
    phoneNumber: '0300 1234567',
    whatsappNumber: '0300 1234567',
    deliveryAvailable: true,
  );
  OrderCarts.instance.clearAll();
  OrderCarts.instance
      .forRestaurant('r1')
      .change(MenuItem(itemId: '1', itemName: 'Zinger Burger', category: 'Burgers', price: 450), 1);
  await t.pumpWidget(
    app(
      Scaffold(
        body: Builder(builder: (c) => TextButton(onPressed: () => showOrderSheet(c, r), child: const Text('open'))),
      ),
      dir: dir,
      text: text,
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

String typed(WidgetTester t) =>
    t.widget<TextField>(find.widgetWithText(TextField, 'Delivery address')).controller!.text;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('kept in order, replaced by name, and read back the same', () async {
    await SavedAddresses.save(ammi);
    await SavedAddresses.save(work);
    await SavedAddresses.save(home);
    expect((await SavedAddresses.load()).map((a) => a.label), ['Home', 'Work', 'Ammi']);
    expect((await SavedAddresses.load()).first.pin, (29.69, 72.55));
    // The same name again (any capitals) replaces it.
    await SavedAddresses.save(const SavedAddress(kind: AddressKind.other, name: 'AMMI', address: 'New street'));
    final list = await SavedAddresses.load();
    expect((list.length, list.last.address), (3, 'New street'));
    // Renamed, not doubled; taking another's name replaces that one.
    await SavedAddresses.save(const SavedAddress(kind: AddressKind.work, address: 'New street'), old: list.last);
    expect((await SavedAddresses.load()).map((a) => a.address), ['House 12, Model Town', 'New street']);
    await SavedAddresses.delete(home);
    expect((await SavedAddresses.load()).map((a) => a.kind), [AddressKind.work]);
  });

  test('damaged or empty entries are skipped', () {
    expect(SavedAddresses.decode('not json'), isEmpty);
    expect(SavedAddresses.decode('{"a":1}'), isEmpty);
    expect(SavedAddresses.decode('[{"kind":"home"},{"kind":"x","address":"a"},{"kind":"work","address":"B"},5]').length, 1);
    expect(const SavedAddress(kind: AddressKind.other, address: 'a').isValid, isFalse);
    expect(const SavedAddress(kind: AddressKind.home, pin: (1, 2)).isValid, isTrue);
  });

  testWidgets('cart: one tap fills the address and its exact location; typing makes it another place', (t) async {
    phone(t, const Size(390, 1800));
    await SavedAddresses.save(home);
    await SavedAddresses.save(work);
    await openCart(t);
    expect(typed(t), isEmpty);
    expect(find.text('Save this address'), findsNothing);
    await t.tap(find.text('Home'));
    await t.pumpAndSettle();
    expect(typed(t), 'House 12, Model Town');
    expect(find.textContaining('Saved with Home'), findsOneWidget);
    await t.tap(find.text('Work'));
    await t.pumpAndSettle();
    expect(typed(t), 'Shop 4, Main Bazaar');
    expect(find.textContaining('Exact location added'), findsNothing); // not home's location
    await t.tap(find.text('Home'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Delivery address'), 'Somewhere else');
    await t.pumpAndSettle();
    expect(find.textContaining('Exact location added'), findsNothing);
    expect(find.text('Save this address'), findsOneWidget);
  });

  testWidgets('cart: the last address comes back with its saved exact location', (t) async {
    phone(t, const Size(390, 1800));
    await SavedAddresses.save(home);
    await const CustomerContact(name: 'Ali', phone: '0300 1234567', address: 'House 12, Model Town').save();
    await openCart(t);
    expect(find.textContaining('Saved with Home'), findsOneWidget);
  });

  testWidgets('cart: save what was typed under a name', (t) async {
    phone(t, const Size(390, 1800));
    await openCart(t);
    await t.enterText(find.widgetWithText(TextField, 'Delivery address'), 'Street 3');
    await t.pumpAndSettle();
    await t.tap(find.text('Save this address'));
    await t.pumpAndSettle();
    await t.tap(find.text('Other'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Give this address a name'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Name, for example Shop'), 'Ammi');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle(const Duration(seconds: 5));
    expect((await SavedAddresses.load()).single.label, 'Ammi');
    expect(find.text('Ammi'), findsOneWidget);
    expect(find.text('Save this address'), findsNothing);
  });

  testWidgets('page: warns before replacing, and deletes after asking', (t) async {
    phone(t, const Size(390, 1000));
    await SavedAddresses.save(home);
    await SavedAddresses.save(ammi);
    await t.pumpWidget(app(const SavedAddressesScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('Ammi'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'Home'));
    await t.pumpAndSettle();
    expect(find.text('This replaces the address you saved as Home.'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Delete').last);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Delete'));
    await t.pumpAndSettle();
    expect(find.text('Ammi'), findsNothing);
    expect((await SavedAddresses.load()).single.kind, AddressKind.home);
  });

  testWidgets('fits a small phone, in English and Urdu, large text and dark', (t) async {
    phone(t, const Size(320, 568));
    for (final (lang, dir, text, dark) in [
      ('en', TextDirection.ltr, 1.4, true),
      ('ur', TextDirection.rtl, 1.2, false),
    ]) {
      await SavedAddresses.clear();
      await AppLanguage.instance.set(lang);
      AppColors.use(AppPalette.saffron, dark: dark);
      await t.pumpWidget(app(const SavedAddressesScreen(), dir: dir, text: text));
      await t.pumpAndSettle();
      for (final a in [home, work, ammi]) {
        await SavedAddresses.save(a);
      }
      await t.pumpWidget(app(const SizedBox(), dir: dir, text: text));
      await t.pumpWidget(app(const SavedAddressesScreen(), dir: dir, text: text));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Ammi'), 80);
      await t.pumpAndSettle();
      await t.tap(find.text('Ammi'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'form $lang');
      await t.pumpWidget(const SizedBox());
      await openCart(t, dir: dir, text: text);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'cart $lang');
      await t.pumpWidget(const SizedBox());
    }
    await AppLanguage.instance.set('en');
    AppColors.use(AppPalette.saffron);
  });
}
