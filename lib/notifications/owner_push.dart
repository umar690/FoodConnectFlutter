import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../repositories/backend.dart';
import '../repositories/owner_repository.dart';
import '../repositories/registration_repository.dart';
import 'app_notifications.dart';
import 'order_alerts.dart';

/// The alert server (alert-server/worker.js): sends the restaurant's phones a push notification
/// for a new order, and a rider's when a restaurant picks them, even when the app is closed there.
class AlertServer {
  AlertServer._();

  /// Its address, e.g. "https://cityfoodcart-alerts.example.workers.dev". Empty until it's set up.
  static const url = '';

  /// Tells it about an order just saved (or a rider just picked), so the alert goes out at once. If this fails, the
  /// server's own check finds the order within about a minute.
  static Future<void> ping(String orderId, {String server = url, http.Client? client}) async {
    if (server.isEmpty) return;
    final c = client ?? http.Client();
    try {
      await c
          .post(
            Uri.parse(server),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({'orderId': orderId}),
          )
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Alert server: $e');
    } finally {
      if (client == null) c.close();
    }
  }
}

/// Registers this phone for its restaurant owner's new-order alerts (OwnerDevices in Firestore,
/// read only by the alert server), and removes it when they log out.
class OwnerPush {
  OwnerPush._();

  static const collection = 'OwnerDevices';

  /// The notification channel the alert server names.
  static const channel = 'new_orders';

  static const _kInstall = 'owner_push.install';
  static const _kRegistered = 'owner_push.registered';

  static bool _started = false;
  static List<String> _restaurants = const [];

  /// This phone's address for alerts (its Firebase Installation ID), once registered.
  static String? _fid;

  static bool get _supported =>
      Backend.isConfigured &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Once Firebase is up: what happens when an alert arrives or is tapped.
  static Future<void> start() async {
    if (_started || !_supported) return;
    _started = true;
    try {
      FirebaseMessaging.onBackgroundMessage(ownerPushArrived);
      FirebaseMessaging.onMessageOpenedApp.listen(_tapped);
      final m = FirebaseMessaging.instance;
      // Registered, or registered again with a new address: save it.
      m.onRegistered.listen((fid) {
        _fid = fid;
        _save();
        RiderPush._save(fid);
      }, onError: (Object e) => debugPrint('Push registration: $e'));
      // The app was opened by tapping an alert.
      final first = await m.getInitialMessage();
      if (first != null) _tapped(first);
    } catch (e) {
      debugPrint('Push: $e');
    }
  }

  static void _tapped(RemoteMessage m) {
    if (isNewOrder(m.data)) AppNotifications.instance.showNewOrders();
    final id = m.data['orderId'];
    if (RiderPush.isDelivery(m.data) && id is String) AppNotifications.instance.showDelivery(id);
  }

  static bool isNewOrder(Map<String, dynamic> data) => data['type'] == 'newOrder';

  /// The owner's restaurants are open on this phone: alert it about their orders.
  /// Only owners' phones are ever registered (automatic registration is off in both apps).
  static Future<void> register(Iterable<String> restaurantIds) async {
    _restaurants = [
      for (final id in restaurantIds)
        if (id.isNotEmpty) id,
    ];
    if (!_supported || _restaurants.isEmpty) return;
    try {
      final n = AppNotifications.instance;
      await n.load();
      // Order notifications are switched off in Settings.
      if (!n.isEnabled(AppNotifications.typeOrder)) return await _remove();
      await start();
      // The address arrives through onRegistered.
      await FirebaseMessaging.instance.register();
    } catch (e) {
      // Offline, or an iPhone app signed without Apple's push service: the app's own checks stay.
      debugPrint('Push registration: $e');
    }
  }

