import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../notifications/app_notifications.dart';
import '../notifications/owner_push.dart';
import '../notifications/rider_alerts.dart';
import '../repositories/backend.dart';
import '../repositories/order_requests.dart';
import '../repositories/owner_repository.dart' show isPermissionDenied;
import '../repositories/registration_repository.dart';
import '../repositories/data_repository.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/payment.dart';
import 'app_sounds.dart';
import 'my_deliveries_screen.dart';
import 'rider_login.dart';
import 'theme.dart';
import 'widgets.dart';

/// On a rider's phone: follows the orders restaurants picked them for, while the app is open, and
/// shows each one in a popup that stays until they answer (or the restaurant picks someone else).
class RiderOrders with WidgetsBindingObserver {
  RiderOrders._();

  static final instance = RiderOrders._();

  final _lists = <String, List<OrderRequest>>{};
  final _subs = <StreamSubscription<List<OrderRequest>>>[];

  /// The orders waiting for this rider's answer, oldest first.
  final waiting = ValueNotifier<List<OrderRequest>>(const []);

  /// Everything this rider was picked for and isn't delivered yet; null until loaded.
  final mine = ValueNotifier<List<OrderRequest>?>(null);

  /// Couldn't follow the orders (offline, or signed in as someone else).
  final failed = ValueNotifier<bool>(false);

  /// The profile was made with another login than the one on this phone now (see [RiderLogin]).
  final wrongLogin = ValueNotifier<bool>(false);

  StreamSubscription<User?>? _logins;
  String? _uid;

  String? _riderId;
  bool _started = false;
  bool _showing = false;

  /// Following stopped with an error (offline, or signed in as someone else): tried again on return.
  bool _broken = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    MyRegistrations.instance.addListener(_sync);
    if (Backend.isConfigured) {
      _uid = FirebaseAuth.instance.currentUser?.uid;
      // Logged in or out: whether the profile is this login's can change.
      _logins = FirebaseAuth.instance.authStateChanges().listen((u) {
        if (u?.uid == _uid) return;
        final first = _uid == null;
        _uid = u?.uid;
        if (!first || _broken) retry();
      });
    }
    _sync();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    MyRegistrations.instance.removeListener(_sync);
    _logins?.cancel();
    _logins = null;
    _unfollow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _away = state != AppLifecycleState.resumed && state != AppLifecycleState.inactive;
    if (state != AppLifecycleState.resumed) return;
    if (_broken) retry();
    _showNext();
  }

  /// Behind other apps, or the phone is locked.
  bool _away = false;

  /// Follows the orders again after an error.
  void retry() {
    _unfollow();
    _sync();
  }

  void _fail() {
    _broken = true;
    failed.value = true;
  }

  /// The server refused this login. What the phone still remembers of the orders isn't asked about.
  void refused() {
    wrongLogin.value = true;
    mine.value = null;
    waiting.value = const [];
    _fail();
  }

  /// Refused: because the profile is another login's? (Not when it can't be checked now.)
  Future<void> _checkLogin(String id) async {
    try {
      if (!await RegistrationRepository.instance.isMyRider(id) && _riderId == id) refused();
    } catch (e) {
      debugPrint('Rider login: $e');
    }
  }

  void _unfollow() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _lists.clear();
    _riderId = null;
    unawaited(RiderPush.sync());
    _broken = false;
    failed.value = false;
    wrongLogin.value = false;
    mine.value = null;
    waiting.value = const [];
  }

  /// Follows the rider profile registered on this phone, if there is one.
  Future<void> _sync() async {
    final id = MyRegistrations.instance.riderId;
    if (id == _riderId) return;
    _unfollow();
    if (id == null || !Backend.isConfigured) return;
    _riderId = id;
    final bool mineHere;
    try {
      mineHere = await RegistrationRepository.instance.isMyRider(id);
    } catch (e) {
      if (_riderId == id) _fail();
      return;
    }
    if (!_started || _riderId != id || _subs.isNotEmpty) return;
    if (!mineHere) {
      refused();
      return;
    }
    unawaited(RiderPush.sync());
    for (final status in const [OrderRequests.statusConfirmed, OrderRequests.statusReady]) {
      _subs.add(
        OrderRequests.watchRider(id, status).listen(
          (list) {
            _lists[status] = list;
            final all = OrderRequests.merge(_lists.values);
            if (_lists.length == 2) mine.value = all;
            waiting.value = OrderRequests.forRider(all, id, DateTime.now());
            // Nobody sees a popup now: a phone notification, and the popup when they come back.
            if (_away) unawaited(RiderAlerts.announce(waiting.value, phone: true));
            _showNext();
          },
          onError: (Object e) {
            debugPrint('Rider orders: $e');
            _fail();
            if (isPermissionDenied(e)) _checkLogin(id);
          },
        ),
      );
    }
  }

  /// One popup at a time; the next order's follows when it closes.
  Future<void> _showNext() async {
    if (_showing || _away) return;
    _showing = true;
    var accepted = false;
    try {
      while (_started && !_away && waiting.value.isNotEmpty) {
        final context = AppNotifications.navigatorKey.currentContext;
        final id = _riderId;
        if (context == null || !context.mounted || id == null) return;
        accepted = await showRiderOrder(context, waiting, id) || accepted;
        // Let the closing animation finish (and never spin if something closed it at once).
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      // Said yes: on to the addresses and the "Picked up" button.
      final context = AppNotifications.navigatorKey.currentContext;
      if (accepted && _started && context != null && context.mounted) {
        unawaited(MyDeliveriesScreen.open(context));
      }
    } finally {
      _showing = false;
    }
  }
}

