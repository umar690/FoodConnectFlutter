import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/app_data.dart';
import 'package:foodconnect_pakistan/repositories/places_repository.dart';
import 'package:foodconnect_pakistan/ui/helper_bot_view.dart';
import 'package:foodconnect_pakistan/ui/restaurant_list_screen.dart';
import 'package:foodconnect_pakistan/ui/shell.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/food_pictures.dart';
import 'package:foodconnect_pakistan/ui/food_picture.dart';
import 'package:foodconnect_pakistan/utils/helper_bot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _grill = Restaurant(
  restaurantId: 'g',
  restaurantName: 'Test Grill',
  category: 'BBQ',
  cityId: CityRepository.defaultCityId,
  openingTime: '10:00',
  closingTime: '22:00',
  deliveryAvailable: true,
);
final _hfc = Restaurant(
  restaurantId: 'h',
  restaurantName: 'HFC Hasilpur',
  category: 'Fast Food',
  cityId: CityRepository.defaultCityId,
  openingTime: '18:00',
  closingTime: '23:00',
);
MenuItem _d(String id, String r, String name, double price, {String? section, bool on = true}) =>
    MenuItem(itemId: id, restaurantId: r, itemName: name, category: section, price: price, isAvailable: on);
final _dishes = [
  _d('1', 'h', 'Zinger Burger', 450, section: 'Burgers'),
  _d('2', 'g', 'Beef Burger', 600, section: 'Burgers'),
  _d('3', 'h', 'Chicken Burger', 350, section: 'Burgers'),
  _d('4', 'h', 'Old Burger', 100, section: 'Burgers', on: false),
  _d('5', 'g', 'Chicken Biryani', 300, section: 'Rice'),
  _d('6', 'g', 'Soft Drink (345 ml)', 80, section: 'Drinks'),
  _d('7', 'elsewhere', 'Cheap Burger', 60, section: 'Burgers'),
];

BotReply _ask(String q, {int hour = 12}) =>
    HelperBot.answer(q, restaurants: [_grill, _hfc], dishes: _dishes, now: DateTime(2026, 1, 1, hour));
List<String?> _names(BotReply r) => [for (final d in r.dishes) d.itemName];

/// The real font, so widths are as on a phone (tests use a font of wide squares otherwise).
Future<bool> _realFont() async {
  final file = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf');
  if (!file.existsSync()) return false;
  final bytes = file.readAsBytesSync();
  await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  return true;
}

