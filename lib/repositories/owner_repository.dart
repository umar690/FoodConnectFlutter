import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../notifications/owner_push.dart';
import '../utils/account_checks.dart';
import 'backend.dart';
import 'login_guard.dart';
import 'registration_repository.dart' show PhotoUploadException;

/// Restaurant owner logins: email checks and the fields an owner may change on their own
/// restaurant. The same field list is enforced by the Firestore rules (ownerFields()), so an
/// owner can never approve or feature their restaurant or hand it to someone else.
class OwnerAccess {
  OwnerAccess._();

  /// Keep in sync with ownerFields() in firestore.rules.
  static const ownerFields = [
    'restaurantName',
    'ownerName',
    'cityId',
    'cityName',
    'area',
    'address',
    'category',
    'description',
    'phoneNumber',
    'whatsappNumber',
    'openingTime',
    'closingTime',
    'deliveryAvailable',
    'deliveryCharges',
    'minOrderAmount',
    'logoUrl',
    'coverImageUrl',
    'photoUrls',
    'latitude',
    'longitude',
    'menuIsSample',
    'acceptingOrders',
    'rewardOrders',
    'rewardPercent',
    'rewardMax',
    'deliveryTiers',
    'closedFrom',
    'closedUntil',
  ];

  static const minPassword = AccountChecks.minPassword;

  /// Lower-case, trimmed email, or null when blank.
  static String? normalizeEmail(String? email) => AccountChecks.normalizeEmail(email);

  static bool isValidEmail(String? email) => AccountChecks.isValidEmail(email);

  static bool isValidPassword(String? password) => AccountChecks.isPossiblePassword(password);

  /// True if [email] is the owner login of a restaurant whose ownerEmail is [ownerEmail].
  static bool isOwner(String? ownerEmail, String? email) {
    final e = normalizeEmail(email);
    return e != null && e == normalizeEmail(ownerEmail);
  }

  /// The owner-editable fields of [r] that the owner screen edits, for a Firestore update.
  /// Gallery photos (photoUrls) and the menu flag are left as they are.
  /// [clearMinimum]: the owner emptied a minimum order that was saved before.
  /// [clearTiers]: the owner took away the charges by distance that were saved before.
  static Map<String, dynamic> ownerUpdate(Restaurant r, {bool clearMinimum = false, bool clearTiers = false}) => {
    'restaurantName': r.restaurantName,
    'ownerName': r.ownerName,
    'cityId': r.cityId,
    'cityName': r.cityName,
    'area': r.area,
    'address': r.address,
    'category': r.category,
    'description': r.description,
    'phoneNumber': r.phoneNumber,
    'whatsappNumber': r.whatsappNumber,
    'openingTime': r.openingTime,
    'closingTime': r.closingTime,
    'deliveryAvailable': r.deliveryAvailable,
    'deliveryCharges': r.deliveryCharges,
    // Left out when there was none and there is none.
    if (r.minOrderAmount != null || clearMinimum) 'minOrderAmount': r.minOrderAmount,
    if (r.deliveryTiers.isNotEmpty || clearTiers) 'deliveryTiers': [for (final t in r.deliveryTiers) t.toMap()],
    'logoUrl': r.logoUrl,
    'coverImageUrl': r.coverImageUrl,
    'latitude': r.latitude,
    'longitude': r.longitude,
  };
}

/// Restaurant owner logins (Firebase email + password). An owner can edit a restaurant whose
/// ownerEmail is their verified login email; the Firestore rules enforce the same.
class OwnerRepository {
  OwnerRepository._();

  static final instance = OwnerRepository._();

  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// The signed-in email user (owner or admin), or null.
  User? get currentEmailUser {
    if (!Backend.isConfigured) return null;
    final u = _auth.currentUser;
    return u != null && !u.isAnonymous && u.email != null ? u : null;
  }

  /// The signed-in email user once the saved login has loaded at start-up (at most a few seconds).
  Future<User?> restoredEmailUser() async {
    if (!Backend.isConfigured) return null;
    try {
      await _auth.authStateChanges().first.timeout(const Duration(seconds: 4));
    } catch (_) {
      // Slow start: use what's there.
    }
    return currentEmailUser;
  }