/// The popup for the first of the [waiting] orders. It can't be dismissed: it closes when the rider
/// answers, or when the order is no longer in [waiting]. True when they said yes.
Future<bool> showRiderOrder(
  BuildContext context,
  ValueNotifier<List<OrderRequest>> waiting,
  String riderId, {
  Future<bool> Function(String id, String riderId, {required bool accept}) answer = OrderRequests.answerAsRider,
  Future<Restaurant?> Function(String id)? restaurant,
  Future<bool> Function(String riderId)? isMyRider,
}) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => _RiderOrderCard(
        order: waiting.value.first,
        waiting: waiting,
        riderId: riderId,
        answer: answer,
        restaurant: restaurant ?? RestaurantRepository.instance.restaurant,
        isMyRider: isMyRider ?? RegistrationRepository.instance.isMyRider,
      ),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween(
            begin: 0.85,
            end: 1.0,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic)),
          child: child,
        ),
      ),
    ) ??
    false;

class _RiderOrderCard extends StatefulWidget {
  const _RiderOrderCard({
    required this.order,
    required this.waiting,
    required this.riderId,
    required this.answer,
    required this.restaurant,
    required this.isMyRider,
  });

  final OrderRequest order;
  final ValueNotifier<List<OrderRequest>> waiting;
  final String riderId;
  final Future<bool> Function(String id, String riderId, {required bool accept}) answer;
  final Future<Restaurant?> Function(String id) restaurant;
  final Future<bool> Function(String riderId) isMyRider;

  @override
  State<_RiderOrderCard> createState() => _RiderOrderCardState();
}

class _RiderOrderCardState extends State<_RiderOrderCard> {
  /// Rings again until answered, but not for ever.
  static const _ringEvery = Duration(seconds: 20);
  static const _maxRings = 6;
  static const _goneAfter = Duration(milliseconds: 1500);

  late OrderRequest _order = widget.order;
  Timer? _ring;
  Timer? _gone;
  bool _busy = false;
  bool _closed = false;
  String? _error;

  /// For its address and map; the popup works without it (offline).
  Restaurant? _from;

  Future<void> _loadRestaurant() async {
    if (_order.restaurantId.isEmpty) return;
    try {
      final r = await widget.restaurant(_order.restaurantId);
      if (mounted && r != null) setState(() => _from = r);
    } catch (e) {
      debugPrint('Delivery restaurant: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(RiderAlerts.shown(_order));
    _loadRestaurant();
    widget.waiting.addListener(_changed);
    AppSounds.riderOrder(_order.restaurantName);
    _ring = Timer.periodic(_ringEvery, (t) {
      if (t.tick >= _maxRings) t.cancel();
      if (!_busy) AppSounds.riderOrder(_order.restaurantName);
    });
  }

  @override
  void dispose() {
    _ring?.cancel();
    _gone?.cancel();
    widget.waiting.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted || _busy) return;
    _gone?.cancel();
    for (final o in widget.waiting.value) {
      if (o.id == _order.id) {
        setState(() => _order = o);
        return;
      }
    }
    // An order marked ready leaves one list just before it joins the other: look again shortly.
    _gone = Timer(_goneAfter, () {
      if (!mounted || _busy || _isWaiting) return;
      _close(tr('This order isn’t waiting for you anymore.'));
    });
  }

  bool get _isWaiting => widget.waiting.value.any((o) => o.id == _order.id);

  void _close(String text, {bool accepted = false}) {
    if (_closed) return;
    _closed = true;
    final navigator = Navigator.of(context);
    toast(navigator.context, text);
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      navigator.pop(accepted);
    } else {
      // Another popup is on top of it.
      navigator.removeRoute(route);
    }
  }

