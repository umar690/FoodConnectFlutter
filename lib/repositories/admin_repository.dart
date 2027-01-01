import 'dart:math' show max;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/map_places_parser.dart';
import '../utils/rider_safety.dart';
import 'app_errors.dart';
import 'backend.dart';
import 'customer_reports.dart';
import 'login_guard.dart';
import 'order_requests.dart';
import 'places_repository.dart';
import 'registration_repository.dart';

/// Raised when the account signs in fine but isn't listed in /Admins.
class NotAdminException implements Exception {
  @override
  String toString() => tr('This account isn’t an administrator.');
}

/// The city still has restaurants registered by their owners, so it isn't deleted.
class CityInUseException implements Exception {
  final int registeredRestaurants;

  CityInUseException(this.registeredRestaurants);

  @override
  String toString() => trf('{n} registered restaurant(s) are in this city', {'n': registeredRestaurants});
}

/// What [AdminRepository.importStarterData] wrote.
class ImportResult {
  final int restaurants, menuItems, cities, categories;

  ImportResult(this.restaurants, this.menuItems, this.cities, this.categories);
}

/// Numbers for the administrator dashboard.
class AdminStats {
  int restaurantsApproved = 0, restaurantsPending = 0, restaurantsRejected = 0, menuItems = 0;
  int ridersVerified = 0, ridersPending = 0, ridersDeactivated = 0;
  int cities = 0, categories = 0;
  bool starterImported = false;

  /// Restaurant logins locked after five wrong passwords.
  int lockedLogins = 0;

  /// Orders with a problem nobody marked as solved.
  int orderProblems = 0;

  /// Customers reported for orders they didn't take, and not blocked.
  int fakeOrderers = 0;

  /// Different errors the app had on people's phones.
  int appErrors = 0;
}

enum RiderTab { pending, verified, deactivated }

/// Splits restaurants and riders into the administrator's tabs.
class AdminFilters {
  AdminFilters._();

  /// A missing or unknown status counts as pending.
  static String normalizedStatus(Restaurant r) =>
      r.approvalStatus == Restaurant.statusApproved || r.approvalStatus == Restaurant.statusRejected
      ? r.approvalStatus
      : Restaurant.statusPending;

  static List<Restaurant> withStatus(List<Restaurant> all, String status) =>
      all.where((r) => normalizedStatus(r) == status).toList();

  static RiderTab tabOf(DeliveryRider r) {
    if (r.deactivatedByAdmin) return RiderTab.deactivated;
    return r.isVerified ? RiderTab.verified : RiderTab.pending;
  }

  static List<DeliveryRider> inTab(List<DeliveryRider> all, RiderTab tab) => all.where((r) => tabOf(r) == tab).toList();

  /// Publicly listed only while verified, available and consenting.
  static bool isPublic(DeliveryRider r) =>
      r.isVerified && !r.deactivatedByAdmin && r.isAvailable && r.publicContactConsent;

