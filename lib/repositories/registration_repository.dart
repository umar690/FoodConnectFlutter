import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/rider_ratings.dart';
import 'backend.dart';
import 'rider_history.dart';

/// A photo couldn't be uploaded (for example, Firebase Storage isn't enabled for the project).
/// The forms then offer to submit without photos.
class PhotoUploadException implements Exception {
  PhotoUploadException(this.cause);
  final Object cause;

  @override
  String toString() => trf('Photo upload failed: {error}', {'error': cause});
}

/// From [RegistrationRepository.registerRider] when this login already has a rider profile.
class AlreadyRegisteredException implements Exception {
  AlreadyRegisteredException(this.riderId);
  final String riderId;

  @override
  String toString() => tr('Already registered as a rider');
}

/// The restaurant and rider registrations submitted from this device, so their owners can
/// check the status, or hide, pause or delete a rider profile later.
class MyRegistrations extends ChangeNotifier {
  MyRegistrations._();

  static final instance = MyRegistrations._();

  // Same keys as the Android Java app.
  static const _restaurantKey = 'my_restaurant_id';
  static const _riderKey = 'my_rider_id';

  String? _restaurantId;
  String? _riderId;

  String? get restaurantId => _restaurantId;
  String? get riderId => _riderId;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _restaurantId = prefs.getString(_restaurantKey);
    _riderId = prefs.getString(_riderKey);
    notifyListeners();
  }

  Future<void> setRestaurantId(String? id) => _set(_restaurantKey, id, () => _restaurantId = id);

  Future<void> setRiderId(String? id) => _set(_riderKey, id, () => _riderId = id);

  Future<void> _set(String key, String? id, VoidCallback apply) async {
    apply();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, id);
    }
  }
}

/// Restaurant and rider registrations. The device signs in anonymously, so the security rules
/// let only it read or manage what it submitted. Everything starts pending or unverified; only an
/// administrator can approve a restaurant or verify a rider.
class RegistrationRepository {
  RegistrationRepository._();

  static final instance = RegistrationRepository._();

  /// Submits a restaurant as "pending" with its optional starting menu, then delivers its id.
  /// Photos are uploaded first; a failure there is a [PhotoUploadException].
  Future<String> registerRestaurant(Restaurant r, List<MenuItem> menu, {XFile? logo, XFile? cover}) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    final db = Backend.db;
    final doc = db.collection(Backend.restaurants).doc();
    r
      ..restaurantId = doc.id
      ..ownerUid = user.uid
      ..approvalStatus = Restaurant.statusPending // only an administrator can approve
      ..isFeatured = false
      ..menuIsSample = false // the owner's own menu
      ..createdAt = DateTime.now();

    final folder = 'restaurants/${user.uid}/${doc.id}';
    if (logo != null) r.logoUrl = await _upload(logo, '$folder-logo.jpg');
    if (cover != null) r.coverImageUrl = await _upload(cover, '$folder-cover.jpg');
    await doc.set(r.toMap());

