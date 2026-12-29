import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/backend.dart';
import '../repositories/customer_reports.dart';
import '../repositories/login_guard.dart';
import '../repositories/news_repository.dart';
import '../repositories/order_requests.dart';
import '../utils/rider_safety.dart';
import 'app_notifications.dart';

/// One waiting item: its id and a name to show (may be empty).
class AdminAlertItem {
  AdminAlertItem(this.id, String? name) : name = name?.trim() ?? '';

  final String id;
  final String name;
}

/// Administrator alerts, as on Android: new rider profiles and restaurant sign-ups waiting for
/// approval, deals owners sent, and rider reports. Each item is announced once (tracked by id);
/// the first check on a phone only remembers what is already there. Flutter has no background
/// job, so this runs with the other [UpdateChecks] (app start and return, at most every 15 min).
class AdminAlerts {
  AdminAlerts._();

  static const kindRiders = 'riders';
  static const kindRestaurants = 'restaurants';
  static const kindDeals = 'deals';
  static const kindReports = 'reports';

  /// Restaurant logins locked after five wrong passwords.
  static const kindLogins = 'logins';

  /// Orders customers reported a problem with.
  static const kindProblems = 'problems';
  static const kindFakes = 'fakes';

  /// Most ids kept per kind.
  static const maxIds = 500;

  static const _kKnown = 'admin_alerts.known_';

  /// Whether to check at all: only when an email account is signed in (admins use one).
  static bool mayBeAdmin() => AdminRepository.instance.currentEmailUser != null;

  /// Runs the check; never throws.
  static Future<void> check() async {
    try {
      final n = AppNotifications.instance;
      await n.load();
      if (!mayBeAdmin() || !n.isEnabled(AppNotifications.typeAdmin)) return;
      if (!await AdminRepository.instance.isCurrentAdmin()) return;
      await _load();
    } catch (e) {
      debugPrint('Admin alerts: $e');
    }
  }

  static Future<void> _load() async {
    final db = Backend.db;
    // Each kind on its own: a failing query just skips that kind.
    await Future.wait([
      _kind(kindRiders, () async {
        // Only what is waiting (new riders start unverified, new restaurants "pending"), so a
        // check reads a few documents, not the whole collections.
        final q = await db.collection(Backend.riders).where('isVerified', isEqualTo: false).get();
        return [
          for (final d in q.docs)
            if (d.data()['deactivatedByAdmin'] != true && d.data()['isVerified'] != true)
              AdminAlertItem(d.id, withCity(_s(d, 'riderName'), _s(d, 'cityName'))),
        ];
      }),
      _kind(kindRestaurants, () async {
        final q = await db
            .collection(Backend.restaurants)
            .where('approvalStatus', isEqualTo: Restaurant.statusPending)
            .get();
        return [
          for (final d in q.docs)
            if (_s(d, 'approvalStatus') != Restaurant.statusApproved &&
                _s(d, 'approvalStatus') != Restaurant.statusRejected)
              AdminAlertItem(d.id, withCity(_s(d, 'restaurantName'), _s(d, 'cityName'))),
        ];
      }),
      _kind(kindDeals, () async {
        final q = await db.collection(NewsRepository.collection).where('isPublished', isEqualTo: false).get();
        return [
          for (final d in q.docs)
            if (d.data()['fromOwner'] == true) AdminAlertItem(d.id, dealName(_s(d, 'restaurantName'), _s(d, 'title'))),
        ];
      }),
      _kind(kindReports, () async {
        final q = await db.collection(RiderSafety.collectionReports).get();
        return [for (final d in q.docs) AdminAlertItem(d.id, _s(d, 'reason'))];
      }),
      _kind(kindLogins, () async {
        return [for (final l in await LoginGuard.locked()) AdminAlertItem(lockId(l), l.restaurantName ?? l.email)];
      }),
      _kind(kindProblems, () async {
        return [
          for (final o in await OrderRequests.reported(DateTime.now()))
            if (o.hasOpenProblem)
              AdminAlertItem(o.id, '${o.restaurantName}: ${OrderRequests.problemLabel(o.problem)}'),
        ];
      }),
      _kind(kindFakes, () async {
        return [
          for (final r in await CustomerReports.recent(DateTime.now()))
            AdminAlertItem(r.id, '${r.restaurantName}: ${OrderRequests.notTakenLabel(r.reason)}'),
        ];
      }),
    ]);
  }

