import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/models/user_profile.dart';
import 'package:foodconnect_pakistan/repositories/app_errors.dart';
import 'package:foodconnect_pakistan/repositories/app_update.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/repositories/owner_repository.dart';
import 'package:foodconnect_pakistan/repositories/rider_history.dart';
import 'package:foodconnect_pakistan/ui/admin_errors_screen.dart';
import 'package:foodconnect_pakistan/ui/admin_version_screen.dart';
import 'package:foodconnect_pakistan/ui/dish_sheet.dart';
import 'package:foodconnect_pakistan/ui/favorite_button.dart';
import 'package:foodconnect_pakistan/ui/holiday_card.dart';
import 'package:foodconnect_pakistan/ui/menu_screen.dart';
import 'package:foodconnect_pakistan/ui/rider_history_screen.dart';
import 'package:foodconnect_pakistan/ui/update_message.dart';
import 'package:foodconnect_pakistan/utils/holiday.dart';
import 'package:foodconnect_pakistan/utils/opening_hours.dart';
import 'package:foodconnect_pakistan/utils/order_time.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Restaurant place({DateTime? from, DateTime? until}) => Restaurant(
  restaurantId: 'k',
  restaurantName: 'Karahi House',
  openingTime: '00:00',
  closingTime: '00:00',
  whatsappNumber: '03001234567',
  approvalStatus: Restaurant.statusApproved,
  closedFrom: from,
  closedUntil: until,
);