  static Future<void> _save() async {
    final fid = _fid;
    if (!_supported || _restaurants.isEmpty || fid == null) return;
    try {
      final user = OwnerRepository.instance.currentEmailUser;
      if (user == null) return;
      final p = await SharedPreferences.getInstance();
      final install = await _installId(p);
      final ids = [for (final r in _restaurants) deviceId(install, r)];
      // Remembered first, so logging out removes whatever got saved.
      await p.setStringList(_kRegistered, {...?p.getStringList(_kRegistered), ...ids}.toList());
      for (final (i, id) in ids.indexed) {
        await Backend.db.collection(collection).doc(id).set({
          'restaurantId': _restaurants[i],
          'uid': user.uid,
          'email': OwnerAccess.normalizeEmail(user.email),
          'fid': fid,
          'app': 'flutter',
          'lang': AppLanguage.instance.isUrdu ? 'ur' : 'en',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('Push registration: $e');
    }
  }

  /// This phone's own id in the lists of phones to alert.
  static Future<String> _installId(SharedPreferences p) async {
    var install = p.getString(_kInstall);
    if (install == null) await p.setString(_kInstall, install = newInstallId());
    return install;
  }

  /// Order notifications were switched on or off in Settings.
  static Future<void> settingChanged() => register(_restaurants);

  /// Before logging out: this phone gets no more alerts for the restaurant, or for the rider
  /// profile (it belongs to the account too).
  static Future<void> unregister() async {
    _restaurants = const [];
    if (!_supported) return;
    try {
      await (_remove(), RiderPush.remove(forgetAddress: true)).wait.timeout(const Duration(seconds: 6));
    } catch (e) {
      debugPrint('Push removal: $e');
    }
  }

  static Future<void> _remove() async {
    final p = await SharedPreferences.getInstance();
    final ids = p.getStringList(_kRegistered) ?? const [];
    if (ids.isEmpty) return;
    // The address stops working even if the list below can't be updated (offline).
    try {
      await FirebaseMessaging.instance.unregister().timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Push removal: $e');
    }
    _fid = null;
    RiderPush._saved = null;
    for (final id in ids) {
      try {
        await Backend.db.collection(collection).doc(id).delete().timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('Push removal: $e');
      }
    }
    await p.remove(_kRegistered);
  }

  @visibleForTesting
  static String deviceId(String install, String restaurantId) => '${install}_$restaurantId';

  @visibleForTesting
  static String newInstallId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return [for (var i = 0; i < 20; i++) chars[random.nextInt(chars.length)]].join();
  }
}

/// Registers a rider's phone (RiderDevices in Firestore, read only by the alert server), so it
/// rings when a restaurant picks them, even when the app is closed. Does nothing until the alert
/// server is set up ([AlertServer.url]).
class RiderPush {
  RiderPush._();

  static const collection = 'RiderDevices';

  /// The notification channel the alert server names.
  static const channel = 'rider_orders';

  static const _kDevice = 'rider_push.device';

  /// The rider profile registered in this run of the app; null when it isn't.
  static String? _saved;

  static bool get isRegistered => _saved != null;

  static bool get _on => AlertServer.url.isNotEmpty && OwnerPush._supported;

  static bool isDelivery(Map<String, dynamic> data) => data['type'] == 'riderOrder';

  /// Registers this phone's rider profile, or removes it when there is none or alerts are off.
  static Future<void> sync() async {
    if (!_on) return;
    try {
      final n = AppNotifications.instance;
      await n.load();
      final id = MyRegistrations.instance.riderId;
      if (id == null || !n.isEnabled(AppNotifications.typeRider)) return await remove();
      if (_saved == id) return;
      await OwnerPush.start();
      // The address arrives through onRegistered, which saves it.
      final fid = OwnerPush._fid;
      if (fid != null) return await _save(fid);
      await FirebaseMessaging.instance.register();
    } catch (e) {
      // Offline, or an iPhone app signed without Apple's push service: the popup in the app stays.
      debugPrint('Push registration: $e');
    }
  }

  static Future<void> _save(String fid) async {
    final id = MyRegistrations.instance.riderId;
    if (!_on || id == null || !AppNotifications.instance.isEnabled(AppNotifications.typeRider)) return;
    try {
      final user = await Backend.withUser();
      final p = await SharedPreferences.getInstance();
      final device = OwnerPush.deviceId(await OwnerPush._installId(p), id);
      // Remembered first, so leaving removes whatever got saved.
      await p.setString(_kDevice, device);
      await Backend.db.collection(collection).doc(device).set({
        'riderId': id,
        'uid': user.uid,
        'fid': fid,
        'app': 'flutter',
        'lang': AppLanguage.instance.isUrdu ? 'ur' : 'en',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _saved = id;
    } catch (e) {
      debugPrint('Push registration: $e');
    }
  }

  /// Signing out ([forgetAddress]), no rider profile here any more, or alerts switched off.
  static Future<void> remove({bool forgetAddress = false}) async {
    _saved = null;
    final p = await SharedPreferences.getInstance();
    final device = p.getString(_kDevice);
    if (device == null) return;
    await p.remove(_kDevice);
    try {
      if (forgetAddress) {
        OwnerPush._fid = null;
        await FirebaseMessaging.instance.unregister().timeout(const Duration(seconds: 3));
      }
    } catch (e) {
      debugPrint('Push removal: $e');
    }
    try {
      await Backend.db.collection(collection).doc(device).delete().timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Push removal: $e');
    }
  }
}

/// An alert arrived while the app was closed or behind another app; the phone shows it by itself.
/// Only remembers the order, so the app's own check doesn't announce it a second time.
@pragma('vm:entry-point')
Future<void> ownerPushArrived(RemoteMessage m) async {
  final id = m.data['orderId'];
  if (OwnerPush.isNewOrder(m.data) && id is String) await OrderAlerts.markSeenIds([id]);
}
