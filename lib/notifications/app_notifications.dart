import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Comes with flutter_local_notifications (zonedSchedule takes its TZDateTime).
import 'package:timezone/timezone.dart' as tz;

import '../l10n/app_language.dart';
import '../repositories/last_order.dart';
import '../ui/admin_dashboard_screen.dart';
import '../ui/admin_logins_screen.dart';
import '../ui/admin_news_screen.dart';
import '../ui/admin_customers_screen.dart';
import '../ui/admin_problems_screen.dart';
import '../ui/admin_restaurants_screen.dart';
import '../ui/admin_riders_screen.dart';
import '../ui/my_deliveries_screen.dart';
import '../ui/news_screen.dart';
import '../ui/owner_screen.dart';
import '../ui/rider_profile_screen.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import 'admin_alerts.dart';
import 'order_alerts.dart';
import 'owner_push.dart';
import 'rider_alerts.dart';

/// One notification in the in-app list (the Home bell).
class AppNotification {
  AppNotification({
    required this.type,
    required this.title,
    required this.body,
    required this.at,
    this.target,
    this.read = false,
  });

  final String type;
  final String title;
  final String body;
  final DateTime at;

  /// News: unused; rider: the rider id; order: unused; admin: the kind (riders, restaurants,
  /// deals or reports).
  final String? target;
  bool read;

  Map<String, dynamic> toMap() => {
    'type': type,
    'title': title,
    'body': body,
    'at': at.millisecondsSinceEpoch,
    if (target != null) 'target': target,
    'read': read,
  };

  static AppNotification? fromMap(Object? o) {
    if (o is! Map) return null;
    String s(String k, String d) => o[k] is String ? o[k] as String : d;
    final at = o['at'];
    return AppNotification(
      type: s('type', AppNotifications.typeNews),
      title: s('title', ''),
      body: s('body', ''),
      at: DateTime.fromMillisecondsSinceEpoch(at is num ? at.toInt() : 0),
      target: o['target'] is String ? o['target'] as String : null,
      read: o['read'] == true,
    );
  }
}

/// Phone notifications and the in-app list behind the Home bell, as on Android. Every
/// notification is kept in the list (newest first, at most [maxItems]); it is also shown on the
/// phone when its type is switched on in Settings and the phone allows notifications.
class AppNotifications extends ChangeNotifier {
  AppNotifications._();

  static final instance = AppNotifications._();

  static const typeNews = 'news';
  static const typeRider = 'rider';
  static const typeOrder = 'order';

  /// Administrator: new riders / restaurants / deals / reports waiting (target = the kind).
  static const typeAdmin = 'admin';
  static const types = [typeNews, typeRider, typeOrder, typeAdmin];

  static const maxItems = 30;

  /// The order reminder, 30 minutes after an order is sent.
  static const orderReminderDelay = Duration(minutes: 30);
  static const _orderNotificationId = 4102;
  static const _askAction = 'ask';

  static const _kItems = 'app_notifications.items';
  static const _kEnabled = 'app_notifications.enabled_';
  static const _kNextId = 'app_notifications.next_id';
  static const _kAsked = 'app_notifications.asked_permission';
  static const _kPendingOrder = 'app_notifications.pending_order';

  /// Set on MaterialApp, so a tapped phone notification can open its screen.
  static final navigatorKey = GlobalKey<NavigatorState>();

  List<AppNotification> _items = [];
  final Map<String, bool> _enabled = {for (final t in types) t: true};
  bool _loaded = false;
  Future<void>? _loading;

  FlutterLocalNotificationsPlugin? _plugin;
  Future<void>? _init;

  /// Called by the tabs to show Home (order reminder); null until the tabs are up.
  VoidCallback? _openHome;
  String? _pendingPayload;
  Timer? _orderTimer;

  List<AppNotification> get items => List.unmodifiable(_items);

  int get unreadCount => _items.where((i) => !i.read).length;

  bool isEnabled(String type) => _enabled[type] ?? true;

