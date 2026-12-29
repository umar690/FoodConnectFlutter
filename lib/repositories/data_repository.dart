import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' hide Category;

import '../models/models.dart';
import '../utils/rider_safety.dart';
import 'backend.dart';
import 'google_places.dart';
import 'map_places.dart';
import 'places_repository.dart';

int _byName(String? a, String? b) => (a ?? '').toLowerCase().compareTo((b ?? '').toLowerCase());

/// Approved restaurants: Firestore, plus the bundled starter restaurants Firestore doesn't
/// have yet (until the administrator imports them), plus every city's map places.
/// Filtering happens on the device, so filters are instant and need no indexes.
class RestaurantRepository {
  RestaurantRepository._();

  static final instance = RestaurantRepository._();

  Future<List<Restaurant>> approvedRestaurants() async {
    final listed = await _listedRestaurants();
    // Every served city, built-in or added by the administrator.
    final active = {for (final c in CityRepository.instance.supportedCities) c.cityId};
    var merged = MapPlacesCache.merge(listed, MapPlacesCache.instance.snapshot, active);
    merged = MapPlacesCache.addGooglePlaces(merged, GooglePlacesCache.snapshot, active);
    merged.sort((a, b) => _byName(a.restaurantName, b.restaurantName));
    return merged;
  }

  Future<List<Restaurant>> _listedRestaurants() async {
    final starter = StarterDataSource.instance;
    if (!Backend.isConfigured) return starter.restaurants();
    try {
      final snap = await Backend.db
          .collection(Backend.restaurants)
          .where('approvalStatus', isEqualTo: Restaurant.statusApproved)
          .get();
      final fromFirestore = _toRestaurants(snap.docs);
      final imported = await StarterGate.imported();
      try {
        var bundled = await starter.restaurants();
        // After the import, Firestore is complete: deleted/rejected restaurants must stay
        // hidden. Only places bundled after the import fill gaps.
        if (imported) bundled = bundled.where(StarterGate.addedAfterImport).toList();
        return mergeById(fromFirestore, bundled);
      } catch (_) {
        return fromFirestore;
      }
    } catch (e) {
      // Offline or Firestore unavailable: still show the bundled restaurants.
      debugPrint('Restaurants from bundled data: $e');
      return starter.restaurants();
    }
  }

  /// Firestore restaurants plus bundled ones whose id Firestore doesn't have.
  static List<Restaurant> mergeById(List<Restaurant> primary, List<Restaurant> fallback) {
    final ids = {for (final r in primary) r.restaurantId};
    return [...primary, ...fallback.where((r) => !ids.contains(r.restaurantId))];
  }

  /// One approved restaurant, or null if it doesn't exist or isn't approved.
  Future<Restaurant?> restaurant(String id) async {
    final fromMap = MapPlacesCache.instance.find(id);
    try {
      return await _restaurantInner(id) ?? fromMap;
    } catch (_) {
      if (fromMap != null) return fromMap;
      rethrow;
    }
  }

  Future<Restaurant?> _restaurantInner(String id) async {
    final starter = StarterDataSource.instance;
    if (!Backend.isConfigured) return starter.restaurant(id);
    try {
      final doc = await Backend.db.collection(Backend.restaurants).doc(id).get();
      if (!doc.exists) {
        // Not in Firestore: the bundled copy, unless the starter data was imported (then a
        // missing restaurant was deleted by an administrator) before it was bundled.
        final bundled = await starter.restaurant(id);
        if (!await StarterGate.imported()) return bundled;
        return StarterGate.addedAfterImport(bundled) ? bundled : null;
      }
      final r = Restaurant.fromMap(doc.id, doc.data()!);
      return r.approvalStatus == Restaurant.statusApproved ? r : null;
    } on FirebaseException catch (e) {
      // The rules hide restaurants that aren't approved: "not available".
      if (e.code == 'permission-denied') return null;
      return starter.restaurant(id); // offline
    }
  }

  static List<Restaurant> _toRestaurants(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final out = <Restaurant>[];
    for (final d in docs) {
      try {
        out.add(Restaurant.fromMap(d.id, d.data()));
      } catch (e) {
        // One badly formatted document must not break the whole list.
        debugPrint('Skipping restaurant ${d.id}: $e');
      }
    }
    return out;
  }

