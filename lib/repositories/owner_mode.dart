import 'package:shared_preferences/shared_preferences.dart';

/// Restaurant owner mode: once an owner signs in and their restaurant loads, the app opens straight
/// to their restaurant (orders, riders, menu, settings) instead of the customer screens, until they
/// sign out.
class OwnerMode {
  OwnerMode._();

  static const _kOn = 'owner_mode.on';
  static const _kSelected = 'owner_mode.selected';

  static Future<bool> isOn() async => (await SharedPreferences.getInstance()).getBool(_kOn) ?? false;

  static Future<void> set(bool on) async => (await SharedPreferences.getInstance()).setBool(_kOn, on);

  /// The restaurant shown last (owners with more than one).
  static Future<String?> selected() async => (await SharedPreferences.getInstance()).getString(_kSelected);

  static Future<void> setSelected(String id) async => (await SharedPreferences.getInstance()).setString(_kSelected, id);
}

/// Administrator mode: once an administrator signs in, the app opens straight to the
/// administrator's dashboard instead of the customer screens, until they log out.
class AdminMode {
  AdminMode._();

  static const _kOn = 'admin_mode.on';

  static Future<bool> isOn() async => (await SharedPreferences.getInstance()).getBool(_kOn) ?? false;

  static Future<void> set(bool on) async => (await SharedPreferences.getInstance()).setBool(_kOn, on);
}
