import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'urdu.dart';

/// The app's language: the phone's language, English or Urdu (saved on this phone), as in
/// Settings → Language on Android. Screens call [tr] / [trf] while building, and the app root
/// rebuilds when the language changes, so every text switches at once (Urdu right to left).
class AppLanguage extends ChangeNotifier {
  AppLanguage._();

  static final AppLanguage instance = AppLanguage._();

  static const _key = 'app_language';

  /// '' = the phone's language, 'en' or 'ur'.
  String _code = '';

  String get code => _code;

  /// Null follows the phone; otherwise the chosen locale.
  Locale? get locale => _code.isEmpty ? null : Locale(_code);

  static const supportedLocales = [Locale('en'), Locale('ur')];

  /// Whether texts are shown in Urdu right now.
  bool get isUrdu {
    if (_code.isNotEmpty) return _code == 'ur';
    return PlatformDispatcher.instance.locale.languageCode == 'ur';
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _code = p.getString(_key) ?? '';
    notifyListeners();
  }

  Future<void> set(String code) async {
    if (code == _code) return;
    _code = code;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, code);
  }

  /// For tests.
  @visibleForTesting
  void setForTest(String code) {
    _code = code;
    notifyListeners();
  }
}

/// [english] in the app's language (Urdu when chosen and translated, else the English text).
String tr(String english) {
  if (!AppLanguage.instance.isUrdu) return english;
  return urduTexts[english] ?? english;
}

/// Like [tr] for a text with {named} placeholders: the English template (e.g.
/// 'Restaurants in {city}') is translated first, then the values are filled in.
String trf(String englishTemplate, Map<String, Object?> values) {
  var s = tr(englishTemplate);
  values.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}

/// A count text: [one] when n == 1, else [other]; both may use {n}.
String trn(int n, String one, String other, [Map<String, Object?> values = const {}]) =>
    trf(n == 1 ? one : other, {'n': n, ...values});