  /// "Rahim Yar Khan" → "rahim_yar_khan" (document id for new cities and categories).
  static String slug(String name) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ï': 'i',
      'ó': 'o',
      'ô': 'o',
      'ö': 'o',
      'ú': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    final plain = name.trim().toLowerCase().split('').map((c) => accents[c] ?? c).join();
    return plain.replaceAll(RegExp('[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  }
}

/// Administrator access. An administrator is a Firebase email/password user whose uid has a
/// document in the Firestore "Admins" collection (created by hand in the Firebase console).
/// No admin credentials are stored in the app; the Firestore rules enforce every admin write.
class AdminRepository {
  AdminRepository._();

  static final instance = AdminRepository._();

  /// Firestore allows 500 writes per batch; stay below it.
  static const _batchSize = 400;

  FirebaseFirestore get _db => Backend.db;

  /// The signed-in email user, or null (anonymous users are never administrators).
  User? get currentEmailUser {
    if (!Backend.isConfigured) return null;
    final user = FirebaseAuth.instance.currentUser;
    return user != null && !user.isAnonymous ? user : null;
  }

  /// Wrong passwords for a restaurant's login count towards its lock here too ([LoginGuard]). An
  /// administrator can always log in, or nobody could unlock anything; anyone else gets the same
  /// "locked" answer whether the password was right or not.
  Future<User> signIn(String email, String password) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final auth = FirebaseAuth.instance;
    if (await LoginGuard.isLocked(email)) {
      try {
        final r = await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        final user = r.user;
        if (user != null && await _isAdmin(user)) return user;
        await auth.signOut();
      } on FirebaseAuthException catch (e) {
        if (!LoginGuard.isWrongPassword(e.code)) rethrow;
      }
      throw LoginLockedException();
    }
    final result = await LoginGuard.signIn(email, password, LoginGuard.formAdmin);
    final user = result.user;
    if (user == null) throw StateError('Sign-in failed');
    bool admin;
    try {
      admin = await _isAdmin(user);
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
    if (!admin) {
      await auth.signOut();
      throw NotAdminException();
    }
    return user;
  }

  /// Whether the signed-in email user is an administrator.
  Future<bool> isCurrentAdmin() async {
    final user = currentEmailUser;
    return user != null && await _isAdmin(user);
  }

  Future<bool> _isAdmin(User user) async => (await _db.collection(Backend.admins).doc(user.uid).get()).exists;

  Future<void> signOut() => FirebaseAuth.instance.signOut();

  DocumentReference<Map<String, dynamic>> get _configDoc => _db.collection(Backend.config).doc(Backend.appConfigDoc);

  // ---------------- Starter data ----------------

  /// Copies the bundled cities, categories, Hasilpur restaurants and their sample menus into
  /// Firestore. Fixed document ids, so running it again updates the same documents instead of
  /// creating duplicates.
  Future<ImportResult> importStarterData() async {
    final data = await StarterDataSource.instance.parsed();
    final writes = <(DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)>[];
    final cities = CityRepository.instance.allCitiesIncludingInactive;
    for (final c in cities) {
      writes.add((_db.collection(Backend.cities).doc(c.cityId), c.toMap()));
    }
    final categories = CategoryRepository.instance.allCategoriesIncludingInactive;
    for (final c in categories) {
      writes.add((_db.collection(Backend.categories).doc(c.categoryId), c.toMap()));
    }
    for (final r in data.restaurants) {
      final map = r.toMap()..['ownerUid'] = null;
      writes.add((_db.collection(Backend.restaurants).doc(r.restaurantId), map));
    }
    var itemCount = 0;
    for (final items in data.menus.values) {
      for (final item in items) {
        writes.add((_db.collection(Backend.menuItems).doc(item.itemId), item.toMap()));
        itemCount++;
      }
    }
    // From now on Firestore alone decides which restaurants exist, so deleting or hiding a
    // starter restaurant really hides it.
    writes.add((_configDoc, {Backend.starterImportedField: true, Backend.starterImportedAtField: DateTime.now()}));

    for (var start = 0; start < writes.length; start += _batchSize) {
      final batch = _db.batch();
      for (final (ref, value) in writes.sublist(start, (start + _batchSize).clamp(0, writes.length))) {
        batch.set(ref, value);
      }
      await batch.commit();
    }
    return ImportResult(data.restaurants.length, itemCount, cities.length, categories.length);
  }

  // ---------------- Statistics ----------------

  Future<AdminStats> loadStats() async {
    // Server-side counts: about one read per 1,000 documents, instead of reading every
    // restaurant and rider each time the dashboard opens (as on Android).
    final rest = _db.collection(Backend.restaurants);
    final riders = _db.collection(Backend.riders);
    Future<int> count(Query<Map<String, dynamic>> q) async => (await q.count().get()).count ?? 0;
    final c = await Future.wait([
      count(rest),
      count(rest.where('approvalStatus', isEqualTo: Restaurant.statusApproved)),
      count(rest.where('approvalStatus', isEqualTo: Restaurant.statusRejected)),
      count(riders),
      count(riders.where('isVerified', isEqualTo: true)),
      count(riders.where('deactivatedByAdmin', isEqualTo: true)),
      count(_db.collection(Backend.menuItems)),
      count(_db.collection(Backend.cities)),
      count(_db.collection(Backend.categories)),
    ]);
    // Locked logins are optional too: the rules for them may not be live yet.
    var lockedLogins = 0;
    try {
      lockedLogins = (await LoginGuard.locked()).length;
    } catch (_) {}
    var orderProblems = 0;
    try {
      orderProblems = (await OrderRequests.reported(DateTime.now())).where((o) => o.hasOpenProblem).length;
    } catch (_) {}
    var fakeOrderers = 0;
    try {
      final (reports, blocked) = await (CustomerReports.recent(DateTime.now()), CustomerReports.blockedKeys()).wait;
      fakeOrderers = CustomerReports.byCustomer(reports).where((c) => !c.keys.any(blocked.contains)).length;
    } catch (_) {}
    var appErrors = 0;
    try {
      appErrors = AppErrors.grouped(await AppErrors.recent()).length;
    } catch (_) {}
    // Config is optional: a failure means "not imported".
    DocumentSnapshot<Map<String, dynamic>>? config;
    try {
      config = await _configDoc.get();
    } catch (_) {}

    final s = AdminStats();
    s.restaurantsApproved = c[1];
    s.restaurantsRejected = c[2];
    // Anything else (normally "pending") is waiting, as before.
    s.restaurantsPending = max(0, c[0] - c[1] - c[2]);
    // Deactivating also clears isVerified, so the three groups don't overlap.
    s.ridersVerified = c[4];
    s.ridersDeactivated = c[5];
    s.ridersPending = max(0, c[3] - c[4] - c[5]);
    s.menuItems = c[6];
    s.cities = c[7];
    s.categories = c[8];
    s.lockedLogins = lockedLogins;
    s.orderProblems = orderProblems;
    s.fakeOrderers = fakeOrderers;
    s.appErrors = appErrors;
    s.starterImported = config?.data()?[Backend.starterImportedField] == true;
    // Without the Config flag, restaurants already in Firestore mean an import ran before.
    if (!s.starterImported && config == null) s.starterImported = c[0] > 0;
    return s;
  }

  // ---------------- Restaurants ----------------

  /// Every restaurant in Firestore (any status), newest first.
  Future<List<Restaurant>> allRestaurants() async {
    final snap = await _db.collection(Backend.restaurants).get();
    final list = <Restaurant>[];
    for (final d in snap.docs) {
      try {
        list.add(Restaurant.fromMap(d.id, d.data()));
      } catch (_) {
        // skip malformed documents
      }
    }
    list.sort((a, b) {
      final da = a.createdAt, db = b.createdAt;
      if (da == null || db == null) return da == null ? (db == null ? 0 : 1) : -1;
      return db.compareTo(da);
    });
    return list;
  }

  /// One restaurant straight from Firestore, whatever its status (null if it doesn't exist).
  Future<Restaurant?> restaurant(String id) async {
    final d = await _db.collection(Backend.restaurants).doc(id).get();
    final data = d.data();
    return data == null ? null : Restaurant.fromMap(d.id, data);
  }

  /// Approve or reject a registration (or move an approved restaurant back to pending).
  Future<void> setApprovalStatus(String id, String status) =>
      _db.collection(Backend.restaurants).doc(id).update({'approvalStatus': status});

  Future<void> setFeatured(String id, bool featured) =>
      _db.collection(Backend.restaurants).doc(id).update({'isFeatured': featured});

  Future<void> setMenuIsSample(String id, bool sample) =>
      _db.collection(Backend.restaurants).doc(id).update({'menuIsSample': sample});

  /// Adds (no id yet → approved immediately) or replaces a restaurant. Returns its id.
  Future<String> saveRestaurant(Restaurant r) async {
    final isNew = r.restaurantId.isEmpty;
    final doc = isNew
        ? _db.collection(Backend.restaurants).doc()
        : _db.collection(Backend.restaurants).doc(r.restaurantId);
    if (isNew) {
      r
        ..approvalStatus = Restaurant.statusApproved
        ..createdAt = DateTime.now();
    }
    r.restaurantId = doc.id;
    // Only the fields edited here: the owner login, "Taking orders" and the reward card stay.
    await doc.set(r.toMap(), SetOptions(merge: true));
    return doc.id;
  }

  /// Deletes a restaurant and all of its dishes.
  Future<void> deleteRestaurant(String id) async {
    final items = await _db.collection(Backend.menuItems).where('restaurantId', isEqualTo: id).get();
    final refs = [for (final d in items.docs) d.reference];
    for (var start = 0; start < refs.length; start += _batchSize) {
      final batch = _db.batch();
      for (final ref in refs.sublist(start, (start + _batchSize).clamp(0, refs.length))) {
        batch.delete(ref);
      }
      await batch.commit();
    }
    // The restaurant goes last, so a failure part-way never leaves dishes without it.
    await _db.collection(Backend.restaurants).doc(id).delete();
  }

  // ---------------- Menus ----------------

  /// The restaurant's dishes straight from Firestore.
  Future<List<MenuItem>> menu(String restaurantId) async {
    final snap = await _db.collection(Backend.menuItems).where('restaurantId', isEqualTo: restaurantId).get();
    return [for (final d in snap.docs) MenuItem.fromMap(d.id, d.data())];
  }

  /// Adds (no id yet) or replaces a dish.
  Future<void> saveMenuItem(MenuItem item) async {
    final doc = item.itemId.isEmpty
        ? _db.collection(Backend.menuItems).doc()
        : _db.collection(Backend.menuItems).doc(item.itemId);
    item.itemId = doc.id;
    await doc.set(item.toMap());
  }

  Future<void> deleteMenuItem(String itemId) => _db.collection(Backend.menuItems).doc(itemId).delete();

  // ---------------- Riders ----------------

  /// Every rider profile, by name.
  Future<List<DeliveryRider>> allRiders() async {
    final snap = await _db.collection(Backend.riders).get();
    final list = <DeliveryRider>[];
    for (final d in snap.docs) {
      try {
        list.add(DeliveryRider.fromMap(d.id, d.data()));
      } catch (_) {
        // skip malformed documents
      }
    }
    list.sort((a, b) => (a.riderName ?? '').toLowerCase().compareTo((b.riderName ?? '').toLowerCase()));
    return list;
  }

  Future<DeliveryRider?> rider(String id) async {
    final d = await _db.collection(Backend.riders).doc(id).get();
    final data = d.data();
    return data == null ? null : DeliveryRider.fromMap(d.id, data);
  }

  /// Verify (shown publicly if the rider also consents and is available) or un-verify.
  /// Verifying stamps "Verified since" with the server's time.
  Future<void> setRiderVerified(String id, bool verified) => _db.collection(Backend.riders).doc(id).update({
    'isVerified': verified,
    'deactivatedByAdmin': false,
    if (verified) 'verifiedAt': FieldValue.serverTimestamp(),
  });

  /// "ID checked": the administrator compared the CNIC photos and selfie with the rider.
  Future<void> setRiderIdChecked(String id, bool checked) =>
      _db.collection(Backend.riders).doc(id).update({'idChecked': checked});

  /// Reports about a rider, newest first.
  Future<List<RiderReport>> riderReports(String riderId) async {
    final snap = await _db.collection(RiderSafety.collectionReports).where('riderId', isEqualTo: riderId).get();
    final out = [for (final d in snap.docs) RiderReport.fromMap(d.data())];
    int ms(RiderReport r) => r.createdAt?.millisecondsSinceEpoch ?? 0;
    out.sort((a, b) => ms(b).compareTo(ms(a)));
    return out;
  }

  /// Deletes the rider's reports and resets the count (verification stays as the admin sets it).
  Future<void> clearRiderReports(String riderId) async {
    final snap = await _db.collection(RiderSafety.collectionReports).where('riderId', isEqualTo: riderId).get();
    final batch = _db.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    batch.update(_db.collection(Backend.riders).doc(riderId), {'reportCount': 0});
    await batch.commit();
  }

  /// A download link for one of a rider's private ID photos (admins only, by the Storage rules).
  Future<String> idPhotoUrl(String path) => FirebaseStorage.instance.ref(path).getDownloadURL();

  /// Deactivate: un-verified and flagged, so the rider can't switch the profile back on.
  /// Reactivate restores verification.
  Future<void> setRiderDeactivated(String id, bool deactivated) =>
      _db.collection(Backend.riders).doc(id).update({'deactivatedByAdmin': deactivated, 'isVerified': !deactivated});

  Future<void> saveRider(DeliveryRider rider) => _db.collection(Backend.riders).doc(rider.riderId).set(rider.toMap());

  /// A rider's identity as per CNIC (fatherName, cnic, cnicAddress); null if they registered before it was asked.
  Future<Map<String, dynamic>?> riderIdentity(String id) async =>
      (await RegistrationRepository.identityDoc(id).get()).data();

  /// The private CNIC record first, then the profile.
  Future<void> deleteRider(String id) async {
    await RegistrationRepository.deleteIdPhotos(id);
    try {
      await RegistrationRepository.identityDoc(id).delete();
    } catch (e) {
      debugPrint('CNIC record not deleted: $e');
    }
    await _db.collection(Backend.riders).doc(id).delete();
  }

  // ---------------- Cities and categories ----------------

  Future<void> saveCity(City city) async {
    await _db.collection(Backend.cities).doc(city.cityId).set(city.toMap());
    CityRepository.instance.put(city.copy());
  }

  /// Deletes a city the administrator added, with the places imported into it from the map.
  /// Refuses ([CityInUseException]) while restaurants registered by their owners are in it.
  /// Returns the number of map places removed.
  Future<int> deleteCity(String cityId) async {
    final snap = await _db.collection(Backend.restaurants).where('cityId', isEqualTo: cityId).get();
    final mapPlaces = <DocumentReference>[];
    var registered = 0;
    for (final d in snap.docs) {
      if (d.data()['source'] == MapPlacesParser.sourceOsm) {
        mapPlaces.add(d.reference);
      } else {
        registered++;
      }
    }
    if (registered > 0) throw CityInUseException(registered);
    for (var start = 0; start < mapPlaces.length; start += _batchSize) {
      final batch = _db.batch();
      for (final ref in mapPlaces.sublist(start, (start + _batchSize).clamp(0, mapPlaces.length))) {
        batch.delete(ref);
      }
      await batch.commit();
    }
    // The city goes last, so a failure part-way never leaves restaurants without their city.
    await _db.collection(Backend.cities).doc(cityId).delete();
    CityRepository.instance.remove(cityId);
    return mapPlaces.length;
  }

  Future<void> saveCategory(Category category) async {
    await _db.collection(Backend.categories).doc(category.categoryId).set(category.toMap());
    CategoryRepository.instance.put(category.copy());
  }
}

/// One customer report about a rider.
class RiderReport {
  const RiderReport(this.reason, this.note, this.createdAt);

  factory RiderReport.fromMap(Map<String, dynamic> m) {
    final at = m['createdAt'];
    return RiderReport(
      m['reason'] is String ? m['reason'] as String : null,
      m['note'] is String ? m['note'] as String : null,
      at is Timestamp ? at.toDate() : (at is DateTime ? at : null),
    );
  }

  final String? reason;
  final String? note;
  final DateTime? createdAt;
}
