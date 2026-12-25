import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/news_post.dart';
import '../notifications/app_notifications.dart';
import 'settings_screen.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// The Home bell: recent notifications, newest first. Opening it marks them read (the unread
/// dots stay on this screen until it is opened again; the bell's dot goes away).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  final _n = AppNotifications.instance;

  /// The list as it was when opened, with its unread marks.
  List<AppNotification>? _items;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the phone's settings.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    await _n.load();
    final items = [
      for (final i in _n.items)
        AppNotification(type: i.type, title: i.title, body: i.body, at: i.at, target: i.target, read: i.read),
    ];
    final allowed = await _n.phoneAllows();
    if (!mounted) return;
    setState(() {
      _items = items;
      _allowed = allowed;
    });
    await _n.markAllRead();
  }

  Future<void> _clear() async {
    await _n.clear();
    if (mounted) setState(() => _items = []);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('Notifications')),
        actions: [
          if (items != null && items.isNotEmpty)
            IconButton(tooltip: tr('Clear all'), onPressed: _clear, icon: const Icon(Icons.delete_sweep_outlined)),
          IconButton(
            tooltip: tr('Notification settings'),
            onPressed: () => SettingsScreen.open(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: items == null
          ? const Skeleton(SkeletonKind.rows)
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                  child: Text(
                    tr('News, rider approval and order reminders'),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                if (!_allowed)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.notifications_off_outlined),
                      title: Text(tr('Notifications are turned off for this app on your phone.')),
                      trailing: TextButton(onPressed: _n.openPhoneSettings, child: OneLineText(tr('Allow'))),
                    ),
                  ),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: StateMessage(
                      icon: Icons.notifications_none,
                      title: tr('No notifications yet'),
                      body: tr('New deals for your city, your rider approval and order reminders will show here.'),
                    ),
                  ),
                for (final i in items) _row(context, i),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, AppNotification i) {
    final emoji = switch (i.type) {
      AppNotifications.typeRider => '🛵',
      AppNotifications.typeOrder => '🧾',
      AppNotifications.typeAdmin => '🔔',
      _ => '📰',
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        leading: ExcludeSemantics(child: Text(emoji, style: const TextStyle(fontSize: 26))),
        title: Text(i.title, style: TextStyle(fontWeight: i.read ? FontWeight.normal : FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(i.body),
            const SizedBox(height: 2),
            Text(NewsFeed.when(i.at), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        trailing: i.read
            ? null
            : Semantics(
                label: tr('Unread'),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                ),
              ),
        onTap: () => _n.open(context, i.type, i.target),
      ),
    );
  }
}