  // ---- Helpers on an already-loaded list ----

  static Map<String, int> countByCity(List<Restaurant> restaurants) {
    final counts = <String, int>{};
    for (final r in restaurants) {
      if (r.cityId != null) counts[r.cityId!] = (counts[r.cityId!] ?? 0) + 1;
    }
    return counts;
  }

  static List<Restaurant> featured(List<Restaurant> restaurants, String? cityId) =>
      restaurants.where((r) => r.isFeatured && (cityId == null || r.cityId == cityId)).toList();

  /// Most recently registered first.
  static List<Restaurant> newest(List<Restaurant> restaurants, String? cityId, int limit) {
    final out = restaurants.where((r) => cityId == null || r.cityId == cityId).toList()
      ..sort((a, b) {
        if (a.createdAt == null && b.createdAt == null) return 0;
        if (a.createdAt == null) return 1;
        if (b.createdAt == null) return -1;
        return b.createdAt!.compareTo(a.createdAt!);
      });
    return out.length > limit ? out.sublist(0, limit) : out;
  }
}

/// Menus: Firestore, falling back to the bundled sample menu per restaurant.
class MenuRepository {
  MenuRepository._();

  static final instance = MenuRepository._();

  Future<List<MenuItem>> menu(String restaurantId) async {
    final starter = StarterDataSource.instance;
    if (!Backend.isConfigured) return starter.menu(restaurantId);
    try {
      final snap = await Backend.db.collection(Backend.menuItems).where('restaurantId', isEqualTo: restaurantId).get();
      final items = _toItems(snap.docs);
      if (items.isEmpty) {
        if (!await StarterGate.imported()) return await starter.menu(restaurantId);
        // Admin removed every dish, unless the restaurant was bundled after the import.
        final bundledLater = StarterGate.addedAfterImport(await starter.restaurant(restaurantId));
        return bundledLater ? await starter.menu(restaurantId) : items;
      }
      return items..sort(compareItems);
    } catch (_) {
      return starter.menu(restaurantId);
    }
  }

  Future<List<MenuItem>> allMenuItems() async {
    final starter = StarterDataSource.instance;
    if (!Backend.isConfigured) return starter.allMenuItems();
    try {
      final snap = await Backend.db.collection(Backend.menuItems).get();
      final fromFirestore = _toItems(snap.docs);
      final imported = await StarterGate.imported();
      try {
        var bundled = await starter.allMenuItems();
        if (imported) {
          // Only dishes of restaurants bundled after the import fill gaps.
          final newer = {
            for (final r in await starter.restaurants())
              if (StarterGate.addedAfterImport(r)) r.restaurantId,
          };
          bundled = bundled.where((i) => newer.contains(i.restaurantId)).toList();
        }
        return mergeByRestaurant(fromFirestore, bundled);
      } catch (_) {
        return fromFirestore;
      }
    } catch (_) {
      return starter.allMenuItems();
    }
  }

  /// Bundled items only for restaurants that have no Firestore menu.
  static List<MenuItem> mergeByRestaurant(List<MenuItem> primary, List<MenuItem> fallback) {
    final withMenu = {for (final i in primary) i.restaurantId};
    return [...primary, ...fallback.where((i) => !withMenu.contains(i.restaurantId))];
  }

  /// Menu sections in first-seen order; items without a section go under "Menu".
  static Map<String, List<MenuItem>> groupByCategory(List<MenuItem> items) {
    final groups = <String, List<MenuItem>>{};
    // Deals first: they are what a customer should see before anything else.
    for (final item in [...items.where((i) => i.isDeal), ...items.where((i) => !i.isDeal)]) {
      final section = (item.category ?? '').trim();
      groups.putIfAbsent(section.isEmpty ? 'Menu' : section, () => []).add(item);
    }
    return groups;
  }

  /// Starter items keep file order (`<id>-<n>`); others by section then name.
  static int compareItems(MenuItem a, MenuItem b) {
    final na = _trailingNumber(a.itemId), nb = _trailingNumber(b.itemId);
    if (na >= 0 && nb >= 0) return na.compareTo(nb);
    final c = _byName(a.category, b.category);
    return c != 0 ? c : _byName(a.itemName, b.itemName);
  }

