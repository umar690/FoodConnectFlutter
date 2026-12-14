import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The last few searches on this phone, newest first, shown under the search box.
class RecentSearches extends ChangeNotifier {
  RecentSearches._();

  static final instance = RecentSearches._();

  static const max = 8;
  static const _key = 'recent_searches';

  List<String> _items = const [];
  bool _loaded = false;

  List<String> get items => _items;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _items = (prefs.getStringList(_key) ?? const []).where((s) => s.trim().isNotEmpty).toList();
    _loaded = true;
    notifyListeners();
  }

  Future<void> add(String? query) async {
    await load();
    final updated = withQuery(_items, query, max);
    if (listEquals(updated, _items)) return;
    _items = updated;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _items);
  }

  Future<void> clear() async {
    _items = const [];
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// The query first, without an earlier copy (ignoring letter case), at most [max].
  /// Blank or one-letter queries are not kept.
  static List<String> withQuery(List<String> current, String? query, int max) {
    final q = (query ?? '').trim().replaceAll('\n', ' ');
    final out = <String>[if (q.length >= 2) q];
    for (final s in current) {
      if (out.length >= max) break;
      if (s.toLowerCase() != q.toLowerCase()) out.add(s);
    }
    return out;
  }
}
