import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/models/user_profile.dart';
import 'package:foodconnect_pakistan/repositories/account_repository.dart';
import 'package:foodconnect_pakistan/ui/account_screen.dart';
import 'package:foodconnect_pakistan/ui/favorite_button.dart';
import 'package:foodconnect_pakistan/ui/orders_screen.dart';
import 'package:foodconnect_pakistan/ui/profile_tab.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

void main() {
  group('UserProfile', () {
    test('reads and writes the Users document fields', () {
      final p = UserProfile.fromMap({
        'name': '  Ali Raza ',
        'phone': '03001234567',
        'cityId': 'lahore',
        'cityName': 'Lahore',
        'area': 'Model Town',
        'address': 'House 12, Street 4',
        'bio': 'Biryani lover',
        'interests': ['BBQ', 'BBQ', 'Pizza', 5],
        'photo': 'abc',
      });
      expect(p.name, 'Ali Raza');
      expect(p.interests, ['BBQ', 'Pizza']);
      final m = p.toMap();
      expect(m.keys.toSet(),
          {'name', 'phone', 'cityId', 'cityName', 'area', 'address', 'bio', 'interests', 'photo'});
      expect(m['interests'], ['BBQ', 'Pizza']);
    });

    test('a profile that never read its look does not wipe bio, interests or photo', () {
      final p = UserProfile()..name = 'Sara';
      expect(p.toMap().containsKey('bio'), isFalse);
      expect(p.toMap().containsKey('photo'), isFalse);
      expect(p.toMap()['address'], ''); // always a string, as the rules require
    });

    test('limits match firestore.rules', () {
      final p = UserProfile()
        ..name = 'x' * 200
        ..bio = 'y' * 400
        ..interests = [for (var i = 0; i < 12; i++) 'Food $i']
        ..photo = 'z' * (UserProfile.maxPhoto + 1);
      expect(p.name.length, 80);
      expect(p.bio.length, 150);
      expect(p.interests.length, 8);
      expect(p.photo, '');
      p.photo = 'z' * UserProfile.maxPhoto;
      expect(p.photo.length, UserProfile.maxPhoto);
    });

    test('delivery line joins address, area and city without repeats', () {
      final p = UserProfile()
        ..address = 'House 12, Street 4'
        ..area = 'Model Town'
        ..cityName = 'Lahore';
      expect(p.deliveryLine(), 'House 12, Street 4, Model Town, Lahore');
      p.address = 'House 12, Model Town, Lahore';
      expect(p.deliveryLine(), 'House 12, Model Town, Lahore');
      expect((UserProfile()..cityName = 'Lahore').deliveryLine(), '');
    });

    test('initials', () {
      expect(UserProfile.initials('ali raza khan'), 'AR');
      expect(UserProfile.initials('  '), '');
      expect(UserProfile.initials('123 Sara'), 'S');
      expect(UserProfile.initials(null), '');
    });
  });

  group('Favourites and orders', () {
    test('favourite id and fields follow the rules', () {
      expect(Favorite.docId('restaurant', 'r1'), 'restaurant_r1');
      final m = Favorite.toMap('rider', 'x9', 'N' * 300, null);
      expect(m.keys.toSet(), {'type', 'itemId', 'name', 'subtitle'});
      expect((m['name'] as String).length, 200);
      expect(m['subtitle'], '');
      expect(Favorite.fromMap({'type': 'rider'}), isNull);
      expect(Favorite.fromMap({'type': 'rider', 'itemId': 'x9', 'name': 'Asif'})!.isRider, isTrue);
    });

    test('order document and reading it back', () {
      final m = PastOrder.toMap(
        restaurantId: 'r1',
        restaurantName: 'Savour',
        cartLines: [for (var i = 0; i < 70; i++) (name: 'Dish $i', quantity: 2)],
        total: 1500,
      );
      expect(m.keys.toSet(), {'restaurantId', 'restaurantName', 'lines', 'total'});
      expect((m['lines'] as List).length, PastOrder.maxLines);
      expect((m['lines'] as List).first, 'Dish 0 x 2');
      final o = PastOrder.fromMap('o1', {...m, 'sentAt': Timestamp.fromDate(DateTime(2026, 1, 2))});
      expect(o.sentAt, DateTime(2026, 1, 2));
      expect(o.total, 1500.0);
      expect(o.summary, startsWith('Dish 0 x 2, Dish 1 x 2'));
    });

    test('orders sort newest first, unsaved on top', () {
      final list = [
        PastOrder(orderId: 'old', sentAt: DateTime(2025)),
        PastOrder(orderId: 'pending'),
        PastOrder(orderId: 'new', sentAt: DateTime(2026)),
      ];
      PastOrder.sort(list);
      expect([for (final o in list) o.orderId], ['pending', 'new', 'old']);
    });

    test('order times', () {
      final now = DateTime(2026, 5, 10, 12);
      expect(OrdersScreen.when(null, now), 'Just now');
      expect(OrdersScreen.when(now.subtract(const Duration(minutes: 5)), now), '5 min ago');
      expect(OrdersScreen.when(now.subtract(const Duration(hours: 1)), now), '1 hour ago');
      expect(OrdersScreen.when(now.subtract(const Duration(days: 3)), now), '3 days ago');
      expect(OrdersScreen.when(DateTime(2026, 1, 2), now), '2/1/2026');
    });

    test('profile grid splits restaurants, bakeries and riders', () {
      const favs = [
        Favorite(type: 'restaurant', itemId: 'a', name: 'Karahi House'),
        Favorite(type: 'restaurant', itemId: 'b', name: 'Sweet Bakers'),
        Favorite(type: 'rider', itemId: 'c', name: 'Asif'),
        Favorite(type: 'restaurant', itemId: 'gone', name: 'Closed place'),
      ];
      final byId = {
        'a': Restaurant(restaurantId: 'a', restaurantName: 'Karahi House', category: 'Desi'),
        'b': Restaurant(restaurantId: 'b', restaurantName: 'Sweet Bakers', category: 'Bakery'),
      };
      String names(int tab) => ProfileGrid.tiles(favs, byId, tab).map((t) => t.name).join(',');
      expect(names(ProfileGrid.tabRestaurants), 'Karahi House,Closed place');
      expect(names(ProfileGrid.tabBakeries), 'Sweet Bakers');
      expect(names(ProfileGrid.tabRiders), 'Asif');
      expect(ProfileGrid.isBakery('Cafés & Coffee'), isTrue);
    });
  });

  group('Login', () {
    test('email and password checks', () {
      expect(AccountRepository.isValidEmail(' Ali@Example.com '), isTrue);
      expect(AccountRepository.normalizeEmail(' Ali@Example.com '), 'ali@example.com');
      expect(AccountRepository.isValidEmail('ali@'), isFalse);
      expect(AccountRepository.isValidPassword('12345'), isFalse);
      expect(AccountRepository.isValidPassword('123456'), isTrue);
    });

    test('friendly login errors', () {
      String msg(String code, [String? message]) =>
          AccountRepository.loginErrorMessage(FirebaseAuthException(code: code, message: message));
      expect(msg('wrong-password'), 'Wrong email or password.');
      expect(msg('invalid-credential'), 'Wrong email or password.');
      expect(msg('email-already-in-use'), AccountRepository.errExists);
      expect(msg('weak-password'), 'Password must be at least 6 characters');
      expect(msg('invalid-verification-code'), AccountRepository.errCode);
      expect(msg('operation-not-allowed'), startsWith('This way of logging in isn’t switched on yet'));
      expect(msg('internal-error', 'An internal error: BILLING_NOT_ENABLED'), AccountRepository.errNotEnabled);
      expect(msg('network-request-failed'), AccountRepository.errNetwork);
      expect(msg('too-many-requests'), AccountRepository.errTooMany);
      expect(msg('unknown', 'Something odd'), 'Couldn’t save: Something odd');
    });
  });

  group('Screens (signed out, no Firebase)', () {
    testWidgets('Profile tab invites the guest to log in', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: ProfileTab())));
      await tester.pump();
      expect(find.text('Welcome'), findsOneWidget);
      expect(find.text('Log in or create an account'), findsOneWidget);
      expect(find.text('Log out'), findsNothing);
      expect(find.text('Delete my account'), findsNothing);
      await tester.tap(find.text('Log in / Sign up'));
      await tester.pumpAndSettle();
      expect(find.text('Sign up or log in'), findsOneWidget);
    });

    testWidgets('account screen checks the email form', (tester) async {
      await tester.pumpWidget(app(const AccountScreen()));
      expect(find.text('Continue with phone'), findsOneWidget);
      await tester.ensureVisible(find.text('Log in'));
      await tester.pump();
      await tester.tap(find.text('Log in'));
      await tester.pump();
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(find.text('Password must be at least 6 characters'), findsOneWidget);
      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.pump();
      await tester.tap(find.text('Forgot password?'));
      await tester.pump();
      expect(find.text('Type your email above first'), findsOneWidget);
    });

    testWidgets('favourite heart asks a guest to log in', (tester) async {
      await tester.pumpWidget(app(Scaffold(
        appBar: AppBar(actions: const [
          FavoriteButton(type: Favorite.typeRestaurant, itemId: 'r1', name: 'Savour', subtitle: 'Hasilpur'),
        ]),
      )));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      await tester.tap(find.byType(FavoriteButton));
      await tester.pumpAndSettle();
      expect(find.text('Log in first'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsNothing);
    });
  });
}
