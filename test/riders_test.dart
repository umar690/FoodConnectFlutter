import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/ui/riders_tab.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/rider_online.dart';
import 'package:foodconnect_pakistan/utils/rider_ratings.dart';
import 'package:material_ui/material_ui.dart';

/// A moment in Pakistan time (UTC+5).
DateTime pk(int y, int m, int d, int h, [int min = 0]) => DateTime.utc(y, m, d, h, min).subtract(const Duration(hours: 5));

void main() {
  group('RiderOnline', () {
    test('online today until midnight Pakistan time', () {
      final since = pk(2026, 12, 14, 9);
      expect(RiderOnline.isOnlineToday(since, pk(2026, 12, 14, 23, 59)), isTrue);
      expect(RiderOnline.isOnlineToday(since, pk(2026, 12, 15, 0, 1)), isFalse);
      expect(RiderOnline.isOnlineToday(null, pk(2026, 12, 14, 10)), isFalse);
    });

    test('uses the Pakistan date, not UTC', () {
      // 01:00 in Pakistan is still the previous day in UTC.
      expect(RiderOnline.isOnlineToday(pk(2026, 12, 14, 1), pk(2026, 12, 14, 22)), isTrue);
      expect(RiderOnline.isOnlineToday(pk(2026, 12, 13, 23), pk(2026, 12, 14, 1)), isFalse);
    });

    test('a time well in the future does not count', () {
      final now = pk(2026, 12, 14, 10);
      expect(RiderOnline.isOnlineToday(now.add(const Duration(minutes: 5)), now), isTrue);
      expect(RiderOnline.isOnlineToday(now.add(const Duration(minutes: 30)), now), isFalse);
    });

    test('online riders first, order otherwise kept; online-only filter', () {
      final now = pk(2026, 12, 14, 12);
      final a = DeliveryRider(riderId: 'a');
      final b = DeliveryRider(riderId: 'b', onlineSince: pk(2026, 12, 14, 8));
      final c = DeliveryRider(riderId: 'c', onlineSince: pk(2026, 12, 13, 8));
      final d = DeliveryRider(riderId: 'd', onlineSince: pk(2026, 12, 14, 11));
      expect(RiderOnline.onlineFirst([a, b, c, d], now).map((r) => r.riderId), ['b', 'd', 'a', 'c']);
      expect(RiderOnline.onlineOnly([a, b, c, d], now).map((r) => r.riderId), ['b', 'd']);
    });

    test('onlineSince is read from Firestore and kept by toMap only when set', () {
      final r = DeliveryRider.fromMap('x', {'riderName': 'Ali', 'onlineSince': DateTime.utc(2026, 12, 14)});
      expect(r.onlineSince, DateTime.utc(2026, 12, 14));
      expect(r.toMap().containsKey('onlineSince'), isTrue);
      expect(DeliveryRider().toMap().containsKey('onlineSince'), isFalse);
    });
  });

  group('RiderRatings', () {
    test('doc id and valid stars', () {
      expect(RiderRatings.docId('r1', 'u1'), 'r1_u1');
      expect(RiderRatings.isValidStars(0), isFalse);
      expect(RiderRatings.isValidStars(1), isTrue);
      expect(RiderRatings.isValidStars(5), isTrue);
      expect(RiderRatings.isValidStars(6), isFalse);
    });

    test('summary ignores invalid ratings', () {
      expect(RiderRatings.summarize(null), isNull);
      expect(RiderRatings.summarize([0, 9, null]), isNull);
      final s = RiderRatings.summarize([5, 4, 4, 0, null])!;
      expect(s.count, 3);
      expect(s.average, closeTo(13 / 3, 1e-9));
    });

    test('average formatting and line', () {
      expect(RiderRatings.formatAverage(4.333), '4.3');
      expect(RiderRatings.formatAverage(4.25), '4.3');
      expect(RiderRatings.formatAverage(5), '5.0');
      expect(RiderRatings.line(const RatingSummary(4.5, 1)), '★ 4.5 (1 rating)');
      expect(RiderRatings.line(const RatingSummary(4.0, 12)), '★ 4.0 (12 ratings)');
    });

    test('rating reminder after a minute, not after a week', () {
      final now = DateTime(2026, 12, 14, 12);
      expect(RiderRatingReminder.shouldRemind(now.subtract(const Duration(seconds: 30)), now), isFalse);
      expect(RiderRatingReminder.shouldRemind(now.subtract(const Duration(minutes: 2)), now), isTrue);
      expect(RiderRatingReminder.shouldRemind(now.subtract(const Duration(days: 8)), now), isFalse);
      expect(RiderRatingReminder.shouldRemind(null, now), isFalse);
    });
  });

  group('RiderEdits', () {
    DeliveryRider rider({String name = 'Ali Khan', String phone = '03001234567', bool verified = true}) =>
        DeliveryRider(
          riderId: 'r',
          riderName: name,
          phoneNumber: phone,
          whatsappNumber: phone,
          cityId: 'hasilpur',
          cityName: 'Hasilpur',
          serviceAreas: ['Model Town'],
          vehicleType: DeliveryRider.vehicleMotorcycle,
          workingHours: '9-5',
          isVerified: verified,
        );

    test('only the rules-allowed fields are written', () {
      final update = RiderEdits.selfUpdate(rider(), rider()..workingHours = '10-6');
      // No plate before or after: older profiles don't get an empty vehicleNumber field.
      expect(update.keys.toSet(), RiderEdits.riderFields.toSet()..remove('vehicleNumber'));
      expect(update['workingHours'], '10-6');
      final withPlate = RiderEdits.selfUpdate(rider(), rider()..vehicleNumber = 'LEB-1234');
      expect(withPlate.keys.toSet(), RiderEdits.riderFields.toSet());
    });

    test('a changed plate unverifies, adding the first plate does not', () {
      expect(RiderEdits.needsReverify(rider(), rider()..vehicleNumber = 'LEB-1234'), isFalse);
      expect(RiderEdits.needsReverify(rider()..vehicleNumber = 'LEB-1234', rider()..vehicleNumber = 'LEB-1234'),
          isFalse);
      expect(RiderEdits.needsReverify(rider()..vehicleNumber = 'LEB-1234', rider()..vehicleNumber = 'LEB-9999'),
          isTrue);
      expect(RiderEdits.needsReverify(rider()..vehicleNumber = 'LEB-1234', rider()), isTrue);
    });

    test('new name or number unverifies a verified rider', () {
      expect(RiderEdits.needsReverify(rider(), rider(name: ' Ali Khan ')), isFalse);
      expect(RiderEdits.needsReverify(rider(), rider(name: 'Ali Raza')), isTrue);
      expect(RiderEdits.needsReverify(rider(), rider(phone: '03111234567')), isTrue);
      expect(RiderEdits.selfUpdate(rider(), rider(name: 'Ali Raza'))['isVerified'], isFalse);
      // Not verified yet: nothing to undo, and the rules don't need isVerified.
      expect(RiderEdits.selfUpdate(rider(verified: false), rider(name: 'Ali Raza')).containsKey('isVerified'), isFalse);
    });
  });

  group('Delivery type and New badge', () {
    test('WhatsApp message says what and where', () {
      expect(RiderDeliveryKind.message(RiderDeliveryKind.all[2].phrase, 'Model Town'),
          'Assalam-o-Alaikum, I found your contact on City Food Cart. I need delivery of medicine from a pharmacy '
          'in Model Town. Please let me know your availability and charges.');
      expect(RiderDeliveryKind.all, hasLength(4));
    });

    test('New for 14 days', () {
      final now = DateTime(2026, 12, 14);
      expect(RiderNew.isNew(null, now), isFalse);
      expect(RiderNew.isNew(now.subtract(const Duration(days: 13)), now), isTrue);
      expect(RiderNew.isNew(now.subtract(const Duration(days: 14)), now), isFalse);
      expect(RiderNew.isNew(now.add(const Duration(hours: 2)), now), isTrue);
    });
  });

  group('RiderCard', () {
    Widget app(Widget child) => MaterialApp(theme: buildTheme(), home: Scaffold(body: ListView(children: [child])));

    testWidgets('online, new rider with ratings', (tester) async {
      final r = DeliveryRider(
        riderId: 'r',
        riderName: 'Ali Khan',
        phoneNumber: '03001234567',
        whatsappNumber: '03001234567',
        vehicleType: DeliveryRider.vehicleMotorcycle,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        onlineSince: DateTime.now(),
      );
      await tester.pumpWidget(app(RiderCard(r, rating: const RatingSummary(4.5, 2), onRate: () {})));
      expect(find.text('● Online today'), findsOneWidget);
      expect(find.text('Available for deliveries'), findsNothing);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('★ 4.5 (2 ratings)'), findsOneWidget);
      expect(find.text('Rate this rider'), findsOneWidget);
    });

    testWidgets('own card: You, tip, Manage my profile, no customer actions', (tester) async {
      final r = DeliveryRider(
        riderId: 'me',
        riderName: 'Ali Khan',
        phoneNumber: '03001234567',
        whatsappNumber: '03001234567',
      );
      var managed = false;
      await tester.pumpWidget(app(RiderCard(r, mine: true, onManage: () => managed = true)));
      expect(find.text('You'), findsOneWidget);
      expect(find.text(RiderCard.youHint(false)), findsOneWidget);
      expect(find.text('☆ No ratings yet. They show here after customers rate you.'), findsOneWidget);
      expect(find.text('Call Rider'), findsNothing);
      expect(find.text('WhatsApp'), findsNothing);
      expect(find.text('Rate this rider'), findsNothing);
      expect(find.byTooltip('Report rider'), findsNothing);
      await tester.tap(find.text('Manage my profile'));
      expect(managed, isTrue);
    });

    test('own profile is pinned first, others keep their order', () {
      final list = [DeliveryRider(riderId: 'a'), DeliveryRider(riderId: 'b'), DeliveryRider(riderId: 'me')];
      expect(RiderCard.mineFirst(list, 'me').map((r) => r.riderId), ['me', 'a', 'b']);
      expect(RiderCard.mineFirst(list, null).map((r) => r.riderId), ['a', 'b', 'me']);
      expect(RiderCard.mineFirst(list, 'zz').map((r) => r.riderId), ['a', 'b', 'me']);
    });

    testWidgets('offline rider without ratings', (tester) async {
      final r = DeliveryRider(riderId: 'r', riderName: 'Ali Khan', phoneNumber: '03001234567');
      await tester.pumpWidget(app(RiderCard(r, onRate: () {})));
      expect(find.text('Available for deliveries'), findsOneWidget);
      expect(find.text('● Online today'), findsNothing);
      // "New" until 5 ratings (as on Android), whatever the registration date.
      expect(find.text('New'), findsOneWidget);
      expect(find.text(RiderRatings.noRatings), findsOneWidget);
      expect(find.text('✔ Verified by City Food Cart'), findsOneWidget);
    });

    testWidgets('plate, trust line and an established rider', (tester) async {
      final r = DeliveryRider(
        riderId: 'r',
        riderName: 'Ali Khan',
        phoneNumber: '03001234567',
        vehicleType: DeliveryRider.vehicleMotorcycle,
        vehicleNumber: 'LEB-1234',
        verifiedAt: DateTime(2026, 12, 3),
        idChecked: true,
      );
      await tester.pumpWidget(app(RiderCard(r, rating: const RatingSummary(4.8, 5), onRate: () {})));
      expect(find.text('🏍 Motorcycle · LEB-1234'), findsOneWidget);
      expect(find.textContaining('Verified by City Food Cart since'), findsOneWidget);
      expect(find.textContaining('🪪 ID checked'), findsOneWidget);
      expect(find.text('New'), findsNothing);
    });
  });
}
