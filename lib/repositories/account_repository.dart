import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../notifications/owner_push.dart';
import '../utils/account_checks.dart';
import 'app_errors.dart';
import 'backend.dart';
import 'delivery_codes.dart';
import 'login_guard.dart';
import 'order_requests.dart';
import 'promo_codes.dart';
import 'registration_repository.dart';
import 'restaurant_ratings_repository.dart';
import 'reward_cards.dart';
import 'rider_history.dart';

/// Customer accounts: log in / sign up with email or phone number, plus the account's profile
/// (name, phone, delivery address, photo, bio, interests), saved favourites and WhatsApp order
/// history. Same Firestore layout as the Android app (Users/{uid}, its Favorites and Orders).
///
/// Before logging in, the app uses a hidden "guest" (anonymous) login for registrations. Signing
/// up turns that guest into the new account (Firebase linking), so a rider profile or restaurant
/// registered on this phone stays editable. Logging in to an account that already exists switches
/// to it instead.
///
/// Listeners hear when the login changes and when favourites, orders or the profile are saved.
class AccountRepository extends ChangeNotifier {
  AccountRepository._();

  static final instance = AccountRepository._();

  static const users = 'Users';
  static const riderRatings = 'RiderRatings';
  static const minPassword = AccountChecks.minPassword;

  StreamSubscription<User?>? _authSub;

  /// Starts following the login (call once Firebase is ready; repeated calls do nothing).
  void start() {
    if (_authSub != null || !Backend.isConfigured) return;
    _authSub = FirebaseAuth.instance.userChanges().listen((_) => notifyListeners());
  }

  // ---- Who is logged in ----

  /// The logged-in customer account, or null for a guest (anonymous or no login).
  User? get account {
    if (!Backend.isConfigured) return null;
    final u = FirebaseAuth.instance.currentUser;
    return u != null && !u.isAnonymous ? u : null;
  }

  bool get isLoggedIn => account != null;

  /// Email, phone number or name to show for the account ("" when unknown).
  static String label(User u) {
    if (notEmpty(u.email)) return u.email!;
    if (notEmpty(u.phoneNumber)) return u.phoneNumber!;
    for (final info in u.providerData) {
      if (notEmpty(info.email)) return info.email!;
    }
    return u.displayName ?? '';
  }

  static bool notEmpty(String? s) => s != null && s.isNotEmpty;

  static bool hasPasswordLogin(User u) => u.providerData.any((i) => i.providerId == 'password');

  static String? normalizeEmail(String? email) => AccountChecks.normalizeEmail(email);

  static bool isValidEmail(String? email) => AccountChecks.isValidEmail(email);

  static bool isValidPassword(String? p) => AccountChecks.isPossiblePassword(p);

  void _requireFirebase() {
    if (!Backend.isConfigured) throw NotConfiguredException();
  }

  // ---- Log in / sign up ----

  /// Logs in to an existing email account. A restaurant's login is locked after five wrong
  /// passwords here too ([LoginGuard]).
  Future<User?> signInEmail(String email, String password) async {
    _requireFirebase();
    final r = await LoginGuard.signIn(email, password, LoginGuard.formCustomer);
    notifyListeners();
    return r.user;
  }

  /// Creates an email account (keeping this phone's guest registrations), saves the name and phone
  /// in [details] and sends a confirmation email. False when the account was made but the details
  /// couldn't be saved.
  Future<bool> signUpEmail(String email, String password, UserProfile details) async {
    _requireFirebase();
    final e = normalizeEmail(email)!;
    final auth = FirebaseAuth.instance;
    final guest = auth.currentUser;
    final result = guest != null && guest.isAnonymous
        ? await guest.linkWithCredential(EmailAuthProvider.credential(email: e, password: password))
        : await auth.createUserWithEmailAndPassword(email: e, password: password);
    final user = result.user;
    if (user != null) {
      // The account is made even if the email can't be sent now (it can be resent).
      unawaited(user.sendEmailVerification().catchError((Object _) {}));
      // The name also goes on the login itself: the profile page falls back to it.
      unawaited(user.updateDisplayName(details.name).catchError((Object _) {}));
      try {
        // A guest that became an account still has the guest's pass, which can't save a profile.
        await user.getIdToken(true).timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('Sign-up pass: $e');
      }
      try {
        await saveProfile(details).timeout(const Duration(seconds: 10));
      } on TimeoutException {
        // Slow internet: Firestore keeps it on the phone and sends it later.
      } catch (e) {
        debugPrint('Sign-up details: $e');
        notifyListeners();
        return false;
      }
    }
    notifyListeners();
    return true;
  }

  Future<void> sendPasswordReset(String email) async {
    _requireFirebase();
    await FirebaseAuth.instance.sendPasswordResetEmail(email: normalizeEmail(email)!);
  }

  Future<void> resendVerification() async {
    await account?.sendEmailVerification();
  }