  Future<void> _answer(bool accept) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final mine = await widget.answer(_order.id, widget.riderId, accept: accept);
      if (!mounted) return;
      // The followed list may still hold the unanswered copy for a moment.
      widget.waiting.value = [
        for (final o in widget.waiting.value)
          if (o.id != _order.id) o,
      ];
      if (mine) AppSounds.success();
      if (mine && !accept) unawaited(RiderAlerts.declined(_order.id));
      _close(
        !mine
            ? tr('This order isn’t waiting for you anymore.')
            : accept
            ? tr('✅ Accepted. The restaurant and customer can see you’re coming.')
            : tr('The restaurant knows you can’t take it.'),
        accepted: mine && accept,
      );
    } catch (e) {
      debugPrint('Rider answer: $e');
      if (!mounted) return;
      if (isPermissionDenied(e)) {
        // Trying again can't help. The restaurant just picked someone else (the order can't be read
        // anymore), or the profile is another login's: let them out, and say which.
        var mine = true;
        try {
          mine = await widget.isMyRider(widget.riderId);
        } catch (e) {
          debugPrint('Rider login: $e');
        }
        if (!mounted) return;
        if (!mine) RiderOrders.instance.refused();
        _close(mine ? tr('This order isn’t waiting for you anymore.') : '${RiderLogin.title}. ${RiderLogin.body}');
        return;
      }
      setState(() {
        _busy = false;
        _error = tr('Couldn’t send your answer. Check your internet and try again.');
      });
      _changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final address = (o.deliveryAddress ?? '').trim();
    final soft = TextStyle(fontSize: 14, height: 1.35, color: AppColors.textSecondary);
    final heading = TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary);
    final from = _from;
    final place = placeOf(from);
    return PopScope(
      canPop: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                    decoration: BoxDecoration(gradient: AppGradients.rider),
                    child: Column(
                      children: [
                        const Icon(Icons.delivery_dining, size: 56, color: Colors.white),
                        const SizedBox(height: 6),
                        Text(
                          tr('🛵 New delivery for you!'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          trf('Order {code} from {restaurant}', {
                            'code': o.pickupCode ?? '',
                            'restaurant': o.restaurantName,
                          }),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(o.isReady ? tr('✅ Ready to collect now') : tr('⏳ Being prepared'), style: soft),
                        const SizedBox(height: 12),
                        if (from != null) ...[
                          Text(tr('COLLECT FROM'), style: heading),
                          Row(
                            children: [
                              Expanded(child: Text('🏪 ${place.isEmpty ? o.restaurantName : place}')),
                              TextButton(
                                onPressed: () => Contact.openMap(context, from),
                                child: OneLineText(tr('Map')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(tr('DELIVER TO'), style: heading),
                        if ((o.customerName ?? '').isNotEmpty) Text('👤 ${o.customerName}'),
                        if (o.isDelivery)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  [
                                    if (address.isNotEmpty) '📍 $address',
                                    if (o.pin != null) tr('📌 Exact location shared'),
                                  ].join('\n'),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Contact.openDelivery(context, pin: o.pin, address: address),
                                child: OneLineText(tr('Map')),
                              ),
                            ],
                          )
                        else
                          Text(tr('📍 No address given. Ask the restaurant or call the customer.')),
                        if ((o.note ?? '').isNotEmpty) Text('📝 ${o.note}'),
                        const SizedBox(height: 10),
                        Text(o.lines.join('\n'), style: const TextStyle(height: 1.4)),
                        const SizedBox(height: 4),
                        Text(
                          [trf('Total: {amount}', {'amount': Formatters.pkr(o.total)}), ?Payment.line(o.payment)].join(' · '),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Text(tr('The restaurant and the customer see your answer.'), style: soft),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                          ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: gradientButtonStyle(AppGradients.rider),
                          onPressed: _busy ? null : () => _answer(true),
                          icon: const Icon(Icons.check_circle_outline),
                          label: OneLineText(_busy ? tr('Sending…') : tr('I’m available')),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton(
                          onPressed: _busy ? null : () => _answer(false),
                          child: OneLineText(tr('Can’t take it')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
