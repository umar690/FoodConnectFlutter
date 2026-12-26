import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/notifications/admin_alerts.dart';
import 'package:foodconnect_pakistan/repositories/account_repository.dart';
import 'package:foodconnect_pakistan/repositories/login_guard.dart';
import 'package:foodconnect_pakistan/ui/account_screen.dart';
import 'package:foodconnect_pakistan/ui/admin_logins_screen.dart';
import 'package:foodconnect_pakistan/ui/owner_screen.dart' show ownerAuthError;
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/account_checks.dart';
import 'package:foodconnect_pakistan/utils/phone_utils.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => AppLanguage.instance.setForTest('en'));

  group('AccountChecks', () {
    test('emails', () {
      for (final good in ['ali@example.com', ' A.b+c@mail.example.pk ', 'o_1-x@a-b.co']) {
        expect(AccountChecks.isValidEmail(good), isTrue, reason: good);
      }
      final long = '${'a' * 65}@example.com';
      for (final bad in [
        null, '', 'ali', 'ali@', '@example.com', 'ali@example', 'a b@example.com', 'ali..b@example.com',
        '.ali@example.com', 'ali.@example.com', 'ali@-example.com', 'ali@example..com', 'a@b@example.com',
        'a/b@example.com', 'a,b@example.com', 'ali@example.c1', long, //
      ]) {
        expect(AccountChecks.isValidEmail(bad), isFalse, reason: '$bad');
      }
    });

    test('a misspelled ending is only a problem when the email is saved', () {
      expect(AccountChecks.emailTypo(' Ali@Gmial.com'), 'ali@gmail.com');
      expect(AccountChecks.emailTypo('ali@gmail.com'), isNull);
      expect(AccountChecks.emailTypo('ali'), isNull);
      expect(AccountChecks.emailError('ali@gmail.con', isNew: true), 'Did you mean ali@gmail.com?');
      expect(AccountChecks.emailError('ali@gmail.con'), isNull);
      expect(AccountChecks.emailError('ali@'), 'Enter a valid email address');
    });

    test('mobile numbers: 11 digits starting with 03', () {
      for (final good in ['03001234567', '0300-1234567', ' 0300 1234567 ', '+92 300 1234567', '00923001234567', '923001234567']) {
        expect(AccountChecks.phoneError(good, required: true), isNull, reason: good);
        expect(PhoneUtils.toMobile(good), '03001234567', reason: good);
      }
      for (final bad in ['0300123456', '030012345678', '3001234567', '+92300123456', 'abc']) {
        expect(AccountChecks.phoneError(bad), 'The phone number must be 11 digits, like 03001234567', reason: bad);
      }
      expect(AccountChecks.phoneError('04235712345'), 'The mobile number must start with 03');
      expect(AccountChecks.phoneError(''), isNull);
      expect(AccountChecks.phoneError('', required: true), 'Type your phone number');
    });

    test('the phone box keeps 11 digits', () {
      String typed(String text) => const MobileNumberFormatter()
          .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)))
          .text;
      expect(typed('0300-1234567'), '03001234567');
      expect(typed('030012345678999'), '03001234567');
      expect(typed('+92 300 1234567'), '03001234567');
      expect(typed('+92'), '0');
      expect(typed('+9'), '+9');
      expect(typed('0300abc'), '0300');
      // Typing in the middle keeps the cursor there.
      final v = const MobileNumberFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '03-00123', selection: TextSelection.collapsed(offset: 3)),
      );
      expect((v.text, v.selection.end), ('0300123', 2));
    });

    test('new passwords', () {
      String? e(String p) => AccountChecks.newPasswordError(p, 'bilal@example.com');
      expect(e('ab12'), 'Password must be at least 8 characters');
      for (final weak in ['abcdefgh', '83920174', 'green42tree', 'Green42tree', 'green42tree!', 'GREEN42TREE!', 'Greentree!!']) {
        expect(e(weak), startsWith('Use a capital letter'), reason: weak);
      }
      expect(e(' Green42tree!'), 'The password can’t start or end with a space');
      for (final easy in ['Password@123', 'Aaaaaaa1!', 'Bilal#2026', 'Pakistan@786']) {
        expect(e(easy), startsWith('This password is too easy'), reason: easy);
      }
      for (final good in ['Green42tree!', 'My dog 7 Barks?', 'Lahore_Fort9']) {
        expect(e(good), isNull, reason: good);
      }
      expect([for (final (_, ok) in AccountChecks.passwordRules('Green42')) ok], [false, true, true, false]);
      // Logins made before this rule still work.
      expect(AccountChecks.isPossiblePassword('123456'), isTrue);
      expect(AccountChecks.repeatError('a', 'b'), 'The two passwords aren’t the same');
      expect(AccountChecks.repeatError('a', 'a'), isNull);
    });

    test('names and addresses may be empty, but not nonsense', () {
      expect(AccountChecks.nameError(''), isNull);
      expect(AccountChecks.nameError('', required: true), isNotNull);
      expect(AccountChecks.nameError('123'), isNotNull);
      expect(AccountChecks.nameError('Ali 123', required: true), 'Use letters only in your name');
      expect(AccountChecks.nameError('Ali Khan', required: true), isNull);
      expect(AccountChecks.nameError('علی'), isNull);
      expect(AccountChecks.addressError(' '), isNull);
      expect(AccountChecks.addressError('H 1'), isNotNull);
      expect(AccountChecks.addressError('House 1, Street 2'), isNull);
    });
  });

  group('LoginGuard', () {
    test('only a wrong password counts, not a missing connection', () {
      expect(LoginGuard.isWrongPassword('invalid-credential'), isTrue);
      expect(LoginGuard.isWrongPassword('wrong-password'), isTrue);
      expect(LoginGuard.isWrongPassword('network-request-failed'), isFalse);
      expect(LoginGuard.isWrongPassword('too-many-requests'), isFalse);
    });

    test('locks at five and lists locked logins first', () {
      final open = LoginLock.fromMap('a@x.com', {'count': 4});
      final locked = LoginLock.fromMap('b@x.com', {'count': 5, 'restaurantName': 'Al Madina'});
      expect(open.locked, isFalse);
      expect(locked.locked, isTrue);
      expect(LoginGuard.sorted([open, locked]), [locked, open]);
      expect(LoginLock.fromMap('c@x.com', {}).locked, isFalse);
    });

    test('every login form explains it', () {
      expect(ownerAuthError(WrongPasswordException(1)), contains('1 try left'));
      expect(ownerAuthError(WrongPasswordException(3)), contains('3 tries left'));
      expect(ownerAuthError(LoginLockedException()), contains('locked after 5 wrong passwords'));
      expect(AccountRepository.loginErrorMessage(LoginLockedException()), contains('cityfoodcart@gmail.com'));
      AppLanguage.instance.setForTest('ur');
      expect(ownerAuthError(LoginLockedException()), contains('لاک'));
    });

    test('each lock is announced once, and again if it happens again', () {
      LoginLock at(int s) => LoginLock(email: 'a@x.com', count: 5, lockedAt: DateTime.fromMillisecondsSinceEpoch(s));
      expect(AdminAlerts.lockId(at(1)), AdminAlerts.lockId(at(1)));
      expect(AdminAlerts.lockId(at(1)), isNot(AdminAlerts.lockId(at(2))));
      expect(AdminAlerts.title(AdminAlerts.kindLogins, 1), '🔒 Restaurant login locked: 5 wrong passwords');
    });
  });

  testWidgets('the administrator sees the attempts and can unlock', (tester) async {
    var unlocked = 0;
    final lock = LoginLock(email: 'owner@example.com', count: 5, restaurantName: 'Al Madina')
      ..attempts = [
        LoginAttempt(DateTime(2026, 12, 25, 17, 12), 'iphone', 'owner'),
        LoginAttempt(DateTime(2026, 12, 25, 17, 13), 'android', 'customer'),
      ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: LoginLockCard(lock: lock, onUnlock: () => unlocked++),
        ),
      ),
    );
    expect(find.text('Al Madina'), findsOneWidget);
    expect(find.text('Locked after 5 wrong passwords'), findsOneWidget);
    expect(find.text('1. Dec 25, 5:12 PM · iPhone app · restaurant login page'), findsOneWidget);
    expect(find.text('2. Dec 25, 5:13 PM · Android app · customer login page'), findsOneWidget);
    await tester.tap(find.text('Unlock'));
    expect(unlocked, 1);
  });

  testWidgets('signing up asks for name, phone, email and the password twice', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 1100)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const AccountScreen()));
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pump();
      await tester.tap(find.text(text));
      await tester.pump();
    }

    expect(find.text('Confirm password'), findsNothing);
    await tap('Sign up');
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(5));
    // Nothing typed: every box says what is missing.
    await tap('Sign up');
    expect(find.text('Type your name'), findsOneWidget);
    expect(find.text('Type your phone number'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    await tester.enterText(fields.at(0), 'Ali Khan');
    await tester.enterText(fields.at(1), '0300-12345');
    await tester.enterText(fields.at(2), 'ali@gmial.com');
    await tester.enterText(fields.at(3), 'green42tree');
    await tester.pump(const Duration(milliseconds: 300));
    // Two of the four are ticked: the length and the number.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
    await tester.enterText(fields.at(3), 'Green42tree!');
    await tester.enterText(fields.at(4), 'Green42');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
    await tap('Sign up');
    expect(find.text('Type your name'), findsNothing);
    expect(find.text('The phone number must be 11 digits, like 03001234567'), findsOneWidget);
    expect(find.text('Did you mean ali@gmail.com?'), findsOneWidget);
    expect(find.text('The two passwords aren’t the same'), findsOneWidget);
    await tap('Log in');
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Did you mean ali@gmail.com?'), findsNothing);
  });
}
