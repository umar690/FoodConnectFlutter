import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';

/// The newest version of one app, as the administrator wrote it, and where to get it.
class AppRelease {
  const AppRelease(this.version, this.link);

  final String version;
  final String link;
}

/// "New version available" (Config/appVersion, the same document for both apps). The administrator
/// writes the newest version and its link; older apps then show a message with an Update button.
class AppUpdate {
  AppUpdate._();

  /// This app's version; keep in step with `version:` in pubspec.yaml.
  static const current = '1.1.7';

  static const docId = 'appVersion';
  static const _kShown = 'app_update.shown';

  static bool get isIPhone => defaultTargetPlatform == TargetPlatform.iOS;

  static DocumentReference<Map<String, dynamic>> get _doc => Backend.db.collection(Backend.config).doc(docId);

  /// "1.2" or "1.2.3".
  static bool isVersion(String s) => RegExp(r'^\d{1,4}(\.\d{1,4}){1,3}$').hasMatch(s.trim());

  static bool isLink(String s) {
    final u = Uri.tryParse(s.trim());
    return u != null && u.scheme == 'https' && u.host.contains('.');
  }

  /// True when [version] is newer than [than] ("1.1.10" is newer than "1.1.9").
  static bool isNewer(String version, String than) {
    if (!isVersion(version) || !isVersion(than)) return false;
    final a = version.trim().split('.').map(int.parse).toList();
    final b = than.trim().split('.').map(int.parse).toList();
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  static AppRelease _read(Map<String, dynamic>? m, String app) {
    String text(String key) => m?[key] is String ? (m![key] as String).trim() : '';
    return AppRelease(text('${app}Version'), text('${app}Link'));
  }

  /// What the administrator wrote: Android, then iPhone.
  static Future<(AppRelease, AppRelease)> load() async {
    final m = (await _doc.get().timeout(const Duration(seconds: 15))).data();
    return (_read(m, 'android'), _read(m, 'iphone'));
  }

  static Future<void> save(AppRelease android, AppRelease iphone) => _doc
      .set({
        'androidVersion': android.version,
        'androidLink': android.link,
        'iphoneVersion': iphone.version,
        'iphoneLink': iphone.link,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      .timeout(const Duration(seconds: 15));

  /// The newer version for this phone, or null when the app is up to date or it can't tell.
  static Future<AppRelease?> available() async {
    if (!Backend.isConfigured) return null;
    try {
      final (android, iphone) = await load();
      final mine = isIPhone ? iphone : android;
      return isNewer(mine.version, current) && isLink(mine.link) ? mine : null;
    } catch (e) {
      debugPrint('New version: $e');
      return null;
    }
  }

  /// Once a day for each version.
  static Future<bool> shouldShow(AppRelease r, DateTime now) async {
    final p = await SharedPreferences.getInstance();
    final key = '${r.version}@${now.year}-${now.month}-${now.day}';
    if (p.getString(_kShown) == key) return false;
    await p.setString(_kShown, key);
    return true;
  }
}