  static int _trailingNumber(String id) {
    final dash = id.lastIndexOf('-');
    if (dash < 0 || dash == id.length - 1) return -1;
    return int.tryParse(id.substring(dash + 1)) ?? -1;
  }

  static List<MenuItem> _toItems(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final out = <MenuItem>[];
    for (final d in docs) {
      try {
        out.add(MenuItem.fromMap(d.id, d.data()));
      } catch (e) {
        debugPrint('Skipping menu item ${d.id}: $e');
      }
    }
    return out;
  }
}

/// Delivery riders who are verified, available and agreed to show their contact details.
class RiderRepository {
  RiderRepository._();

  static final instance = RiderRepository._();

  Future<List<DeliveryRider>> publicRiders(String? cityId) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    final snap = await Backend.db
        .collection(Backend.riders)
        .where('isVerified', isEqualTo: true)
        .where('isAvailable', isEqualTo: true)
        .where('publicContactConsent', isEqualTo: true)
        .get();
    final riders = <DeliveryRider>[];
    for (final d in snap.docs) {
      try {
        final r = DeliveryRider.fromMap(d.id, d.data());
        if (r.deactivatedByAdmin) continue;
        if (cityId != null && r.cityId != cityId) continue;
        riders.add(r);
      } catch (_) {
        // skip malformed documents
      }
    }
    return riders..sort((a, b) => _byName(a.riderName, b.riderName));
  }

  /// The number a rider uses on WhatsApp: their WhatsApp number, or else their phone number.
  static String? whatsAppOf(DeliveryRider r) =>
      (r.whatsappNumber ?? '').trim().isNotEmpty ? r.whatsappNumber : r.phoneNumber;

  /// The WhatsApp number of an order's rider. The order only keeps their phone number ([fallback]),
  /// which is used when the profile can't be read quickly.
  Future<String?> whatsAppNumber(String? riderId, {String? fallback}) async {
    if (riderId == null || !Backend.isConfigured) return fallback;
    try {
      final doc = await Backend.db.collection(Backend.riders).doc(riderId).get().timeout(const Duration(seconds: 3));
      final data = doc.data();
      return data == null ? fallback : whatsAppOf(DeliveryRider.fromMap(doc.id, data)) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  /// A customer reports a rider (once per customer). In the same transaction the rider's report
  /// count goes up by one; the third different customer's report also takes the verification away,
  /// which hides the rider until an administrator checks (see firestore.rules).
  /// Throws [AlreadyReportedException] or [OwnProfileException].
  Future<void> report(String riderId, String reason, String? note) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    if (!RiderSafety.isValidReason(reason)) throw ArgumentError('Unknown reason');
    var cleanNote = (note ?? '').trim();
    if (cleanNote.length > RiderSafety.maxNote) cleanNote = cleanNote.substring(0, RiderSafety.maxNote);
    final user = await Backend.withUser();
    final db = Backend.db;
    final riderDoc = db.collection(Backend.riders).doc(riderId);
    final reportDoc = db.collection(RiderSafety.collectionReports).doc(RiderSafety.reportId(riderId, user.uid));
    // The plugin may wrap errors thrown in the handler, so remember why it was refused.
    final uid = user.uid;
    Exception? refused;
    Never refuse(Exception e) => throw refused = e;
    try {
      await db.runTransaction<void>((tx) async {
        final existing = await tx.get(reportDoc);
        if (existing.exists) refuse(AlreadyReportedException());
        final r = await tx.get(riderDoc);
        final data = r.data() ?? const <String, dynamic>{};
        if (data['ownerUid'] == uid) refuse(OwnProfileException());
        final before = data['reportCount'];
        final after = (before is num ? before.toInt() : 0) + 1;
        tx.set(reportDoc, {
          'riderId': riderId,
          'uid': uid,
          'reason': reason,
          'note': cleanNote,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(riderDoc, {'reportCount': after, if (RiderSafety.hidesRider(after)) 'isVerified': false});
      });
    } catch (_) {
      final why = refused;
      if (why != null) throw why;
      rethrow;
    }
  }
}

/// From [RiderRepository.report]: this customer already reported the rider.
class AlreadyReportedException implements Exception {
  @override
  String toString() => 'Already reported';
}

/// From [RiderRepository.report]: riders can't report their own profile.
class OwnProfileException implements Exception {
  @override
  String toString() => 'Own profile';
}