  static String? _s(DocumentSnapshot<Map<String, dynamic>> d, String field) {
    final v = d.data()?[field];
    return v is String ? v : null;
  }

  static Future<void> _kind(String kind, Future<List<AdminAlertItem>> Function() query) async {
    try {
      await _announce(kind, await query());
    } catch (e) {
      debugPrint('Admin alerts ($kind): $e');
    }
  }

  static Future<void> _announce(String kind, List<AdminAlertItem> waiting) async {
    final p = await SharedPreferences.getInstance();
    final key = '$_kKnown$kind';
    final baseline = p.containsKey(key);
    final known = split(p.getString(key));
    // A locked restaurant can't log in now, so that is announced on the first check too.
    final fresh = baseline || kind == kindLogins ? unknown(waiting, known) : <AdminAlertItem>[];
    if (fresh.isNotEmpty) {
      var body = names(fresh);
      if (body.isEmpty) body = tr('Tap to open the admin screen.');
      await AppNotifications.instance.post(AppNotifications.typeAdmin, title(kind, fresh.length), body, target: kind);
    }
    // Remember everything waiting now (also on the first check, so old items stay quiet).
    await p.setString(key, merge(known, [for (final e in waiting) e.id], maxIds).join(','));
  }

  /// The notification title for [n] new items of [kind].
  static String title(String kind, int n) => switch (kind) {
    kindRiders => trn(n, '🛵 New rider profile to approve', '🛵 {n} new rider profiles to approve'),
    kindRestaurants => trn(
      n,
      '🍽️ New restaurant waiting for approval',
      '🍽️ {n} new restaurants waiting for approval',
    ),
    kindDeals => trn(n, '🏷️ A restaurant sent a deal to publish', '🏷️ {n} restaurant deals to publish'),
    kindLogins => trn(
      n,
      '🔒 Restaurant login locked: 5 wrong passwords',
      '🔒 {n} restaurant logins locked: 5 wrong passwords',
    ),
    kindProblems => trn(n, '🚩 A customer reported a problem', '🚩 {n} customers reported a problem'),
    kindFakes => trn(n, '⚠️ A customer didn’t take an order', '⚠️ {n} orders weren’t taken by customers'),
    _ => trn(n, '🚩 A rider was reported', '🚩 {n} new rider reports'),
  };

  // ---------------------------------------------------------------- pure helpers (unit tested)

  /// One id per lock, so a login that is unlocked and locked again is announced again.
  static String lockId(LoginLock l) => '${l.email}@${l.lockedAt?.millisecondsSinceEpoch ?? 0}'.replaceAll(',', '');

  /// Items not announced before, in their order.
  static List<AdminAlertItem> unknown(List<AdminAlertItem> waiting, Set<String> known) => [
    for (final e in waiting)
      if (e.id.isNotEmpty && !known.contains(e.id)) e,
  ];

  /// Known ids plus new ones, keeping the newest [max].
  static List<String> merge(Iterable<String> known, Iterable<String> add, int max) {
    final added = add.toSet();
    final all = <String>{...known.where((id) => !added.contains(id)), ...added}.toList();
    return all.length <= max ? all : all.sublist(all.length - max);
  }

  /// Up to three names joined, then "+N" for the other named ones.
  static String names(List<AdminAlertItem> fresh) {
    final named = [
      for (final e in fresh)
        if (e.name.isNotEmpty) e.name,
    ];
    final shown = named.take(3).toList();
    final s = shown.join(' · ');
    final more = named.length - shown.length;
    return more > 0 ? '$s +$more' : s;
  }

  /// "Name (City)", or whichever of the two is there.
  static String withCity(String? name, String? city) {
    final n = name?.trim() ?? '';
    final c = city?.trim() ?? '';
    if (n.isEmpty) return c;
    return c.isEmpty ? n : '$n ($c)';
  }

  /// "Restaurant: title" for an owner's deal.
  static String dealName(String? restaurant, String? title) {
    final who = restaurant?.trim() ?? '';
    final t = title?.trim() ?? '';
    if (who.isEmpty) return t;
    return t.isEmpty ? who : '$who: $t';
  }

  /// The saved "a,b,c" ids.
  static Set<String> split(String? raw) =>
      raw == null || raw.isEmpty ? <String>{} : raw.split(',').where((s) => s.isNotEmpty).toSet();
}