  /// Five wrong passwords lock a restaurant's login ([LoginGuard]).
  Future<User> signIn(String email, String password) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final r = await LoginGuard.signIn(email, password, LoginGuard.formOwner);
    return r.user ?? (throw StateError('Sign-in failed'));
  }

  /// Creates the login and sends the "confirm your email" message.
  Future<User> createAccount(String email, String password) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final r = await _auth.createUserWithEmailAndPassword(email: OwnerAccess.normalizeEmail(email)!, password: password);
    final user = r.user ?? (throw StateError('Sign-up failed'));
    try {
      await user.sendEmailVerification();
    } catch (_) {
      // The owner can send it again from the next screen.
    }
    return user;
  }

  Future<void> sendVerification() async {
    final u = currentEmailUser ?? (throw StateError('Not signed in'));
    await u.sendEmailVerification();
  }

  /// Refreshes the user (and its token) so a just-confirmed email counts as verified.
  Future<bool> refresh() async {
    final u = currentEmailUser;
    if (u == null) return false;
    await u.reload();
    final fresh = currentEmailUser;
    if (fresh == null) return false;
    await fresh.getIdToken(true);
    return fresh.emailVerified;
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: OwnerAccess.normalizeEmail(email)!);

  Future<void> signOut() async {
    await OwnerPush.unregister();
    await _auth.signOut();
  }

  /// Restaurants (any status) whose owner login is the signed-in email, by name.
  Future<List<Restaurant>> myRestaurants() async {
    final u = currentEmailUser;
    if (u == null) return [];
    final snap = await Backend.db
        .collection(Backend.restaurants)
        .where('ownerEmail', isEqualTo: OwnerAccess.normalizeEmail(u.email))
        .get();
    final list = <Restaurant>[];
    for (final d in snap.docs) {
      try {
        list.add(Restaurant.fromMap(d.id, d.data()));
      } catch (_) {
        // skip malformed documents
      }
    }
    list.sort((a, b) => (a.restaurantName ?? '').toLowerCase().compareTo((b.restaurantName ?? '').toLowerCase()));
    return list;
  }

  /// One of the owner's restaurants, read fresh.
  Future<Restaurant?> restaurant(String id) async {
    final d = await Backend.db.collection(Backend.restaurants).doc(id).get();
    final data = d.data();
    return data == null ? null : Restaurant.fromMap(d.id, data);
  }

  /// Saves the owner-editable fields only (see [OwnerAccess.ownerFields]).
  Future<void> saveRestaurant(Restaurant r, {bool clearMinimum = false, bool clearTiers = false}) => Backend.db
      .collection(Backend.restaurants)
      .doc(r.restaurantId)
      .update(OwnerAccess.ownerUpdate(r, clearMinimum: clearMinimum, clearTiers: clearTiers));

  /// The "Taking orders" switch: when off, customers see the restaurant isn't taking orders now.
  Future<void> setAcceptingOrders(String restaurantId, bool accepting) =>
      Backend.db.collection(Backend.restaurants).doc(restaurantId).update({'acceptingOrders': accepting});

  /// Holiday closing from [from] until it opens again at [until]; nulls end it.
  Future<void> setClosedDays(String restaurantId, DateTime? from, DateTime? until) =>
      Backend.db.collection(Backend.restaurants).doc(restaurantId).update({
        'closedFrom': from == null ? FieldValue.delete() : Timestamp.fromDate(from),
        'closedUntil': until == null ? FieldValue.delete() : Timestamp.fromDate(until),
      });

  /// Uploads a restaurant photo (logo, cover or dish) into the signed-in user's folder
  /// (restaurants/{uid}/..., allowed by the Storage rules) and returns its download URL.
  Future<String> uploadRestaurantPhoto(XFile file, String restaurantId, String kind) {
    final uid = _auth.currentUser?.uid ?? 'admin';
    return PhotoStorage.upload(
      file,
      'restaurants/$uid/$restaurantId-$kind-${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
  }
}

/// Firebase Storage uploads of already-shrunk photos (the picker resizes them).
class PhotoStorage {
  PhotoStorage._();

  static Future<String> upload(XFile file, String path) async {
    try {
      final bytes = await file.readAsBytes();
      final ref = FirebaseStorage.instance.ref(path);
      // The Storage rules accept only image/* uploads under 5 MB.
      await ref.putData(bytes, SettableMetadata(contentType: contentType(file.mimeType, file.name)));
      return await ref.getDownloadURL();
    } catch (e) {
      throw PhotoUploadException(e);
    }
  }

  static String contentType(String? mime, String name) {
    if (mime != null && mime.startsWith('image/')) return mime;
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.heic') || n.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }
}

/// A Firestore permission error (for friendlier messages).
bool isPermissionDenied(Object e) => e is FirebaseException && e.code == 'permission-denied';
