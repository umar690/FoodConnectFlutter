import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/news_post.dart';
import 'package:foodconnect_pakistan/notifications/app_notifications.dart';
import 'package:foodconnect_pakistan/notifications/update_checks.dart';
import 'package:foodconnect_pakistan/ui/notifications_screen.dart';
import 'package:foodconnect_pakistan/ui/settings_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppNotification _item(String title, {bool read = false}) =>
    AppNotification(type: AppNotifications.typeNews, title: title, body: 'b', at: DateTime(2026), read: read);

void main() {
  final n = AppNotifications.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    n.resetForTest();
  });

  test('list keeps the newest first and at most 30', () {
    var items = <AppNotification>[];
    for (var i = 0; i < 35; i++) {
      items = AppNotifications.addNewest(items, _item('$i'), AppNotifications.maxItems);
    }
    expect(items.length, 30);
    expect(items.first.title, '34');
    expect(items.last.title, '5');
  });

  test('list survives saving; damaged json starts again', () {
    final items = [
      AppNotification(type: 'rider', title: 't', body: 'b', at: DateTime(2026, 1, 2), target: 'r1', read: true),
      _item('x'),
    ];
    final back = AppNotifications.fromJson(AppNotifications.toJson(items));
    expect(back.length, 2);
    expect(back.first.type, 'rider');
    expect(back.first.target, 'r1');
    expect(back.first.read, isTrue);
    expect(back.first.at, DateTime(2026, 1, 2));
    expect(back.last.target, isNull);
    expect(AppNotifications.fromJson('{oops'), isEmpty);
    expect(AppNotifications.fromJson(null), isEmpty);
  });

  test('post adds to the list without the phone plugin; unread, mark read, clear', () async {
    await n.post(AppNotifications.typeNews, 'A', 'a');
    await n.post(AppNotifications.typeRider, 'B', 'b', target: 'r9');
    expect(n.items.map((i) => i.title), ['B', 'A']);
    expect(n.unreadCount, 2);
    await n.markAllRead();
    expect(n.unreadCount, 0);
    final p = await SharedPreferences.getInstance();
    expect(AppNotifications.fromJson(p.getString('app_notifications.items')).length, 2);
    await n.clear();
    expect(n.items, isEmpty);
  });

  test('switches are on by default and saved', () async {
    await n.load();
    for (final t in AppNotifications.types) {
      expect(n.isEnabled(t), isTrue);
    }
    await n.setEnabled(AppNotifications.typeNews, false);
    n.resetForTest();
    await n.load();
    expect(n.isEnabled(AppNotifications.typeNews), isFalse);
    expect(n.isEnabled(AppNotifications.typeOrder), isTrue);
  });

  test('payload round trip', () {
    expect(AppNotifications.parsePayload(AppNotifications.payload('rider', 'r1')), ('rider', 'r1'));
    expect(AppNotifications.parsePayload(AppNotifications.payload('news', null)), ('news', null));
    expect(AppNotifications.parsePayload(null), ('order', null));
  });

  test('order reminder goes into the list once due, and not when switched off', () async {
    final sent = DateTime.now();
    await n.scheduleOrderReminder(restaurantName: 'Karahi House', total: 1500, sentAt: sent, time: '7:05 PM');
    await n.catchUpOrderReminder(sent.add(const Duration(minutes: 10)));
    expect(n.items, isEmpty);
    await n.catchUpOrderReminder(sent.add(const Duration(minutes: 31)));
    expect(n.items.single.title, 'Did Karahi House confirm your order?');
    expect(n.items.single.body, startsWith('Sent at 7:05 PM · '));
    expect(n.items.single.type, AppNotifications.typeOrder);
    await n.catchUpOrderReminder(sent.add(const Duration(minutes: 40)));
    expect(n.items.length, 1);

    await n.setEnabled(AppNotifications.typeOrder, false);
    await n.scheduleOrderReminder(restaurantName: 'X', total: 1, sentAt: sent, time: 't');
    await n.catchUpOrderReminder(sent.add(const Duration(hours: 1)));
    expect(n.items.length, 1);
  });

  group('news', () {
    NewsPost post(String id, int day) =>
        NewsPost(newsId: id, title: 'T$id', body: 'B', createdAt: DateTime(2026, 1, day));

    test('unknown posts, newest first', () {
      final fresh = NewsSeen.unknown([post('a', 1), post('b', 3), post('c', 2)], {'a'});
      expect(fresh.map((p) => p.newsId), ['b', 'c']);
    });

    test('merge keeps new ids first and at most max', () {
      expect(NewsSeen.merge({'a', 'b'}, ['c', 'a'], 3), ['c', 'a', 'b']);
      expect(NewsSeen.merge({'a', 'b'}, ['c'], 2), ['c', 'a']);
    });

    test('markKnown sets the baseline', () async {
      expect(await NewsSeen.hasBaseline(), isFalse);
      await NewsSeen.markKnown([post('a', 1)]);
      expect(await NewsSeen.hasBaseline(), isTrue);
      expect(await NewsSeen.known(), {'a'});
    });

    test('one notification each for two, a summary for more', () {
      final two = UpdateChecks.newsMessages([post('b', 2), post('a', 1)], 'Lahore');
      expect(two.length, 2);
      expect(two.first.title, '📰 Tb');
      expect(two.first.body, 'Lahore · B');
      final many = UpdateChecks.newsMessages([post('c', 3), post('b', 2), post('a', 1)], 'Lahore');
      expect(many.single.title, '📰 3 new posts in Lahore');
      expect(many.single.body, 'Latest: Tc');
    });
  });

  test('rider approval only after an unapproved check; excerpt', () {
    expect(UpdateChecks.justApproved(0, true), isTrue);
    expect(UpdateChecks.justApproved(-1, true), isFalse);
    expect(UpdateChecks.justApproved(1, true), isFalse);
    expect(UpdateChecks.justApproved(0, false), isFalse);
    expect(UpdateChecks.excerpt('a\nb '), 'a b');
    final long = UpdateChecks.excerpt('x' * 200);
    expect(long.length, 118);
    expect(long, endsWith('…'));
  });

  testWidgets('notifications screen lists, marks read and clears', (tester) async {
    await n.post(AppNotifications.typeNews, 'New deal', 'Half price');
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const NotificationsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('New deal'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Unread'), findsOneWidget);
    expect(n.unreadCount, 0);
    await tester.tap(find.byTooltip('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('settings has the three notification switches', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SettingsScreen()));
    await tester.pumpAndSettle();
    for (final t in ['News and deals', 'Rider alerts', 'Order reminder']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    await tester.tap(find.text('Rider alerts'));
    await tester.pumpAndSettle();
    expect(n.isEnabled(AppNotifications.typeRider), isFalse);
    expect(find.text('Off · deliveries for you, and when your profile is approved'), findsOneWidget);
  });
}
