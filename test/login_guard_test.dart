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

    test('new passwords', () {
      String? e(String p) => AccountChecks.newPasswordError(p, 'bilal@example.com');
      expect(e('ab12'), 'Password must be at least 8 characters');
      expect(e('abcdefgh'), 'Use both letters and numbers in the password');
      expect(e('83920174'), 'Use both letters and numbers in the password');
      expect(e(' green42tree'), 'The password can’t start or end with a space');
      for (final easy in ['Password123', 'aaaaaaa1', 'Bilal2026']) {
        expect(e(easy), startsWith('This password is too easy'), reason: easy);
      }
      expect(e('green42tree'), isNull);
      expect(e('سبزدرخت42'), isNull);
      expect(AccountChecks.repeatError('a', 'b'), 'The two passwords aren’t the same');
      expect(AccountChecks.repeatError('a', 'a'), isNull);
    });

    test('names and addresses may be empty, but not nonsense', () {
      expect(AccountChecks.nameError(''), isNull);
      expect(AccountChecks.nameError('', required: true), isNotNull);
      expect(AccountChecks.nameError('123'), isNotNull);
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

  testWidgets('signing up asks for the password twice', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const AccountScreen()));
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pump();
      await tester.tap(find.text(text));
      await tester.pump();
    }

    expect(find.text('Type the password again'), findsNothing);
    await tap('Sign up');
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), 'ali@gmial.com');
    await tester.enterText(fields.at(1), 'green42tree');
    await tester.enterText(fields.at(2), 'green42');
    await tap('Sign up');
    expect(find.text('Did you mean ali@gmail.com?'), findsOneWidget);
    expect(find.text('The two passwords aren’t the same'), findsOneWidget);
    await tap('Log in');
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Did you mean ali@gmail.com?'), findsNothing);
  });
}