OrderRequest order({String? accepted = 'r1', double? fee = 80}) => OrderRequest(
  id: 'o1',
  restaurantId: 'k',
  restaurantName: 'Karahi House',
  pickupCode: '4821',
  riderId: 'r1',
  riderName: 'Ali',
  riderAcceptedId: accepted,
  customerName: 'Sana',
  customerPhone: '+923001234567',
  deliveryAddress: 'House 12',
  deliveryFee: fee,
);

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => AppLanguage.instance.setForTest('en'));

  group('Holiday closing', () {
    // Wednesday 6 January 2027.
    final now = DateTime(2027, 1, 6, 14);

    test('the saved days include the first and the last one', () {
      final (from, until) = Holiday.span(DateTime(2027, 1, 6), DateTime(2027, 1, 7));
      final r = place(from: from, until: until);
      expect(r.closedAt(DateTime(2027, 1, 5, 23, 59)), isFalse);
      expect(r.closedAt(DateTime(2027, 1, 6)), isTrue);
      expect(r.closedAt(DateTime(2027, 1, 7, 23, 59)), isTrue);
      expect(r.closedAt(DateTime(2027, 1, 8)), isFalse);
      expect(Holiday.days(from, until), '6 January – 7 January');
      expect(Holiday.days(from, DateTime(2027, 1, 7)), '6 January');
    });

    test('says when it opens again', () {
      expect(Holiday.closedText(DateTime(2027, 1, 7), now), 'Closed until tomorrow');
      expect(Holiday.closedText(DateTime(2027, 1, 11), now), 'Closed until Monday');
      expect(Holiday.closedText(DateTime(2027, 1, 20), now), 'Closed until 20 January');
      final r = place(from: DateTime(2027, 1, 6), until: DateTime(2027, 1, 11));
      expect(OpeningHours.statusOf(r, now), (text: 'Closed until Monday', open: false, soon: false));
      expect(OpeningHours.isOpen(r, now), isFalse);
      expect(r.takesOrdersAt(now), isFalse);
      expect(OpeningHours.statusOf(place(), now)!.open, isTrue);
    });

    test('tells customers a week before, and not after', () {
      final r = place(from: DateTime(2027, 1, 13), until: DateTime(2027, 1, 15));
      expect(Holiday.notice(r, now), contains('13 January – 14 January'));
      expect(Holiday.notice(r, DateTime(2027, 1, 5)), isNull);
      expect(Holiday.notice(r, DateTime(2027, 1, 15, 1)), isNull);
    });

    test('no time for later falls on a closed day', () {
      final r = place(from: DateTime(2027, 1, 7), until: DateTime(2027, 1, 8));
      final slots = OrderTime.slots(now, '00:00', '00:00', closed: r.closedAt);
      expect(slots, isNotEmpty);
      expect(slots.every((t) => t.day == 6), isTrue);
    });

    test('an owner may save it, and reads it back', () {
      expect(OwnerAccess.ownerFields, containsAll(['closedFrom', 'closedUntil']));
      final r = Restaurant.fromMap('k', {
        'closedFrom': Timestamp.fromDate(DateTime(2027, 1, 6)),
        'closedUntil': Timestamp.fromDate(DateTime(2027, 1, 8)),
      });
      expect(r.closedAt(now), isTrue);
      // The other screens never write it back.
      expect(r.toMap().keys, isNot(contains('closedFrom')));
      expect(OwnerAccess.ownerUpdate(r).keys, isNot(contains('closedFrom')));
    });

    testWidgets('the owner chooses the days and opens again', (t) async {
      final saved = <(DateTime?, DateTime?)>[];
      final r = place();
      final today = Holiday.dayOf(DateTime.now());
      await t.pumpWidget(
        app(
          HolidayCard(
            restaurant: r,
            save: (f, u) async => saved.add((f, u)),
            pick: () async => (today, today),
          ),
        ),
      );
      await t.tap(find.text('Choose days'));
      await t.pumpAndSettle();
      expect(saved.single, Holiday.span(today, today));
      expect(r.closedAt(DateTime.now()), isTrue);
      await t.tap(find.text('Open again now'));
      await t.pumpAndSettle();
      expect(saved.last, (null, null));
      expect(r.takesOrdersAt(DateTime.now()), isTrue);
      expect(find.text('Choose days'), findsOneWidget);
    });

    testWidgets('customers see it and can’t order', (t) async {
      final today = Holiday.dayOf(DateTime.now());
      final (from, until) = Holiday.span(today, today);
      await t.pumpWidget(
        MaterialApp(
          home: RestaurantMenuView(
            restaurant: place(from: from, until: until),
            items: [MenuItem(itemId: 'z', itemName: 'Zinger', price: 450, category: 'Burgers')],
          ),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(find.textContaining('🌙 Closed until tomorrow'), findsOneWidget);
      expect(find.byTooltip('Add to cart'), findsNothing);
    });
  });

  group('Delivery history', () {
    test('keeps nothing about the customer', () {
      expect(RiderHistory.entry(order()), {'restaurantName': 'Karahi House', 'pickupCode': '4821', 'fee': 80.0});
      expect(RiderHistory.entry(order(fee: null))!.containsKey('fee'), isFalse);
      expect(RiderHistory.entry(order(accepted: null)), isNull);
    });

    test('counts by Pakistan’s days', () {
      // 2 January 2027, 01:00 in Pakistan.
      final now = DateTime.utc(2027, 1, 1, 20);
      final all = [
        RiderDelivery(id: 'a', fee: 80, at: DateTime.utc(2027, 1, 1, 19, 30)), // 2 January
        RiderDelivery(id: 'b', fee: 50, at: DateTime.utc(2027, 1, 1, 10)), // 1 January
        RiderDelivery(id: 'c', at: DateTime.utc(2026, 12, 30, 10)),
      ];
      final today = RiderHistory.today(all, now);
      expect((today.count, today.fees), (1, 80));
      final month = RiderHistory.month(all, now);
      expect((month.count, month.fees), (2, 130));
      expect(RiderHistory.week(all, now).count, 3);
      expect(RiderHistory.since(now), DateTime.utc(2026, 12, 27));
      expect(RiderHistory.since(DateTime.utc(2027, 1, 20)), DateTime.utc(2027, 1));
    });

    testWidgets('the rider sees totals and the list', (t) async {
      final now = DateTime.utc(2027, 1, 6, 9);
      await t.pumpWidget(
        MaterialApp(
          home: RiderHistoryScreen(
            riderId: 'r1',
            now: now,
            load: (id, _) async => [
              RiderDelivery(id: 'a', restaurantName: 'Karahi House', code: '4821', fee: 80, at: now),
              RiderDelivery(id: 'b', restaurantName: 'Pizza Corner', at: now),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('2'), findsNWidgets(3));
      expect(find.text('Karahi House'), findsOneWidget);
      expect(find.text('–'), findsOneWidget);
    });
  });

  group('Favourite dishes', () {
    test('remember their restaurant', () {
      final m = Favorite.toMap(Favorite.typeDish, 'z', 'Zinger', 'Karahi House', restaurantId: 'k');
      expect(m['restaurantId'], 'k');
      final f = Favorite.fromMap(m)!;
      expect((f.isDish, f.restaurantId, Favorite.docId(f.type, f.itemId)), (true, 'k', 'dish_z'));
      expect(Favorite.toMap(Favorite.typeRestaurant, 'k', 'K', '', restaurantId: 'k').containsKey('restaurantId'), isFalse);
      // Not among the restaurants on the profile.
      expect([for (var i = 0; i < 3; i++) ...ProfileGrid.tiles([f], const {}, i)], isEmpty);
    });

    testWidgets('a dish has a heart, and a favourite opens it', (t) async {
      final dish = MenuItem(itemId: 'z', itemName: 'Zinger', price: 450, category: 'Burgers');
      await t.pumpWidget(
        MaterialApp(
          home: RestaurantMenuView(restaurant: place(), items: [dish], highlightItemId: 'z', openHighlighted: true),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(
        find.byWidgetPredicate((w) => w is FavoriteButton && w.type == Favorite.typeDish && w.restaurantId == 'k'),
        findsOneWidget,
      );
      expect(otherDishes(dish, [dish], place()), isEmpty);
    });
  });

  group('New version', () {
    test('the app knows its own version', () {
      final spec = File('pubspec.yaml').readAsStringSync();
      expect(spec, contains('version: ${AppUpdate.current}+'));
    });

    test('compares versions as numbers', () {
      expect(AppUpdate.isNewer('1.1.10', '1.1.9'), isTrue);
      expect(AppUpdate.isNewer('1.2', '1.1.9'), isTrue);
      expect(AppUpdate.isNewer('1.1.7', '1.1.7'), isFalse);
      expect(AppUpdate.isNewer('1.1', '1.1.0'), isFalse);
      expect(AppUpdate.isNewer('', '1.1.7'), isFalse);
      expect(AppUpdate.isNewer('new', '1.1.7'), isFalse);
      expect(AppUpdate.isLink('https://example.com/app.apk'), isTrue);
      expect(AppUpdate.isLink('http://example.com'), isFalse);
      expect(AppUpdate.isLink('example.com'), isFalse);
    });

    test('is shown once a day for each version', () async {
      const r = AppRelease('1.1.8', 'https://example.com');
      expect(await AppUpdate.shouldShow(r, DateTime(2027, 1, 6, 9)), isTrue);
      expect(await AppUpdate.shouldShow(r, DateTime(2027, 1, 6, 20)), isFalse);
      expect(await AppUpdate.shouldShow(r, DateTime(2027, 1, 7, 9)), isTrue);
    });

    testWidgets('the message can wait', (t) async {
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () => UpdateMessage.show(c, const AppRelease('9.9.9', 'https://example.com')),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.textContaining('9.9.9'), findsOneWidget);
      await t.tap(find.text('Later'));
      await t.pumpAndSettle();
      expect(find.textContaining('9.9.9'), findsNothing);
    });

    testWidgets('the administrator writes it; a wrong version or link isn’t saved', (t) async {
      t.view.physicalSize = const Size(1200, 3600);
      addTearDown(t.view.reset);
      final saved = <(AppRelease, AppRelease)>[];
      await t.pumpWidget(
        MaterialApp(
          home: AdminVersionScreen(
            load: () async => (const AppRelease('', ''), const AppRelease('', '')),
            save: (a, i) async => saved.add((a, i)),
          ),
        ),
      );
      await t.pumpAndSettle();
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'v2');
      await t.enterText(fields.at(1), 'example');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(saved, isEmpty);
      await t.enterText(fields.at(0), '1.1.8');
      await t.enterText(fields.at(1), 'https://example.com/a.apk');
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect((saved.single.$1.version, saved.single.$2.version), ('1.1.8', ''));
    });
  });

  group('App errors', () {
    test('leave out what belongs to a person', () {
      const text = 'Bad state: sana@example.com called +92 300 1234567 from https://x.pk/a?b=1 at line 42';
      expect(AppErrors.clean(text, 500), 'Bad state: [email] called [number] from [link] at line 42');
      expect(AppErrors.messageOf(const FormatException('Wrong number', 'House 12, Model Town')),
          'FormatException: Wrong number');
      expect(AppErrors.clean('x' * 600, 500).length, 500);
    });

    test('a lost connection isn’t an error of the app', () {
      expect(AppErrors.isOrdinary(const SocketException('no internet')), isTrue);
      expect(AppErrors.isOrdinary(FirebaseException(plugin: 'f', code: 'unavailable')), isTrue);
      expect(AppErrors.isOrdinary(StateError('no element')), isFalse);
    });

    test('the same error waits once a day, five at most', () async {
      final day = DateTime(2027, 1, 6);
      for (var i = 0; i < 3; i++) {
        await AppErrors.report(StateError('same'), StackTrace.current, now: day);
      }
      final p = await SharedPreferences.getInstance();
      expect(p.getStringList('app_errors.waiting'), hasLength(1));
      for (var i = 0; i < 9; i++) {
        await AppErrors.report(StateError('other ${'abcdefghi'[i]}'), null, now: day);
      }
      expect(p.getStringList('app_errors.waiting'), hasLength(AppErrors.slots));
    });

    testWidgets('the administrator sees the same ones together', (t) async {
      var left = [
        for (var i = 0; i < 2; i++)
          AppError(id: 'u${i}_0', message: 'StateError: no element', app: 'iphone', version: '1.1.7', details: 'line'),
        const AppError(id: 'u9_0', message: 'RangeError: 5', app: 'android', version: '1.1.7'),
      ];
      await t.pumpWidget(
        MaterialApp(
          home: AdminErrorsScreen(
            load: () async => left,
            remove: (g) async => left = [for (final e in left) if (!g.errors.contains(e)) e],
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('2 times'), findsOneWidget);
      await t.tap(find.text('StateError: no element'));
      await t.pumpAndSettle();
      await t.tap(find.text('Solved, remove it').first);
      await t.pumpAndSettle();
      expect(find.text('StateError: no element'), findsNothing);
      expect(find.text('RangeError: 5'), findsOneWidget);
    });
  });
}