void main() {
  group('Cart Bot answers', () {
    test('a dish: available ones of this city, cheapest first', () {
      for (final q in ['burger', 'I want burgers please', 'mujhe burger chahiye', 'برگر چاہیے']) {
        expect(_names(_ask(q)), ['Chicken Burger', 'Zinger Burger', 'Beef Burger'], reason: q);
      }
      expect(_names(_ask('beef burger')), ['Beef Burger']);
      expect(_names(_ask('briyani price')), ['Chicken Biryani']);
    });

    test('a price limit, in English, Roman Urdu and Urdu', () {
      for (final q in ['Burgers under 500', 'burger 500 tak', 'Rs500 burger', '۵۰۰ سے کم میں برگر']) {
        expect(_names(_ask(q)), ['Chicken Burger', 'Zinger Burger'], reason: q);
      }
      final none = _ask('burger under 200');
      expect(none.text, contains('Rs. 350'));
      expect(none.dishes.first.itemName, 'Chicken Burger');
      // Without a dish: meals only, no drinks.
      expect(_names(_ask('anything under 320')), ['Chicken Biryani']);
      expect(_names(_ask('sasta khana')).first, 'Chicken Biryani');
    });

    test('restaurants: by name, open now, delivery', () {
      expect(_ask('hfc').places.single, _hfc);
      expect(_ask('hfc').text, contains('Closed'));
      expect(_ask('what is open now?').places, [_grill]);
      expect(_ask('kaun khula hai', hour: 19).places, [_grill, _hfc]);
      expect(_ask('open now', hour: 3).places, isEmpty);
      expect(_ask('who delivers').places, [_grill]);
    });

    test('how the app works', () {
      BotAction action(String q) => _ask(q).actions.first;
      expect(action('Where is my order?'), BotAction.orders);
      expect(action('mera order kahan hai'), BotAction.orders);
      expect(action('میرا آرڈر کہاں ہے؟'), BotAction.orders);
      expect(_ask('cancel my order').text, contains('Cancel order'));
      expect(action('How do I order?'), BotAction.restaurants);
      expect(action('any deals?'), BotAction.deals);
      expect(action('riders'), BotAction.riders);
      expect(action('i want to become a rider'), BotAction.registerRider);
      expect(action('register my restaurant'), BotAction.registerRestaurant);
      expect(_ask('can I pay with card').text, contains('directly'));
    });

    test('something to eat, small talk, and what it does not know', () {
      final names = _names(_ask('What should I eat?'));
      expect(names, isNotEmpty);
      expect(names, isNot(contains('Soft Drink (345 ml)')));
      expect(_ask('hello').text, HelperBot.greeting().text);
      expect(_ask('   ').text, HelperBot.greeting().text);
      expect(_ask('sushi').dishes, isEmpty);
      expect(_ask('sushi').text, contains('couldn’t find'));
      expect(HelperBot.answer('food', restaurants: [], dishes: [], now: DateTime(2026)).text, isNotEmpty);
    });

    test('every suggestion gets a real answer, in both languages', () {
      addTearDown(() => AppLanguage.instance.setForTest('en'));
      for (final language in ['en', 'ur']) {
        AppLanguage.instance.setForTest(language);
        for (final s in HelperBot.suggestions()) {
          final r = _ask(s);
          expect(r.dishes.length + r.places.length + r.actions.length, greaterThan(0), reason: s);
        }
      }
    });
  });

  group('food pictures', () {
    test('every picture is in the app', () {
      for (final p in {...FoodPictures.all, ...FoodPicture.drawings}) {
        expect(File(FoodPicture.asset(p)).existsSync(), isTrue, reason: p);
      }
    });

    test('dishes get the right one', () {
      const right = {
        'Zinger Burger': 'hamburger',
        'Double Patty Burger': 'hamburger',
        'Pizza Burger': 'hamburger',
        'Chicken Tikka Pizza (Large)': 'pizza',
        'Zinger Paratha Roll': 'burrito',
        'Chicken Shawarma': 'stuffed_flatbread',
        'Chicken Spring Rolls (4 pcs)': 'spring_rolls',
        'Hot Wings (6 pcs)': 'poultry_leg',
        'Seekh Kabab (4 pcs)': 'seekh_kabab',
        'Malai Boti (10 pcs)': 'tikka_boti',
        'Mutton Karahi (Half)': 'karahi',
        'Chicken Karahi (Full)': 'karahi',
        'Egg Fried Rice': 'cooked_rice',
        'Chicken Patty': 'croissant',
        'Nan Khatai (1 kg)': 'cookie',
        'Roghni Naan': 'naan',
        'Halwa Puri': 'roti',
        'Garlic Sauce': 'garlic_sauce',
        'Cold Coffee': 'bubble_tea',
        'Green Tea (Kahwa)': 'teacup_without_handle',
        'Doodh Patti Chai': 'hot_beverage',
        'Soft Drink (1.5 L)': 'soda_bottle',
        'Soft Drink (345 ml)': 'cup_with_straw',
        'Steak': 'cut_of_meat',
      };
      right.forEach((dish, picture) => expect(FoodPictures.forDish(dish, null), picture, reason: dish));
      expect(FoodPictures.forDish('Family Special', 'Pizza'), 'pizza');
      expect(FoodPictures.forDish('Something new', null), FoodPictures.plate);
      expect(FoodPictures.forRestaurant('Cafes / Pizza'), 'hot_beverage');
    });

    test('every dish and food type that comes with the app has its own', () {
      final data = jsonDecode(File('assets/starter_data.json').readAsStringSync());
      final plain = <String>{};
      void look(Object? o) {
        if (o is List) o.forEach(look);
        if (o is! Map) return;
        final name = o['itemName'];
        if (name is String && FoodPictures.forDish(name, o['category'] as String?) == FoodPictures.plate) {
          plain.add(name);
        }
        o.values.forEach(look);
      }

      look(data);
      expect(plain, isEmpty);
    });
  });

  group('tabs', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() {
      AppData.instance
        ..restaurants = const []
        ..menuItems = const []
        ..loaded = false;
      AppLanguage.instance.setForTest('en');
    });

    Future<void> open(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(360, 720)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppData.instance
        ..restaurants = [_grill, _hfc]
        ..menuItems = _dishes
        ..loaded = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 720),
              disableAnimations: true,
              textScaler: TextScaler.linear(1.4),
            ),
            child: const MainShell(),
          ),
        ),
      );
      // The phone has no location here: choose the city when asked.
      final city = find.descendant(
        of: find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog),
        matching: find.text('Hasilpur'),
      );
      for (var i = 0; i < 15 && city.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.tap(city.last);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    /// Lets the internet check under the tabs run out.
    Future<void> done(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    }

    testWidgets('Restaurants is second, on one line, and Back returns to Home', (tester) async {
      final real = (await tester.runAsync(_realFont))!;
      await open(tester);
      final bar = find.byType(NavigationBar);
      final labels = tester
          .widgetList<NavigationDestination>(find.descendant(of: bar, matching: find.byType(NavigationDestination)))
          .map((d) => d.label);
      expect(labels, ['Home', 'Restaurants', 'Riders', 'Search', 'Cart', 'Account']);
      final label = find.descendant(of: bar, matching: find.text('Restaurants')).first;
      if (real) expect(tester.getSize(label).height, lessThan(20));
      expect(find.byType(RestaurantListScreen, skipOffstage: false), findsNothing);

      await tester.tap(label);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RestaurantListScreen), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);

      // Back closes the search first, then goes Home.
      final field = find.descendant(of: find.byType(RestaurantListScreen), matching: find.byType(TextField));
      await tester.enterText(field, 'grill');
      await tester.pump(const Duration(seconds: 1));
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(find.byType(RestaurantListScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<NavigationBar>(bar).selectedIndex, 0);
      expect(tester.takeException(), isNull);
      await done(tester);
    });

    testWidgets('the robot opens a chat, answers, and leaves the Cart alone', (tester) async {
      await open(tester);
      await tester.tap(find.byType(BotFace));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Cart Bot'), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byType(BotChat), matching: find.byType(TextField)), 'burger');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Chicken Burger'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BotChat), findsNothing);
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Cart')).first);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BotButton), findsNothing);
      await done(tester);
    });
  });
}
