import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/account_checks.dart';
import 'backend.dart';

/// This restaurant login is locked: only an administrator can open it again.
class LoginLockedException implements Exception {
  @override
  String toString() => LoginGuard.lockedMessage();
}

/// A wrong password on a restaurant login, with how many tries are left before it locks.
class WrongPasswordException implements Exception {
  WrongPasswordException(this.triesLeft);

  final int triesLeft;

  @override
  String toString() => LoginGuard.triesLeftMessage(triesLeft);
}

/// One wrong password: when, and from which app and login form. Never the password itself.
class LoginAttempt {
  LoginAttempt(this.at, this.app, this.form);

  final DateTime? at;
  final String app;
  final String form;
}

/// The wrong passwords typed for one restaurant login, as the administrator sees them.
class LoginLock {
  LoginLock({required this.email, required this.count, this.restaurantName, this.lockedAt, this.updatedAt});

  final String email;
  final int count;
  final String? restaurantName;
  final DateTime? lockedAt, updatedAt;
  List<LoginAttempt> attempts = const [];

  bool get locked => count >= LoginGuard.maxTries;

  static LoginLock fromMap(String email, Map<String, dynamic> m) {
    DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
    final n = m['count'], name = m['restaurantName'];
    return LoginLock(
      email: email,
      count: n is num ? n.toInt() : 0,
      restaurantName: name is String ? name : null,
      lockedAt: date(m['lockedAt']),
      updatedAt: date(m['updatedAt']),
    );
  }
}

/// Locks a restaurant owner's login after five wrong passwords, as on Android. The count is kept in
/// Firestore (LoginLocks/{email}), so it is the same on every phone, and the Firestore rules refuse a
/// locked login even if the app is changed. Every email form logs in through here, so the lock can't
/// be got around with the customer or administrator form. Emails that aren't a live restaurant's
/// login are never counted or locked (Firebase itself slows down repeated tries on those).
class LoginGuard {
  LoginGuard._();

  static const collection = 'LoginLocks';
  static const attempts = 'Attempts';

  /// Keep in sync with the rules (isNextTry, loginAllowed).
  static const maxTries = 5;

  static const formOwner = 'owner', formCustomer = 'customer', formAdmin = 'admin';

  static CollectionReference<Map<String, dynamic>> get _locks => Backend.db.collection(collection);

  /// Logs in, unless the login is locked; a wrong password counts towards the lock.
  static Future<UserCredential> signIn(String email, String password, String form) async {
    final e = AccountChecks.normalizeEmail(email)!;
    final before = await _count(e);
    if (before >= maxTries) throw LoginLockedException();
    try {
      final r = await FirebaseAuth.instance.signInWithEmailAndPassword(email: e, password: password);
      if (before > 0) await _clear(e, before);
      return r;
    } on FirebaseAuthException catch (ex) {
      if (!isWrongPassword(ex.code)) rethrow;
      final now = await _record(e, form);
      if (now == null) rethrow;
      if (now >= maxTries) throw LoginLockedException();
      throw WrongPasswordException(maxTries - now);
    }
  }

  static Future<bool> isLocked(String? email) async {
    final e = AccountChecks.normalizeEmail(email);
    return e != null && await _count(e) >= maxTries;
  }

  /// Wrong passwords so far. If it can't be read (offline), 0: the rules still refuse a locked login.
  static Future<int> _count(String email) async {
    if (!AccountChecks.isValidEmail(email)) return 0;
    try {
      final d = await _locks
          .doc(email)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      final n = d.data()?['count'];
      return n is num ? n.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Saves one more wrong password; the new count, or null when this isn't a live restaurant's login
  /// (or it couldn't be saved).
  static Future<int?> _record(String email, String form) async {
    if (!AccountChecks.isValidEmail(email)) return null;
    try {
      final q = await Backend.db
          .collection(Backend.restaurants)
          .where('approvalStatus', isEqualTo: Restaurant.statusApproved)
          .where('ownerEmail', isEqualTo: email)
          .limit(1)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 6));
      if (q.docs.isEmpty) return null;
      final restaurant = q.docs.first;
      final lock = _locks.doc(email);
      return await Backend.db.runTransaction((t) async {
        final n = (await t.get(lock)).data()?['count'];
        final before = n is num ? n.toInt() : 0;
        if (before >= maxTries) return before;
        final now = before + 1;
        t.set(lock, {
          'count': now,
          'updatedAt': FieldValue.serverTimestamp(),
          if (now >= maxTries) 'lockedAt': FieldValue.serverTimestamp(),
          'restaurantId': restaurant.id,
          'restaurantName': restaurant.data()['restaurantName'],
        });
        t.set(lock.collection(attempts).doc('$now'), {
          'at': FieldValue.serverTimestamp(),
          'app': defaultTargetPlatform == TargetPlatform.iOS ? 'iphone' : 'android',
          'form': form,
        });
        return now;
      }, timeout: const Duration(seconds: 8));
    } catch (e) {
      debugPrint('Login guard: $e');
      return null;
    }
  }

  /// The right password was typed: forget the wrong ones. Not worth failing the login over.
  static Future<void> _clear(String email, int count) async {
    try {
      await _delete(email, count).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Login guard: $e');
    }
  }

  static Future<void> _delete(String email, int count) {
    final lock = _locks.doc(email);
    final b = Backend.db.batch();
    for (var i = 1; i <= count && i <= maxTries; i++) {
      b.delete(lock.collection(attempts).doc('$i'));
    }
    b.delete(lock);
    return b.commit();
  }

  // ---- Administrator ----

  /// Restaurant logins with wrong passwords, each with its attempts: locked ones first, then newest.
  static Future<List<LoginLock>> all() async {
    final q = await _locks.orderBy('updatedAt', descending: true).limit(50).get();
    final list = [for (final d in q.docs) LoginLock.fromMap(d.id, d.data())];
    await Future.wait([
      for (final l in list)
        _locks.doc(l.email).collection(attempts).get().then((a) {
          final byNumber = a.docs.toList()..sort((x, y) => x.id.compareTo(y.id));
          l.attempts = [
            for (final d in byNumber)
              LoginAttempt(
                (d.data()['at'] as Timestamp?)?.toDate(),
                '${d.data()['app'] ?? ''}',
                '${d.data()['form'] ?? ''}',
              ),
          ];
        }),
    ]);
    return sorted(list);
  }

  static List<LoginLock> sorted(List<LoginLock> list) => [
    ...list.where((l) => l.locked),
    ...list.where((l) => !l.locked),
  ];

  /// The locked ones only (for the administrator's alert and the dashboard).
  static Future<List<LoginLock>> locked() async {
    final q = await _locks.where('count', isGreaterThanOrEqualTo: maxTries).get();
    return [for (final d in q.docs) LoginLock.fromMap(d.id, d.data())];
  }

  /// Unlocks the login and removes its list of attempts.
  static Future<void> unlock(LoginLock l) => _delete(l.email, maxTries);

  // ---- Texts and checks (unit tested) ----

  static bool isWrongPassword(String code) =>
      code == 'wrong-password' || code == 'invalid-credential' || code == 'INVALID_LOGIN_CREDENTIALS';

  static String lockedMessage() => tr(
    'This restaurant login is locked after 5 wrong passwords. City Food Cart’s team can unlock it: '
    'write to cityfoodcart@gmail.com.',
  );

  static String triesLeftMessage(int n) => trn(
    n,
    'Wrong email or password. 1 try left, then this login is locked.',
    'Wrong email or password. {n} tries left, then this login is locked.',
  );
}
