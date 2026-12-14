import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/repositories/recent_searches.dart';
import 'package:foodconnect_pakistan/ui/offline_banner.dart';
import 'package:foodconnect_pakistan/utils/opening_hours.dart';
import 'package:foodconnect_pakistan/utils/share_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime at(int hour, int minute) => DateTime(2026, 1, 1, hour, minute);

void main() {
  group('opening hours countdown', () {
    test('minutes until close, same day', () {
      expect(OpeningHours.minutesUntilClose('11:00', '23:00', at(22, 35)), 25);
      expect(OpeningHours.minutesUntilClose('11:00', '23:00', at(11, 0)), 720);
      expect(OpeningHours.minutesUntilClose('11:00', '23:00', at(23, 0)), -1); // closed
    });

    test('minutes until close, past midnight', () {
      expect(OpeningHours.minutesUntilClose('18:00', '02:00', at(23, 30)), 150);
      expect(OpeningHours.minutesUntilClose('18:00', '02:00', at(1, 45)), 15);
      expect(OpeningHours.minutesUntilClose('18:00', '02:00', at(3, 0)), -1);
    });

    test('minutes until open', () {
      expect(OpeningHours.minutesUntilOpen('11:00', '23:00', at(10, 20)), 40);
      expect(OpeningHours.minutesUntilOpen('11:00', '23:00', at(23, 30)), 690); // opens tomorrow
      expect(OpeningHours.minutesUntilOpen('18:00', '02:00', at(2, 0)), 960);
      expect(OpeningHours.minutesUntilOpen('18:00', '02:00', at(19, 0)), -1); // open
    });

    test('unknown or 24 hours gives -1', () {
      expect(OpeningHours.minutesUntilClose(null, '23:00', at(12, 0)), -1);
      expect(OpeningHours.minutesUntilOpen('11:00', 'late', at(12, 0)), -1);
      expect(OpeningHours.minutesUntilClose('09:00', '09:00', at(12, 0)), -1);
      expect(OpeningHours.minutesUntilOpen('09:00', '09:00', at(12, 0)), -1);
    });

    test('status labels', () {
      expect(OpeningHours.statusAt(null, null, at(12, 0)), isNull);
      expect(OpeningHours.statusAt('11:00', '23:00', at(12, 0))!.text, 'Open now');
      final closing = OpeningHours.statusAt('11:00', '23:00', at(22, 35))!;
      expect(closing.text, 'Closes in 25 min');
      expect(closing.soon, isTrue);
      expect(OpeningHours.statusAt('11:00', '23:00', at(22, 0))!.text, 'Closes in 60 min');
      expect(OpeningHours.statusAt('18:00', '02:00', at(1, 30))!.text, 'Closes in 30 min');
      expect(OpeningHours.statusAt('11:00', '23:00', at(10, 20))!.text, 'Opens in 40 min');
      final closed = OpeningHours.statusAt('11:00', '23:00', at(8, 0))!;
      expect(closed.text, 'Closed · opens 11:00 AM');
      expect(closed.open, isFalse);
      expect(OpeningHours.statusAt('00:00', '00:00', at(3, 0))!.text, 'Open now'); // 24 hours
    });
  });

  group('share text', () {
    test('restaurant with every detail', () {
      expect(
        ShareText.restaurantText('Found on City Food Cart', 'Yadgar', 'BBQ', 'Main Bazaar, Hasilpur',
            '11:00 AM – 11:00 PM', '0300-1234567', '0311-7654321'),
        '🍽️ Yadgar\nBBQ\n📍 Main Bazaar, Hasilpur\n🕒 11:00 AM – 11:00 PM\n📞 0300-1234567\n'
        '💬 WhatsApp: 0311-7654321\n\nFound on City Food Cart',
      );
    });

    test('restaurant leaves out empty details and a WhatsApp equal to the phone', () {
      expect(ShareText.restaurantText('F', 'Yadgar', ' ', null, null, '0300', ' 0300 '), '🍽️ Yadgar\n📞 0300\n\nF');
    });

    test('rider', () {
      expect(
        ShareText.riderText('F', 'Ali', 'Motorcycle', 'Lahore', ['Gulberg', 'DHA'], '0300', null),
        '🛵 Ali\nMotorcycle · Lahore\n📍 Gulberg, DHA\n📞 0300\n\nF',
      );
      expect(ShareText.riderText('F', 'Ali', null, 'Lahore', const [], null, '0301'),
          '🛵 Ali\nLahore\n💬 WhatsApp: 0301\n\nF');
      expect(ShareText.riderText('F', 'Ali', 'Bicycle', '', null, null, null), '🛵 Ali\nBicycle\n\nF');
    });
  });

  group('recent searches', () {
    test('newest first, de-duplicated ignoring case', () {
      expect(RecentSearches.withQuery(['pizza', 'biryani'], 'Biryani', 8), ['Biryani', 'pizza']);
      expect(RecentSearches.withQuery(const [], '  karahi  ', 8), ['karahi']);
    });

    test('blank and one-letter queries are not kept', () {
      expect(RecentSearches.withQuery(['pizza'], ' ', 8), ['pizza']);
      expect(RecentSearches.withQuery(['pizza'], 'a', 8), ['pizza']);
      expect(RecentSearches.withQuery(['pizza'], null, 8), ['pizza']);
    });

    test('at most max, oldest dropped', () {
      final full = [for (var i = 0; i < 8; i++) 'q$i'];
      final updated = RecentSearches.withQuery(full, 'new', RecentSearches.max);
      expect(updated.length, 8);
      expect(updated.first, 'new');
      expect(updated.last, 'q6');
    });

    test('stored, then cleared', () async {
      SharedPreferences.setMockInitialValues({});
      final recent = RecentSearches.instance;
      await recent.clear();
      await recent.add('pizza');
      await recent.add('burger');
      await recent.add('PIZZA');
      expect(recent.items, ['PIZZA', 'burger']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('recent_searches'), ['PIZZA', 'burger']);
      await recent.clear();
      expect(recent.items, isEmpty);
      expect(prefs.getStringList('recent_searches'), isNull);
    });
  });

  testWidgets('offline banner shows offline, then back online for a moment', (tester) async {
    var online = false;
    OfflineBanner.isOnline = () async => online;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: OfflineBanner())));
    await tester.pump();
    expect(find.text('You’re offline · showing saved info'), findsOneWidget);

    online = true;
    await tester.pump(OfflineBanner.checkEvery);
    await tester.pump();
    expect(find.text('You’re offline · showing saved info'), findsNothing);
    expect(find.text('Back online · pull down to refresh'), findsOneWidget);

    await tester.pump(OfflineBanner.backOnlineFor);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Back online · pull down to refresh'), findsNothing);
    await tester.pumpWidget(const SizedBox()); // stops the timers
  });
}
