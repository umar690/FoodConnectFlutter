import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// The cards in the rows on Home and the map have a fixed height, but their labels get longer
/// when a restaurant is closed ("Closed · opens 11:00 AM"), so this must hold at any hour.
void main() {
  tearDown(() => AppLanguage.instance.setForTest('en'));

  String hhmm(DateTime t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';

  final now = DateTime.now();
  DateTime at(int minutes) => now.add(Duration(minutes: minutes));
  final hours = {
    'open': (hhmm(at(-120)), hhmm(at(240))),
    'closes soon': (hhmm(at(-120)), hhmm(at(30))),
    'opens soon': (hhmm(at(30)), hhmm(at(240))),
    'closed': (hhmm(at(180)), hhmm(at(300))),
  };

  for (final MapEntry(key: name, value: (opens, closes)) in hours.entries) {
    for (final language in ['en', 'ur']) {
      // Home, and the map's row (it has padding above and below).
      for (final height in [240.0, 228.0]) {
        testWidgets('$name, $language, row of ${height.toInt()}: everything fits', (t) async {
          AppLanguage.instance.setForTest(language);
          for (final delivery in [null, true, false]) {
            final r = Restaurant(
              restaurantId: 'r',
              restaurantName: 'Al Maida Pizza',
              category: 'Fast Food',
              openingTime: opens,
              closingTime: closes,
              deliveryAvailable: delivery,
            );
            await t.pumpWidget(
              MaterialApp(
                theme: buildTheme(),
                home: Scaffold(
                  body: SizedBox(
                    height: height,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [RestaurantCompactCard(r, onTap: () {})],
                    ),
                  ),
                ),
              ),
            );
            expect(t.takeException(), isNull, reason: 'delivery: $delivery');
            expect(t.getSize(find.byType(CoverImage)).height, greaterThan(50));
          }
        });
      }
    }
  }
}
