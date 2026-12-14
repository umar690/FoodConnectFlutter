import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/services.dart' show rootBundle;

import '../firebase_options.dart';
import '../l10n/app_language.dart';
import '../models/models.dart';
import 'starter_data_parser.dart';

/// Firestore collection names (shared with the Android Java app) and Firebase start-up.
class Backend {
  Backend._();

  static const cities = 'Cities';
  static const restaurants = 'Restaurants';
  static const menuItems = 'MenuItems';
  static const riders = 'DeliveryRiders';
  static const categories = 'Categories';
  static const admins = 'Admins';

  /// App-wide settings written by administrators (Config/app.starterDataImported).
  static const config = 'Config';
  static const appConfigDoc = 'app';
  static const starterImportedField = 'starterDataImported';
  static const starterImportedAtField = 'starterDataImportedAt';

  static bool _ready = false;

  /// True once Firebase started; otherwise the app runs on the bundled starter data.
  static bool get isConfigured => _ready;

  static FirebaseFirestore get db => FirebaseFirestore.instance;

  static Future<void> init() async {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      _ready = true;
    } catch (e) {
      debugPrint('Firebase not available: $e');
    }
  }

  /// The current user, signing in anonymously first if needed (customers, owners and riders
  /// have no password; administrators sign in with email/password).
  static Future<User> withUser() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user != null) return user;
    final result = await auth.signInAnonymously();
    final signedIn = result.user;
    if (signedIn == null) throw StateError('Sign-in failed');
    return signedIn;
  }
}

/// Raised when Firebase isn't available for an action that needs it.
class NotConfiguredException implements Exception {
  @override
  String toString() => tr('Firebase is not configured');
}

/// Restaurants and menus bundled with the app (assets/starter_data.json): real Hasilpur
/// listings, shown before an administrator imports them and as the offline fallback.
class StarterDataSource {
  StarterDataSource._();

  static final instance = StarterDataSource._();

  Future<StarterData>? _data;

  /// Lets tests supply the file contents instead of the asset bundle.
  @visibleForTesting
  static String? testJson;

  Future<StarterData> parsed() => _data ??= () async {
        final json = testJson ?? await rootBundle.loadString('assets/starter_data.json');
        return compute(StarterDataParser.parse, json);
      }();

  Future<List<Restaurant>> restaurants() async =>
      (await parsed()).restaurants.where((r) => r.approvalStatus == Restaurant.statusApproved).toList();

  Future<Restaurant?> restaurant(String id) async {
    for (final r in await restaurants()) {
      if (r.restaurantId == id) return r;
    }
    return null;
  }

  Future<List<MenuItem>> menu(String restaurantId) async => List.of((await parsed()).menus[restaurantId] ?? []);

  Future<List<MenuItem>> allMenuItems() async => [for (final m in (await parsed()).menus.values) ...m];
}

/// Whether the bundled starter data may fill gaps in Firestore. After the administrator's
/// import (Config/app.starterDataImported = true), Firestore alone decides what exists, so
/// restaurants an admin deletes or rejects stay hidden — except restaurants added to the
/// bundled data after that import (their createdAt is later), which the administrator has
/// never had the chance to import, edit or remove.
class StarterGate {
  StarterGate._();

  static bool? _lastKnown;

  /// When the starter data was imported (null if unknown or never).
  static DateTime? _importedAt;

  static Future<bool> imported() async {
    if (!Backend.isConfigured) return false;
    try {
      final doc = await Backend.db.collection(Backend.config).doc(Backend.appConfigDoc).get();
      final data = doc.data();
      _lastKnown = data?[Backend.starterImportedField] == true;
      final at = data?[Backend.starterImportedAtField];
      _importedAt = at is Timestamp ? at.toDate() : (at is DateTime ? at : null);
      return _lastKnown!;
    } catch (_) {
      return _lastKnown ?? false;
    }
  }

  /// True if a bundled restaurant was added after the starter data was imported, so it is
  /// still shown although Firestore doesn't have it. Call after [imported].
  static bool addedAfterImport(Restaurant? r) => isAfter(r?.createdAt, _importedAt);

  /// [created] is after [imported]; false if either is unknown.
  static bool isAfter(DateTime? created, DateTime? imported) =>
      created != null && imported != null && created.isAfter(imported);
}