    if (menu.isNotEmpty) {
      // The restaurant exists now, so the rules let its owner add menu items.
      final batch = db.batch();
      for (final item in menu) {
        final itemDoc = db.collection(Backend.menuItems).doc();
        item
          ..itemId = itemDoc.id
          ..restaurantId = doc.id;
        batch.set(itemDoc, item.toMap());
      }
      await batch.commit();
    }
    await MyRegistrations.instance.setRestaurantId(doc.id);
    return doc.id;
  }

  /// The restaurant registered on this device (any status), or null if it no longer exists.
  Future<Restaurant?> myRestaurant(String id) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    await Backend.withUser();
    try {
      final doc = await Backend.db.collection(Backend.restaurants).doc(id).get();
      final data = doc.data();
      return data == null ? null : Restaurant.fromMap(doc.id, data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  /// Submits a new rider (unverified) and delivers the riderId. The optional photo is uploaded
  /// first; a failure there is a [PhotoUploadException].
  ///
  /// One rider profile per person: the profile's id is the login's id (the rules refuse any
  /// other), and a login that already has a profile gets an [AlreadyRegisteredException].
  /// Private record of a rider: identity as per CNIC. Only the rider and administrators can read it.
  static DocumentReference<Map<String, dynamic>> identityDoc(String riderId) =>
      Backend.db.collection(Backend.riders).doc(riderId).collection('Private').doc('identity');

  /// Optional ID photos: file names in Storage and their keys in the private identity record.
  static const idPhotoNames = ['cnic_front', 'cnic_back', 'selfie'];
  static const idPhotoKeys = ['cnicFrontPath', 'cnicBackPath', 'selfiePath'];

  static String idPhotoPath(String uid, String name) => 'rider_ids/$uid/$name.jpg';

  /// Removes a login's rider photos, public and private (best effort: missing files are fine).
  static Future<void> deleteRiderPhotos(String uid, Set<String> riderIds) async {
    try {
      await Future.wait([
        deleteIdPhotos(uid),
        for (final id in riderIds)
          FirebaseStorage.instance.ref('riders/$uid/$id.jpg').delete().catchError((Object _) {}),
      ]).timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Rider photos not deleted: $e');
    }
  }

  /// Removes the rider's private ID photos (best effort: missing files are fine).
  static Future<void> deleteIdPhotos(String uid) async {
    for (final name in idPhotoNames) {
      try {
        await FirebaseStorage.instance.ref(idPhotoPath(uid, name)).delete();
      } catch (_) {
        // not uploaded
      }
    }
  }

  /// [identity]: fatherName, cnic and cnicAddress, saved privately together with the profile.
  /// [idPhotos]: optional CNIC front, CNIC back and selfie (null = not added), uploaded to a private
  /// folder; if they can't be uploaded the registration goes ahead without them and
  /// [onIdPhotosFailed] is called.
  Future<String> registerRider(DeliveryRider rider, Map<String, String> identity,
      {XFile? photo, List<XFile?> idPhotos = const [], VoidCallback? onIdPhotosFailed}) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    final existing =
        await Backend.db.collection(Backend.riders).where('ownerUid', isEqualTo: user.uid).limit(1).get();
    if (existing.docs.isNotEmpty) throw AlreadyRegisteredException(existing.docs.first.id);
    final doc = Backend.db.collection(Backend.riders).doc(user.uid);
    rider
      ..riderId = doc.id
      ..ownerUid = user.uid
      ..isVerified = false // only an administrator can verify
      ..isAvailable = true
      ..publicContactConsent = true // the form requires the consent box
      ..deactivatedByAdmin = false
      ..createdAt = DateTime.now()
      ..reportCount = 0
      ..verifiedAt = null
      ..idChecked = false;
    if (photo != null) rider.profileImage = await _upload(photo, 'riders/${user.uid}/${doc.id}.jpg');
    // Optional CNIC photos and selfie: private folder, only the rider and admins can open them.
    // If they can't be uploaded the registration still goes ahead without them.
    final private = <String, Object>{...identity};
    var idFailed = false;
    for (var i = 0; i < idPhotos.length && i < idPhotoNames.length; i++) {
      final file = idPhotos[i];
      if (file == null) continue;
      final path = idPhotoPath(user.uid, idPhotoNames[i]);
      try {
        final bytes = await file.readAsBytes();
        await FirebaseStorage.instance.ref(path).putData(bytes, SettableMetadata(contentType: _contentType(file)));
        private[idPhotoKeys[i]] = path;
      } catch (e) {
        debugPrint('ID photo not uploaded: $e');
        idFailed = true;
      }
    }
    if (idFailed) onIdPhotosFailed?.call();
    // The public profile and the private CNIC record are saved together: both or neither.
    await (Backend.db.batch()
          ..set(doc, rider.toMap())
          ..set(identityDoc(doc.id), {...private, 'updatedAt': FieldValue.serverTimestamp()}))
        .commit();
    await MyRegistrations.instance.setRiderId(doc.id);
    return doc.id;
  }

  /// The rider profile registered on this device, or null if it no longer exists.
  Future<DeliveryRider?> myRider(String id) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    await Backend.withUser();
    try {
      final doc = await Backend.db.collection(Backend.riders).doc(id).get();
      final data = doc.data();
      return data == null ? null : DeliveryRider.fromMap(doc.id, data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  /// A rider profile's id is the login id that made it.
  bool isLoginId(String id) => FirebaseAuth.instance.currentUser?.uid == id;

  /// False when the server says this phone's login isn't the one that made the profile: then it
  /// refuses everything the rider does. True when that can't be checked now (offline).
  Future<bool> isMyRider(String id) async {
    final user = await Backend.withUser();
    try {
      final doc = await Backend.db
          .collection(Backend.riders)
          .doc(id)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 10));
      final data = doc.data();
      return data == null || data['ownerUid'] == user.uid;
    } on FirebaseException catch (e) {
      return e.code != 'permission-denied';
    } on TimeoutException {
      return true;
    }
  }

  /// Lets the rider hide or show their contact details and pause or resume availability.
  /// (The rules allow the owner to change only these two fields.)
  Future<void> updateRiderVisibility(String id, {required bool available, required bool showPublicly}) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    await Backend.withUser();
    await Backend.db
        .collection(Backend.riders)
        .doc(id)
        .update({'isAvailable': available, 'publicContactConsent': showPublicly});
  }

  /// The rider goes online for today (also showing their profile again) or goes offline. The
  /// rules require the server's time for onlineSince, and only these fields may change.
  Future<void> setRiderOnline(String id, bool online) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    await Backend.withUser();
    final doc = Backend.db.collection(Backend.riders).doc(id);
    await (online
        ? doc.update({'onlineSince': FieldValue.serverTimestamp(), 'isAvailable': true})
        : doc.update({'onlineSince': FieldValue.delete()}));
  }

  /// The rider changes their own details (see [RiderEdits]). Changing the name or numbers sends
  /// a verified profile back for verification.
  Future<void> updateMyRiderDetails(DeliveryRider before, DeliveryRider after) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    await Backend.withUser();
    await Backend.db.collection(Backend.riders).doc(before.riderId).update(RiderEdits.selfUpdate(before, after));
  }

  /// Permanently deletes the rider's profile and photo.
  Future<void> deleteRider(DeliveryRider rider) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    // The private CNIC record first (older profiles have none).
    try {
      await identityDoc(rider.riderId).delete();
    } catch (e) {
      debugPrint('CNIC record not deleted: $e');
    }
    try {
      await RiderHistory.clear(rider.riderId);
    } catch (e) {
      debugPrint('Delivery history not deleted: $e');
    }
    await Backend.db.collection(Backend.riders).doc(rider.riderId).delete();
    await deleteIdPhotos(user.uid);
    await MyRegistrations.instance.setRiderId(null);
    if ((rider.profileImage ?? '').isNotEmpty) {
      try {
        await FirebaseStorage.instance.ref('riders/${user.uid}/${rider.riderId}.jpg').delete();
      } catch (e) {
        debugPrint('Rider photo not deleted: $e');
      }
    }
  }

  /// Uploads an already-shrunk JPEG (the picker resizes it) and returns its download URL.
  static Future<String> _upload(XFile file, String path) async {
    try {
      final bytes = await file.readAsBytes();
      final ref = FirebaseStorage.instance.ref(path);
      // The Storage rules accept only image/* uploads under 5 MB.
      await ref.putData(bytes, SettableMetadata(contentType: _contentType(file)));
      return await ref.getDownloadURL();
    } catch (e) {
      throw PhotoUploadException(e);
    }
  }

  static String _contentType(XFile file) {
    final type = file.mimeType;
    if (type != null && type.startsWith('image/')) return type;
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.gif')) return 'image/gif';
    if (name.endsWith('.heic') || name.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }
}