  /// Reloads the login (after confirming the email in another app).
  Future<void> reloadAccount() async {
    final u = account;
    if (u == null) return;
    try {
      await u.reload();
    } catch (_) {
      // keep what we know
    }
    notifyListeners();
  }

  /// Sends an SMS code to [e164]. [onAutoVerified] runs when Android reads the SMS by itself
  /// (iPhones always ask for the code). On iPhone this needs push notifications (APNs) or the
  /// reCAPTCHA URL scheme set up for the app in Xcode and Firebase.
  Future<void> sendPhoneCode({
    required String e164,
    int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
    required void Function(FirebaseAuthException error) onFailed,
  }) async {
    _requireFirebase();
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: e164,
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: onAutoVerified,
      verificationFailed: onFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  /// Logs in with the SMS [code].
  Future<User?> signInWithPhoneCode(String verificationId, String code) =>
      signInWithCredential(PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code));

  /// Logs in with a phone credential. A guest becomes the account (keeping registrations); if the
  /// phone number already has an account, logs in to that one instead.
  Future<User?> signInWithCredential(AuthCredential credential) async {
    _requireFirebase();
    final auth = FirebaseAuth.instance;
    final guest = auth.currentUser;
    User? user;
    if (guest == null || !guest.isAnonymous) {
      user = (await auth.signInWithCredential(credential)).user;
    } else {
      try {
        user = (await guest.linkWithCredential(credential)).user;
      } on FirebaseAuthException catch (e) {
        if (e.code != 'credential-already-in-use' &&
            e.code != 'email-already-in-use' &&
            e.code != 'account-exists-with-different-credential') {
          rethrow;
        }
        user = (await auth.signInWithCredential(e.credential ?? credential)).user;
      }
    }
    notifyListeners();
    return user;
  }

  Future<void> signOut() async {
    if (!Backend.isConfigured) return;
    await OwnerPush.unregister();
    await FirebaseAuth.instance.signOut();
    notifyListeners();
  }