  // ---------------------------------------------------------------- start-up

  /// Reads the saved list and switches once.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _items = fromJson(p.getString(_kItems));
    for (final t in types) {
      _enabled[t] = p.getBool('$_kEnabled$t') ?? true;
    }
    _loaded = true;
    notifyListeners();
  }

  static bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Sets up phone notifications (channels, tap handling). Never asks for permission; see
  /// [askOnce]. Does nothing where the plugin isn't available (tests, desktop).
  Future<void> init() => _init ??= _initPlugin();

  Future<void> _initPlugin() async {
    await load();
    if (!_supported) return;
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                typeOrder,
                actions: [
                  DarwinNotificationAction.plain(
                    _askAction,
                    tr('Ask for update'),
                    options: {DarwinNotificationActionOption.foreground},
                  ),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _route(r.payload, r.actionId),
      );
      final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      for (final (id, name) in [
        (typeNews, tr('News and deals')),
        (typeRider, tr('Rider profile')),
        (typeOrder, tr('Order reminders')),
      ]) {
        await android?.createNotificationChannel(AndroidNotificationChannel(id, name));
      }
      await android?.createNotificationChannel(
        AndroidNotificationChannel(typeAdmin, tr('Admin: waiting for approval'), importance: Importance.high),
      );
      await android?.createNotificationChannel(
        AndroidNotificationChannel(_typeSound, tr('Order sounds'), importance: Importance.high),
      );
      // New-order alerts from the alert server, shown by the phone itself.
      await android?.createNotificationChannel(
        AndroidNotificationChannel(OwnerPush.channel, tr('New orders (restaurant)'), importance: Importance.max),
      );
      await android?.createNotificationChannel(
        AndroidNotificationChannel(RiderPush.channel, tr('Deliveries for you (rider)'), importance: Importance.max),
      );
      _plugin = plugin;
      // Opened by tapping a notification while the app was closed.
      final launch = await plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        _route(response.payload, response.actionId);
      }
    } catch (e) {
      debugPrint('Notifications: $e');
      _plugin = null;
    }
  }

  /// Android 13+ and iPhone: asks once (after the city is found) to allow news, rider and order
  /// notifications.
  Future<void> askOnce(BuildContext context) async {
    await _init;
    final plugin = _plugin;
    if (plugin == null) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_kAsked) ?? false) return;
    try {
      if (await phoneAllows()) return;
      await p.setBool(_kAsked, true);
      await plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('Notifications permission: $e');
    }
  }

  /// Whether the phone lets the app show notifications at all (false without the plugin).
  Future<bool> phoneAllows() async {
    final plugin = _plugin;
    if (plugin == null) return false;
    try {
      final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.areNotificationsEnabled() ?? false;
      final ios = plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return (await ios.checkPermissions())?.isEnabled ?? false;
    } catch (_) {
      // treat as not allowed
    }
    return false;
  }

  /// The phone's notification settings for this app.
  Future<void> openPhoneSettings() async {
    final plugin = _plugin;
    if (plugin == null) return;
    try {
      await (plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.openAppNotificationSettings() ??
          plugin
              .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
              ?.openAppNotificationSettings());
    } catch (_) {
      // nothing to open
    }
  }

  // ---------------------------------------------------------------- settings

  Future<void> setEnabled(String type, bool enabled) async {
    await load();
    _enabled[type] = enabled;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('$_kEnabled$type', enabled);
    if (type == typeOrder && !enabled) await cancelOrderReminder();
    if (type == typeOrder) unawaited(OwnerPush.settingChanged());
    if (type == typeRider) unawaited(RiderPush.sync());
  }

  // ---------------------------------------------------------------- posting

  /// Adds to the list and, if switched on and allowed, shows it on the phone.
  Future<void> post(String type, String title, String body, {String? target, bool phone = true}) =>
      _post(type, title, body, target: target, phone: phone);

  /// A delivery for this phone's rider: one entry and one notification per order.
  Future<void> postDelivery(String title, String body, String orderId, {required bool phone}) => _post(
    typeRider,
    title,
    body,
    target: '${RiderAlerts.target}$orderId',
    phone: phone,
    id: deliveryId(orderId),
    details: _deliveryDetails(),
  );

  /// Takes a delivery's notification off the phone (its own, or the alert server's); it stays in the list.
  Future<void> cancelDelivery(String orderId) async {
    try {
      await _plugin?.cancel(id: deliveryId(orderId));
      if (defaultTargetPlatform == TargetPlatform.android) await _plugin?.cancel(id: 0, tag: 'rider_$orderId');
    } catch (e) {
      debugPrint('Notification: $e');
    }
  }

  /// Always the same for an order, and never one of the counted ids (1 to 100,000).
  static int deliveryId(String orderId) =>
      200000 + orderId.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x3fffffff) % 1000000;

  static NotificationDetails _deliveryDetails() => NotificationDetails(
    android: AndroidNotificationDetails(
      RiderPush.channel,
      tr('Deliveries for you (rider)'),
      importance: Importance.max,
      priority: Priority.max,
      styleInformation: const BigTextStyleInformation(''),
    ),
    iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentSound: true),
  );

  Future<void> _post(
    String type,
    String title,
    String body, {
    String? target,
    bool phone = true,
    int? id,
    NotificationDetails? details,
  }) async {
    await load();
    final item = AppNotification(type: type, title: title, body: body, at: DateTime.now(), target: target);
    await _save(addNewest(_items, item, maxItems));
    final plugin = _plugin;
    if (!phone || plugin == null || !isEnabled(type)) return;
    try {
      if (id == null) {
        final p = await SharedPreferences.getInstance();
        id = p.getInt(_kNextId) ?? 1;
        await p.setInt(_kNextId, id >= 100000 ? 1 : id + 1);
      }
      await plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details ?? _details(type),
        payload: payload(type, target),
      );
    } catch (e) {
      // Not allowed or removed meanwhile; it stays in the in-app list.
      debugPrint('Notification: $e');
    }
  }

  static const _typeSound = 'sounds';
  static const _soundNotificationId = 4200;

  /// Plays the phone's notification sound with a short notice ([title], [body]) that clears
  /// itself after [clearAfter]: a new order for the restaurant, the customer's order sent or
  /// moving on. Not kept in the in-app list. Silent if notifications aren't allowed.
  Future<void> ping(String title, String body, {Duration clearAfter = const Duration(seconds: 8)}) async {
    await init();
    final plugin = _plugin;
    if (plugin == null) return;
    try {
      await plugin.show(
        id: _soundNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _typeSound,
            tr('Order sounds'),
            importance: Importance.high,
            priority: Priority.high,
            timeoutAfter: clearAfter.inMilliseconds,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentSound: true),
        ),
      );
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        unawaited(Future<void>.delayed(clearAfter, () => plugin.cancel(id: _soundNotificationId)));
      }
    } catch (e) {
      debugPrint('Sound: $e');
    }
  }

  static NotificationDetails _details(String type, {bool askAction = false}) {
    final names = {
      typeNews: tr('News and deals'),
      typeRider: tr('Rider profile'),
      typeOrder: tr('Order reminders'),
      typeAdmin: tr('Admin: waiting for approval'),
    };
    final admin = type == typeAdmin;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        type,
        names[type] ?? type,
        importance: admin ? Importance.high : Importance.defaultImportance,
        priority: admin ? Priority.high : Priority.defaultPriority,
        styleInformation: const BigTextStyleInformation(''),
        actions: askAction
            ? [AndroidNotificationAction(_askAction, tr('Ask for update'), showsUserInterface: true)]
            : null,
      ),
      iOS: DarwinNotificationDetails(categoryIdentifier: askAction ? typeOrder : null),
    );
  }

  /// "type|target", carried by the phone notification to where tapping it leads.
  static String payload(String type, String? target) => '$type|${target ?? ''}';

  static (String type, String? target) parsePayload(String? payload) {
    if (payload == null || payload.isEmpty) return (typeOrder, null);
    final i = payload.indexOf('|');
    if (i < 0) return (payload, null);
    final target = payload.substring(i + 1);
    return (payload.substring(0, i), target.isEmpty ? null : target);
  }

  // ---------------------------------------------------------------- order reminder

  /// "Did `restaurant` confirm your order?" 30 minutes after [sentAt] (replaces an earlier
  /// reminder). [time] is the sending time as shown to the user.
  Future<void> scheduleOrderReminder({
    required String restaurantName,
    required double total,
    required DateTime sentAt,
    required String time,
  }) async {
    await load();
    await _init;
    await cancelOrderReminder();
    if (!isEnabled(typeOrder)) return;
    final title = orderTitle(restaurantName);
    final body = orderBody(time, total);
    final fireAt = sentAt.add(orderReminderDelay);
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPendingOrder, jsonEncode({'at': fireAt.millisecondsSinceEpoch, 'title': title, 'body': body}));
    _armOrderTimer(fireAt);
    final plugin = _plugin;
    if (plugin == null) return;
    try {
      await plugin.zonedSchedule(
        id: _orderNotificationId,
        scheduledDate: tz.TZDateTime.from(fireAt, tz.UTC),
        notificationDetails: _details(typeOrder, askAction: true),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: payload(typeOrder, null),
      );
    } catch (e) {
      debugPrint('Order reminder: $e');
    }
  }

  /// Stops the reminder (order card dismissed, reminders switched off, or a newer order).
  Future<void> cancelOrderReminder() async {
    _orderTimer?.cancel();
    _orderTimer = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kPendingOrder);
    try {
      await _plugin?.cancel(id: _orderNotificationId);
    } catch (_) {
      // nothing scheduled
    }
  }

  static String orderTitle(String restaurantName) =>
      trf('Did {restaurant} confirm your order?', {'restaurant': restaurantName});

  static String orderBody(String time, double total) => trf(
    'Sent at {time} · {total}. If they haven’t replied, ask for an update on WhatsApp.',
    {'time': time, 'total': Formatters.pkr(total)},
  );

  /// The phone showed the reminder by itself; put it in the in-app list once it is due
  /// (called on start, on return to the app, and by a timer while the app is open).
  Future<void> catchUpOrderReminder([DateTime? now]) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kPendingOrder);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final at = DateTime.fromMillisecondsSinceEpoch((m['at'] as num).toInt());
      if ((now ?? DateTime.now()).isBefore(at)) {
        _armOrderTimer(at);
        return;
      }
      await p.remove(_kPendingOrder);
      await post(typeOrder, m['title'] as String? ?? '', m['body'] as String? ?? '', phone: false);
    } catch (_) {
      await p.remove(_kPendingOrder);
    }
  }

  void _armOrderTimer(DateTime at) {
    _orderTimer?.cancel();
    final wait = at.difference(DateTime.now());
    _orderTimer = Timer(wait.isNegative ? Duration.zero : wait + const Duration(seconds: 1), catchUpOrderReminder);
  }

  // ---------------------------------------------------------------- opening

  /// The tabs are up: tapping a notification can open Home now.
  void attachShell(VoidCallback openHome) {
    _openHome = openHome;
    final pending = _pendingPayload;
    _pendingPayload = null;
    if (pending != null) _route(pending, null);
  }

  void detachShell(VoidCallback openHome) {
    if (_openHome == openHome) _openHome = null;
  }

  /// A new-order alert was tapped: the owner's orders.
  void showNewOrders() => _route(payload(typeOrder, OrderAlerts.targetOwner), null);

  /// A new-delivery alert was tapped: the rider's deliveries.
  void showDelivery(String orderId) => _route(payload(typeRider, '${RiderAlerts.target}$orderId'), null);

  void _route(String? payload, String? actionId) {
    final context = navigatorKey.currentContext;
    if (_openHome == null || context == null) {
      _pendingPayload = payload ?? AppNotifications.payload(typeOrder, null);
      return;
    }
    final (type, target) = parsePayload(payload);
    if (type == typeOrder && actionId == _askAction) {
      _askForUpdate(context);
      return;
    }
    open(context, type, target);
  }

  /// Where tapping a notification (on the phone or in the list) leads.
  void open(BuildContext context, String type, String? target) {
    if (type == typeNews) {
      NewsScreen.open(context);
    } else if (type == typeRider && RiderAlerts.orderOf(target) != null) {
      // The order pops up over this screen until it's answered, then it's listed there.
      MyDeliveriesScreen.open(context);
    } else if (type == typeRider && target != null) {
      RiderProfileScreen.open(context, target);
    } else if (type == typeAdmin) {
      final Widget screen = switch (target) {
        AdminAlerts.kindRestaurants => const AdminRestaurantsScreen(initialTab: 0),
        // Owners' deals wait on the Hidden tab.
        AdminAlerts.kindDeals => const AdminNewsScreen(initialTab: 1),
        AdminAlerts.kindRiders => const AdminRidersScreen(initialTab: 0),
        AdminAlerts.kindLogins => const AdminLoginsScreen(),
        AdminAlerts.kindProblems => const AdminProblemsScreen(),
        AdminAlerts.kindFakes => const AdminCustomersScreen(),
        _ => const AdminDashboardScreen(),
      };
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    } else if (type == typeOrder && target == OrderAlerts.targetOwner) {
      // A new order for the owner: the owner screen's "New orders".
      OwnerScreen.open(context);
    } else {
      // Order reminder: Home shows the order card with "Ask for update".
      _openHome?.call();
    }
  }

  Future<void> _askForUpdate(BuildContext context) async {
    _openHome?.call();
    await LastOrder.instance.load();
    final o = LastOrder.instance.current(DateTime.now());
    if (o == null || !context.mounted) return;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(o.sentAt),
      alwaysUse24HourFormat: MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false,
    );
    await Contact.whatsApp(context, o.whatsapp, LastOrder.askMessage(time));
  }

  // ---------------------------------------------------------------- the list

  Future<void> markAllRead() async {
    await load();
    if (_items.every((i) => i.read)) return;
    await _save([for (final i in _items) i..read = true]);
  }

  Future<void> clear() async {
    await load();
    await _save([]);
    try {
      // Keeps a scheduled order reminder (cancelAll would remove it too).
      final active = await _plugin?.getActiveNotifications() ?? const <ActiveNotification>[];
      for (final n in active) {
        if (n.id != null) await _plugin?.cancel(id: n.id!);
      }
    } catch (_) {
      // nothing shown
    }
  }

  Future<void> _save(List<AppNotification> items) async {
    _items = items;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kItems, toJson(items));
  }

  /// Newest first, at most [max]; an order's delivery is listed once.
  static List<AppNotification> addNewest(List<AppNotification> items, AppNotification item, int max) => [
    item,
    for (final i in items)
      if (RiderAlerts.orderOf(item.target) == null || i.target != item.target) i,
  ].take(max).toList();

  static String toJson(List<AppNotification> items) => jsonEncode([for (final i in items) i.toMap()]);

  static List<AppNotification> fromJson(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json);
      if (list is! List) return [];
      return [for (final o in list) ?AppNotification.fromMap(o)];
    } catch (_) {
      return []; // damaged list: start again
    }
  }

  @visibleForTesting
  void resetForTest() {
    _items = [];
    for (final t in types) {
      _enabled[t] = true;
    }
    _loaded = false;
    _loading = null;
    _openHome = null;
    _pendingPayload = null;
    _orderTimer?.cancel();
    _orderTimer = null;
    _init = null;
    _plugin = null;
  }

  @visibleForTesting
  bool get isLoaded => _loaded;
}
