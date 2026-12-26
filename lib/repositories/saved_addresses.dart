import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';

enum AddressKind { home, work, other }

/// A place this customer orders to: "Home", "Work" or their own name for it, with the typed address
/// and, if they shared it, the exact location.
class SavedAddress {
  const SavedAddress({required this.kind, this.name = '', this.address = '', this.pin});

  final AddressKind kind;

  /// Only for [AddressKind.other], e.g. "Ammi’s house".
  final String name;
  final String address;
  final (double lat, double lng)? pin;

  static const maxName = 30;

  /// One home, one work, and one of each other name.
  String get id => kind == AddressKind.other ? 'other:${name.trim().toLowerCase()}' : kind.name;

  String get label => switch (kind) {
    AddressKind.home => AppLanguage.instance.isUrdu ? 'گھر' : 'Home',
    AddressKind.work => tr('Work'),
    AddressKind.other => name,
  };

  /// A name when it needs one, and somewhere to deliver.
  bool get isValid => (kind != AddressKind.other || name.trim().isNotEmpty) && (address.trim().isNotEmpty || pin != null);

  bool matches(String typed) => address.isNotEmpty && address == typed.trim();

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (kind == AddressKind.other) 'name': name.trim(),
    'address': address.trim(),
    if (pin case final p?) ...{'lat': p.$1, 'lng': p.$2},
  };

  /// Null when it can't be used.
  static SavedAddress? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = AddressKind.values.where((k) => k.name == j['kind']).firstOrNull;
    if (kind == null) return null;
    final (lat, lng) = (j['lat'], j['lng']);
    final a = SavedAddress(
      kind: kind,
      name: j['name'] is String ? j['name'] as String : '',
      address: j['address'] is String ? j['address'] as String : '',
      pin: lat is num && lng is num ? (lat.toDouble(), lng.toDouble()) : null,
    );
    return a.isValid ? a : null;
  }
}

/// The customer's saved addresses, kept on this phone only (guests have them too).
abstract final class SavedAddresses {
  static const max = 8;
  static const _key = 'saved_addresses';

  static Future<List<SavedAddress>> load() async =>
      decode((await SharedPreferences.getInstance()).getString(_key));

  static List<SavedAddress> decode(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json);
      return list is List ? [for (final j in list) ?SavedAddress.fromJson(j)] : [];
    } catch (_) {
      return [];
    }
  }

  /// [list] with [a] added, or in the place of the one it replaces: [old] (being edited), or the one
  /// with the same name. Home comes first, then work.
  static List<SavedAddress> put(List<SavedAddress> list, SavedAddress a, {SavedAddress? old}) {
    final out = [...list];
    var at = out.indexWhere((x) => x.id == (old ?? a).id);
    if (at < 0) at = out.length;
    out.removeWhere((x) => x.id == a.id || x.id == old?.id);
    out.insert(at.clamp(0, out.length), a);
    return [for (final k in AddressKind.values) ...out.where((x) => x.kind == k)];
  }

  static Future<List<SavedAddress>> save(SavedAddress a, {SavedAddress? old}) async =>
      _store(put(await load(), a, old: old));

  static Future<List<SavedAddress>> delete(SavedAddress a) async =>
      _store((await load())..removeWhere((x) => x.id == a.id));

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);

  static Future<List<SavedAddress>> _store(List<SavedAddress> list) async {
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(list));
    return list;
  }
}