  /// Deletes the signed-in account: the profile (with photo, bio and interests), favourites,
  /// WhatsApp order history, the orders restaurants got from it, and the ratings and reviews it
  /// gave, then the login itself. Its rider profile (with ID details and photos) is removed too. Restaurant listings are a business's, not personal data,
  /// so they stay (owners ask City Food Cart to remove a listing).
  /// Nothing is deleted while a restaurant is still busy with an order ([OrderInProgressException]).
  /// If the login was made long ago Firebase refuses to remove it: the data is gone, and
  /// [ReLoginNeededException] asks the user to sign in again and repeat.
  Future<void> deleteAccount(String? riderId) async {
    _requireFirebase();
    final auth = FirebaseAuth.instance;
    final u = auth.currentUser;
    if (u == null) throw StateError('Not signed in');
    final db = Backend.db;
    try {
      final orderIds = await OrderRequests.prepareRemoval(u.uid);
      await OwnerPush.unregister();
      // A rider's profile id is their login id; older profiles have another one, kept on the phone.
      for (final riderId in {?riderId, u.uid}) {
        try {
          try {
            await RegistrationRepository.identityDoc(riderId).delete();
          } catch (_) {
            // no private CNIC record (older profile) or not this login's
          }
          try {
            await RiderHistory.clear(riderId);
          } catch (_) {
            // not this login's profile
          }
          await db.collection(Backend.riders).doc(riderId).delete();
        } catch (_) {
          // made on another login: the rules refuse it; it can be deleted from My Rider Profile
        }
      }
      await RegistrationRepository.deleteRiderPhotos(u.uid, {?riderId, u.uid});
      final deletes = <Future<void>>[for (final id in orderIds) OrderRequests.remove(id)];
      for (final d in (await _favorites(u).get()).docs) {
        deletes.add(d.reference.delete());
      }
      for (final d in (await _orders(u).get()).docs) {
        deletes.add(d.reference.delete());
      }
      for (final ratings in [
        riderRatings,
        RestaurantRatingsRepository.collection,
        PromoCodes.uses,
        RewardCards.collection,
        DeliveryCodes.collection,
        AppErrors.collection,
      ]) {
        for (final d in (await db.collection(ratings).where('uid', isEqualTo: u.uid).get()).docs) {
          deletes.add(d.reference.delete());
        }
      }
      await Future.wait(deletes);
      await _userDoc(u).delete();
      try {
        await u.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          await auth.signOut();
          throw ReLoginNeededException();
        }
        rethrow;
      }
      await auth.signOut();
    } finally {
      notifyListeners();
    }
  }

  // ---- Profile ----

  Future<UserProfile> getProfile() async {
    final u = account;
    if (u == null) return UserProfile();
    final doc = await _userDoc(u).get();
    return UserProfile.fromMap(doc.data());
  }

  Future<void> saveProfile(UserProfile p) async {
    final u = account;
    if (u == null) throw NotLoggedInException();
    final m = p.toMap();
    m['updatedAt'] = FieldValue.serverTimestamp();
    await _userDoc(u).set(m, SetOptions(merge: true));
    notifyListeners();
  }

  // ---- Favourites ----

  Future<bool> isFavorite(String type, String itemId) async {
    final u = account;
    if (u == null) return false;
    return (await _favorites(u).doc(Favorite.docId(type, itemId)).get()).exists;
  }

  /// Saves ([on]) or removes a favourite.
  Future<void> setFavorite(
    String type,
    String itemId,
    String? name,
    String? subtitle,
    bool on, {
    String? restaurantId,
  }) async {
    final u = account;
    if (u == null) throw NotLoggedInException();
    final doc = _favorites(u).doc(Favorite.docId(type, itemId));
    if (on) {
      await doc.set({
        ...Favorite.toMap(type, itemId, name, subtitle, restaurantId: restaurantId),
        'savedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await doc.delete();
    }
    notifyListeners();
  }

  /// Every favourite, by name.
  Future<List<Favorite>> getFavorites() async {
    final u = account;
    if (u == null) return [];
    final snap = await _favorites(u).get();
    final out = [for (final d in snap.docs) ?Favorite.fromMap(d.data())];
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Ids of saved items of one type (for showing hearts in a list).
  Future<Set<String>> getFavoriteIds(String type) async => {
    for (final f in await getFavorites())
      if (f.type == type) f.itemId,
  };

  // ---- Order history ----

  /// Remembers an order the customer just sent on WhatsApp (only when logged in; failures are
  /// ignored). Returns its id at once, or null when nobody is logged in.
  String? addOrder(Map<String, dynamic> order) {
    final u = account;
    if (u == null) return null;
    final doc = _orders(u).doc();
    doc
        .set({...order, 'sentAt': FieldValue.serverTimestamp()})
        .then((_) => notifyListeners(), onError: (Object e) => debugPrint('Order history: $e'));
    return doc.id;
  }

  Future<List<PastOrder>> getOrders() async {
    final u = account;
    if (u == null) return [];
    final snap = await _orders(u).get();
    final out = [for (final d in snap.docs) PastOrder.fromMap(d.id, d.data())];
    PastOrder.sort(out);
    return out;
  }

  Future<void> deleteOrder(String orderId) async {
    final u = account;
    if (u == null) throw NotLoggedInException();
    await _orders(u).doc(orderId).delete();
    notifyListeners();
  }

  // ---- Firestore paths ----

  static DocumentReference<Map<String, dynamic>> _userDoc(User u) => Backend.db.collection(users).doc(u.uid);

  static CollectionReference<Map<String, dynamic>> _favorites(User u) => _userDoc(u).collection('Favorites');

  static CollectionReference<Map<String, dynamic>> _orders(User u) => _userDoc(u).collection('Orders');

  // ---- Friendly errors ----

  /// The message to show for a failed login, sign-up, code or password reset.
  static String loginErrorMessage(Object e) {
    if (e is FirebaseAuthException) {
      final message = e.message ?? '';
      if (message.contains('BILLING_NOT_ENABLED')) return tr(errNotEnabled);
      switch (e.code) {
        case 'weak-password':
          return tr(errPassword);
        case 'email-already-in-use':
        case 'credential-already-in-use':
          return tr(errExists);
        case 'invalid-verification-code':
        case 'invalid-verification-id':
        case 'session-expired':
          return tr(errCode);
        case 'invalid-phone-number':
          return tr(errPhone);
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'invalid-email':
        case 'user-disabled':
        case 'INVALID_LOGIN_CREDENTIALS':
          return tr(errLogin);
        case 'operation-not-allowed':
          return tr(errNotEnabled);
        case 'network-request-failed':
          return tr(errNetwork);
        case 'too-many-requests':
          return tr(errTooMany);
      }
      return trf('Couldn’t save: {error}', {'error': message.isEmpty ? e.code : message});
    }
    if (e is NotConfiguredException) return tr(notConnected);
    if (e is LoginLockedException || e is WrongPasswordException) return e.toString();
    return trf('Couldn’t save: {error}', {'error': e});
  }

  static const errPassword = 'Password must be at least $minPassword characters';
  static const errExists = 'An account with this email already exists. Tap Log in instead.';
  static const errCode = 'That code isn’t right. Please check the SMS and try again.';
  static const errPhone = 'Enter a valid Pakistani number, e.g. 0300‑1234567';
  static const errLogin = 'Wrong email or password.';
  static const errNotEnabled = 'This way of logging in isn’t switched on yet. Please use another one.';
  static const errNetwork = 'No internet connection. Please try again.';
  static const errTooMany = 'Too many tries. Please wait a few minutes and try again.';
  static const notConnected = 'This build of the app isn’t connected to Firebase, so you can’t log in.';
}

/// The login could not be removed because it is too old; the data is already deleted.
class ReLoginNeededException implements Exception {
  @override
  String toString() => tr('Sign in again to finish deleting the account');
}

class NotLoggedInException implements Exception {
  @override
  String toString() => tr('Please log in first');
}
