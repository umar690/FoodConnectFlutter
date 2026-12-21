import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/news_post.dart';
import '../repositories/news_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import 'admin_alerts.dart';
import 'app_notifications.dart';
import 'order_alerts.dart';

/// Which News posts this phone already knows about (shown in a notification or seen in the News
/// screen). Tracked by post id, not by date, so a post published later than it was written (an
/// owner's deal the admin approved, a post that was hidden first) is still announced once.
class NewsSeen {
  NewsSeen._();

  /// Most ids kept (the feed shows at most 50 posts).
  static const maxIds = 300;
  static const _kIds = 'update_checks.news_known_ids';

  /// False until the first check or News visit on this phone.
  static Future<bool> hasBaseline() async => (await SharedPreferences.getInstance()).containsKey(_kIds);

  static Future<Set<String>> known() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kIds) ?? '';
    return raw.isEmpty ? <String>{} : raw.split(',').toSet();
  }

  /// Remembers these posts as known (nothing to announce for them).
  static Future<void> markKnown(Iterable<NewsPost> posts) async {
    final ids = [
      for (final p in posts)
        if (p.newsId.isNotEmpty) p.newsId,
    ];
    final merged = merge(await known(), ids, maxIds);
    await (await SharedPreferences.getInstance()).setString(_kIds, merged.join(','));
  }

  /// Posts not known yet, newest first.
  static List<NewsPost> unknown(List<NewsPost> posts, Set<String> known) {
    final out = [
      for (final p in posts)
        if (p.newsId.isNotEmpty && !known.contains(p.newsId)) p,
    ];
    int t(NewsPost p) => p.createdAt?.millisecondsSinceEpoch ?? 0;
    out.sort((a, b) => t(b).compareTo(t(a)));
    return out;
  }

  /// New ids first, then the old ones, at most [max].
  static List<String> merge(Set<String> known, List<String> added, int max) =>
      {...added, ...known}.where((id) => id.isNotEmpty).take(max).toList();
}

/// Checks for news (new posts for the user's city) and the rider's approval. iPhones don't run
/// apps in the background on a timer, so instead of Android's 30-minute job this runs when the
/// app starts and whenever it comes back to the screen, at most every [minGap].
class UpdateChecks with WidgetsBindingObserver {
  UpdateChecks._();

  static final instance = UpdateChecks._();

  static const minGap = Duration(minutes: 15);

  /// Most news notifications at once; more become one summary (as on Android).
  static const maxNewsEach = 2;

  static const _kRiderVerified = 'update_checks.rider_verified_';

  DateTime? _lastRun;
  bool _running = false;
  bool _started = false;

  /// Runs the checks now and on every return to the app.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    run();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) run();
  }

  /// Both checks, unless they ran less than [minGap] ago. A due order reminder goes into the
  /// in-app list every time.
  Future<void> run({bool force = false}) async {
    await AppNotifications.instance.catchUpOrderReminder();
    final now = DateTime.now();
    if (_running || (!force && _lastRun != null && now.difference(_lastRun!) < minGap)) return;
    _running = true;
    _lastRun = now;
    try {
      await Future.wait([_checkNews(), _checkRider(), AdminAlerts.check(), OrderAlerts.check()]);
    } finally {
      _running = false;
    }
  }

  Future<void> _checkNews() async {
    final n = AppNotifications.instance;
    await n.load();
    if (!n.isEnabled(AppNotifications.typeNews)) return;
    try {
      final city = SelectedCity.instance.city;
      final posts = await NewsRepository.instance.news(city?.cityId);
      if (!await NewsSeen.hasBaseline()) {
        // First check on this phone: remember what is there, don't announce old posts.
        await NewsSeen.markKnown(posts);
        return;
      }
      // By post id, so a deal approved hours after it was written is still announced.
      final fresh = NewsSeen.unknown(posts, await NewsSeen.known());
      if (fresh.isEmpty) return;
      final place = city?.cityName ?? 'City Food Cart';
      for (final m in newsMessages(fresh, place)) {
        await n.post(AppNotifications.typeNews, m.title, m.body, target: m.target);
      }
      await NewsSeen.markKnown(fresh);
    } catch (e) {
      debugPrint('News check: $e');
    }
  }

  /// The notifications for [fresh] posts (newest first): one each, or one summary for many.
  static List<({String title, String body, String? target})> newsMessages(List<NewsPost> fresh, String place) {
    if (fresh.length <= maxNewsEach) {
      return [
        for (final p in fresh)
          (
            title: trf('📰 {title}', {'title': p.title}),
            body: trf('{place} · {text}', {'place': place, 'text': excerpt(p.body)}),
            target: p.newsId,
          ),
      ];
    }
    final n = fresh.length;
    return [
      (
        title: trn(n, '📰 1 new post in {place}', '📰 {n} new posts in {place}', {'place': place}),
        body: trf('Latest: {title}', {'title': fresh.first.title}),
        target: null,
      ),
    ];
  }

  Future<void> _checkRider() async {
    final n = AppNotifications.instance;
    await n.load();
    await MyRegistrations.instance.load();
    final riderId = MyRegistrations.instance.riderId;
    if (riderId == null || !n.isEnabled(AppNotifications.typeRider)) return;
    try {
      final rider = await RegistrationRepository.instance.myRider(riderId);
      if (rider == null) return;
      final p = await SharedPreferences.getInstance();
      final key = '$_kRiderVerified$riderId';
      final verified = rider.isVerified;
      if (justApproved(p.getInt(key) ?? -1, verified)) {
        await n.post(
          AppNotifications.typeRider,
          tr('✅ Your rider profile is approved'),
          tr('Customers can now find and call you in the Riders tab. Tap “Go online for today” when you’re working.'),
          target: riderId,
        );
      }
      await p.setInt(key, verified ? 1 : 0);
    } catch (e) {
      debugPrint('Rider check: $e');
    }
  }

  /// Was not verified at the last check (-1 = never checked, 0 = no, 1 = yes) and is now.
  static bool justApproved(int known, bool verifiedNow) => known == 0 && verifiedNow;

  /// One line, at most 120 characters.
  static String excerpt(String? body) {
    if (body == null) return '';
    final one = body.replaceAll('\n', ' ').trim();
    return one.length <= 120 ? one : '${one.substring(0, 117).trim()}…';
  }
}
