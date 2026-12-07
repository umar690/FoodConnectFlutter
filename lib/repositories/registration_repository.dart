import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'backend.dart';

/// A photo couldn't be uploaded (for example, Firebase Storage isn't enabled for the project).
/// The forms then offer to submit without photos.
class PhotoUploadException implements Exception {
  PhotoUploadException(this.cause);
  final Object cause;

  @override
  String toString() => 'Photo upload failed: $cause';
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
  Future<String> registerRider(DeliveryRider rider, {XFile? photo}) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    final doc = Backend.db.collection(Backend.riders).doc();
    rider
      ..riderId = doc.id
      ..ownerUid = user.uid
      ..isVerified = false // only an administrator can verify
      ..isAvailable = true
      ..publicContactConsent = true // the form requires the consent box
      ..deactivatedByAdmin = false
      ..createdAt = DateTime.now();
    if (photo != null) rider.profileImage = await _upload(photo, 'riders/${user.uid}/${doc.id}.jpg');
    await doc.set(rider.toMap());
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

  /// Permanently deletes the rider's profile and photo.
  Future<void> deleteRider(DeliveryRider rider) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    await Backend.db.collection(Backend.riders).doc(rider.riderId).delete();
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
