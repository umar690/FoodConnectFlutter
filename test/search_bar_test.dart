import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/app_data.dart';
import 'package:foodconnect_pakistan/ui/cart_refresh.dart';
import 'package:foodconnect_pakistan/ui/restaurant_card.dart';
import 'package:foodconnect_pakistan/ui/restaurant_list_screen.dart';
import 'package:foodconnect_pakistan/ui/stretch_search_bar.dart';
import 'package:foodconnect_pakistan/utils/restaurant_search.dart';
import 'package:material_ui/material_ui.dart';

final _grill = Restaurant(
  restaurantId: 'a',
  restaurantName: 'Test Grill',
  category: 'BBQ',
  area: 'Main Bazaar',
  cityId: 'x',
);
final _cakes = Restaurant(restaurantId: 'b', restaurantName: 'Sample Cakes', category: 'Desserts', cityId: 'x');
final _dishes = [
  MenuItem(itemId: '1', restaurantId: 'b', itemName: 'Grill Sandwich'),
  MenuItem(itemId: '2', restaurantId: 'b', itemName: 'Brownie'),
];

void main() {
  test('finds by name, food type, area and dish; names first', () {
    List<String?> find(String q) => [
      for (final r in RestaurantSearch.find([_cakes, _grill], _dishes, q)) r.restaurantName,
    ];
    expect(find('  '), ['Sample Cakes', 'Test Grill']);
    expect(find('GRILL'), ['Test Grill', 'Sample Cakes']);
    expect(find('dessert'), ['Sample Cakes']);
    expect(find('bazaar'), ['Test Grill']);
    expect(find('brownie'), ['Sample Cakes']);
    expect(find('sushi'), isEmpty);
  });

  testWidgets('the bar stretches on tap, and X or Back shrinks it again', (tester) async {
    final query = TextEditingController();
    addTearDown(query.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StretchSearchBar(
            query: query,
            hint: 'Search',
            beside: const SizedBox(width: 90, child: Text('Map')),
          ),
        ),
      ),
    );
    double width() => tester.getSize(find.byType(TextField)).width;
    final small = width();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final middle = width();
    await tester.pumpAndSettle();
    expect(middle, greaterThan(small));
    expect(width(), greaterThan(middle));
    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(query.text, isEmpty);
    expect(width(), small);

    await tester.enterText(find.byType(TextField), 'cake');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(query.text, isEmpty);
    expect(find.byType(StretchSearchBar), findsOneWidget); // Back closed the search, not the page
  });

  testWidgets('the restaurant list searches and filters together, also on a small phone', (tester) async {
    final data = AppData.instance;
    final before = (data.restaurants, data.menuItems, data.loaded);
    data
      ..restaurants = [_cakes, _grill]
      ..menuItems = _dishes
      ..loaded = true;
    addTearDown(() {
      data
        ..restaurants = before.$1
        ..menuItems = before.$2
        ..loaded = before.$3;
    });
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const RestaurantListScreen(cityId: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RestaurantCard), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'brownie');
    await tester.pumpAndSettle();
    expect(find.text('Sample Cakes'), findsOneWidget);
    expect(find.text('Test Grill'), findsNothing);
    await tester.ensureVisible(find.text('Delivery available'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delivery available'));
    await tester.pumpAndSettle();
    expect(find.text('No results for “brownie”.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pulling down shows the cart until loading is done', (tester) async {
    final done = Completer<void>();
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartRefresh(
            onRefresh: () {
              loads++;
              return done.future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [SizedBox(height: 100, child: Text('row'))],
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CartRefresh)), const Size(800, 600));
    expect(find.byType(CartBadge), findsNothing);
    // Scrolling the other way does not bring it out.
    await tester.drag(find.text('row'), const Offset(0, -80));
    await tester.pump();
    expect(find.byType(CartBadge), findsNothing);
    await tester.pumpAndSettle();

    await tester.fling(find.text('row'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(loads, 1);
    expect(tester.widget<CartBadge>(find.byType(CartBadge)).drive, isNotNull);
    expect(tester.getTopLeft(find.byType(CartBadge)).dy, closeTo(16, 1));
    done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CartBadge), findsNothing);
  });

  test('the cart drives in, stops in the middle and drives out', () {
    expect(CartBadge.place(0), -1);
    expect(CartBadge.place(.5), 0);
    expect(CartBadge.place(1), closeTo(1, .001));
  });
}
