import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/notifications/admin_alerts.dart';
import 'package:foodconnect_pakistan/notifications/app_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

AdminAlertItem _e(String id, [String? name]) => AdminAlertItem(id, name);

void main() {
  tearDown(() => AppLanguage.instance.setForTest('en'));

  test('unknown keeps only new ids, in order, and skips empty ids', () {
    final fresh = AdminAlerts.unknown([_e('a'), _e(''), _e('b'), _e('c')], {'b'});
    expect(fresh.map((e) => e.id), ['a', 'c']);
    expect(AdminAlerts.unknown([_e('a')], {'a'}), isEmpty);
  });

  test('merge adds new ids at the end and keeps the newest max', () {
    expect(AdminAlerts.merge(['a', 'b'], ['c', 'a'], 10), ['b', 'c', 'a']);
    expect(AdminAlerts.merge(['a', 'b', 'c'], ['d', 'e'], 3), ['c', 'd', 'e']);
    expect(AdminAlerts.merge(const [], const [], AdminAlerts.maxIds), isEmpty);
    final many = [for (var i = 0; i < 600; i++) '$i'];
    final kept = AdminAlerts.merge(const [], many, AdminAlerts.maxIds);
    expect(kept.length, 500);
    expect(kept.first, '100');
    expect(kept.last, '599');
  });

  test('names shows up to three names then +N; unnamed items are left out', () {
    expect(AdminAlerts.names([_e('1', 'Ali'), _e('2', ' '), _e('3', 'Sara')]), 'Ali · Sara');
    expect(AdminAlerts.names([for (var i = 0; i < 5; i++) _e('$i', 'R$i')]), 'R0 · R1 · R2 +2');
    expect(AdminAlerts.names([_e('1'), _e('2', '')]), '');
  });

  test('withCity and dealName', () {
    expect(AdminAlerts.withCity('Ali', 'Hasilpur'), 'Ali (Hasilpur)');
    expect(AdminAlerts.withCity(' Ali ', null), 'Ali');
    expect(AdminAlerts.withCity(null, 'Lahore'), 'Lahore');
    expect(AdminAlerts.withCity('', ''), '');
    expect(AdminAlerts.dealName('Pizza Hut', '20% off'), 'Pizza Hut: 20% off');
    expect(AdminAlerts.dealName('Pizza Hut', ' '), 'Pizza Hut');
    expect(AdminAlerts.dealName(null, '20% off'), '20% off');
  });

  test('split reads the saved ids', () {
    expect(AdminAlerts.split(null), isEmpty);
    expect(AdminAlerts.split('a,,b'), {'a', 'b'});
  });

  test('titles use the count, in English and Urdu', () {
    expect(AdminAlerts.title(AdminAlerts.kindRiders, 1), '🛵 New rider profile to approve');
    expect(AdminAlerts.title(AdminAlerts.kindRestaurants, 3), '🍽️ 3 new restaurants waiting for approval');
    expect(AdminAlerts.title(AdminAlerts.kindDeals, 2), '🏷️ 2 restaurant deals to publish');
    expect(AdminAlerts.title(AdminAlerts.kindReports, 1), '🚩 A rider was reported');
    AppLanguage.instance.setForTest('ur');
    expect(AdminAlerts.title(AdminAlerts.kindRiders, 4), '🛵 4 نئی رائیڈر پروفائلز منظوری کے لیے');
  });

  test('admin is a notification type, on by default, and nothing runs when signed out', () async {
    SharedPreferences.setMockInitialValues({});
    AppNotifications.instance.resetForTest();
    expect(AppNotifications.types, contains(AppNotifications.typeAdmin));
    expect(AppNotifications.instance.isEnabled(AppNotifications.typeAdmin), isTrue);
    expect(AdminAlerts.mayBeAdmin(), isFalse);
    await AdminAlerts.check();
    expect(AppNotifications.instance.items, isEmpty);
  });
}
